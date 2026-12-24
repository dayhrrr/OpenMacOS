#!/usr/bin/env python3
import json, os, shutil, socket, subprocess, sys, tempfile, time
from pathlib import Path

MIB = 1024 * 1024
# Host directories default to the original author layout; override with OPENMAC_WORK / OPENMAC_LOGS / OPENMAC_REPO.
_WORK = os.environ.get("OPENMAC_WORK", "/workspace/openmacos-work").rstrip("/")
_LOGS = os.environ.get("OPENMAC_LOGS", "/workspace/openmacos-logs").rstrip("/")
_REPO = os.environ.get("OPENMAC_REPO", str(Path(__file__).resolve().parents[4])).rstrip("/")
SNAP_DIR = Path(_WORK + "/snap-014")
BASE_IMG = Path(_WORK + "/puredarwin-2026.12.img")
OVERLAY = Path(_WORK + "/overlay-014")
FIXTURES = Path(_WORK + "/fixtures-shared.ext4")
GHOSTTY_APP = Path(_WORK + "/parallel-ghostty/work/dmg-extract/Ghostty.app")
WATCHER = Path(_WORK + "/hot-watcher-014.sh")

if SNAP_DIR.exists():
    shutil.rmtree(SNAP_DIR)

print("[snap] Staging base image with overlay-014 + hot-watcher...", flush=True)
subprocess.run([
    "python3", _REPO + "/compatibility/0.14/tools/stage-pd-vm.py",
    str(BASE_IMG), str(SNAP_DIR),
    "--fixtures-img", str(FIXTURES),
    "--runtime", str(OVERLAY),
    "--probe-script", str(WATCHER),
    "--allow-overwrite",
], check=True)

boot_raw = SNAP_DIR / "boot.img"
print("[snap] Patching serial=3, SWC_WAIT_HW_FB=0, autologin, Ghostty.app...", flush=True)
with boot_raw.open("r+b") as f:
    efi = bytearray(f.read(61 * MIB))
    efi = efi.replace(b"gopconsole=1", b"serial=3    ")
    f.seek(0)
    f.write(efi)

with tempfile.TemporaryDirectory() as td:
    td = Path(td)
    root = td / "root.ext4"
    with boot_raw.open("rb") as f, root.open("wb") as r:
        f.seek(61 * MIB)
        r.write(f.read(1921 * MIB))
    env_p = td / "neuswc.env"
    env_p.write_text(
        'NEUSWC_ENV="DYLD_LIBRARY_PATH=/usr/lib/pd-i915-mesa ARGON_GFX=gles SWC_WAIT_HW_FB=0"\n'
        'NEUSWC_LOG=/dev/console\n'
    )
    cmds = [
        "rm /etc/neuswc.env",
        f'write "{env_p}" /etc/neuswc.env',
        "rm /var/db/dslocal/nodes/Default/users.passwd",
    ]
    if GHOSTTY_APP.is_dir():
        cmds.append("mkdir /Applications/Ghostty.app")
        for dirpath, dirnames, filenames in os.walk(GHOSTTY_APP):
            rel = Path(dirpath).relative_to(GHOSTTY_APP)
            guest_dir = "/Applications/Ghostty.app" if str(rel) == "." else f"/Applications/Ghostty.app/{rel.as_posix()}"
            for d in sorted(dirnames):
                p = Path(dirpath) / d
                if p.is_symlink():
                    cmds.append(f'symlink "{guest_dir}/{d}" "{os.readlink(p)}"')
                else:
                    cmds.append(f'mkdir "{guest_dir}/{d}"')
            for fn in sorted(filenames):
                p = Path(dirpath) / fn
                gpath = f"{guest_dir}/{fn}"
                if p.is_symlink():
                    cmds.append(f'symlink "{gpath}" "{os.readlink(p)}"')
                else:
                    cmds.append(f'write "{p}" "{gpath}"')
                    if p.stat().st_mode & 0o111:
                        cmds.append(f'set_inode_field "{gpath}" mode 0100755')
    cmd_file = td / "debugfs.cmds"
    cmd_file.write_text("\n".join(cmds) + "\n")
    subprocess.run(["/sbin/debugfs", "-w", "-f", str(cmd_file), str(root)], capture_output=True, text=True)
    with boot_raw.open("r+b") as f, root.open("rb") as r:
        f.seek(61 * MIB)
        f.write(r.read())

boot_qcow2 = SNAP_DIR / "boot.qcow2"
print("[snap] Converting boot.img -> boot.qcow2...", flush=True)
subprocess.run(["qemu-img", "convert", "-f", "raw", "-O", "qcow2", str(boot_raw), str(boot_qcow2)], check=True)
boot_raw.unlink()

# Create readonly OVMF vars and 64 MiB blank hot disk
vars_fd = SNAP_DIR / "vars.fd"
shutil.copy2("/usr/share/OVMF/OVMF_VARS_4M.fd", vars_fd)
hot_blank = SNAP_DIR / "hot-blank.raw"
with hot_blank.open("wb") as f:
    f.truncate(64 * MIB)

qmp_sock = SNAP_DIR / "qmp.sock"
serial_log = SNAP_DIR / "serial.log"
serial_log.write_text("")

qemu_cmd = [
    "qemu-system-x86_64", "-L", "/usr/share/qemu",
    "-machine", "q35,accel=tcg", "-cpu", "EPYC-Rome,check=off",
    "-smp", "3", "-m", "3072",
    "-drive", "if=pflash,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.fd",
    "-drive", f"if=pflash,format=raw,readonly=on,file={vars_fd}",
    "-drive", f"if=none,id=boot,format=qcow2,file={boot_qcow2}",
    "-device", "virtio-blk-pci,drive=boot",
    "-drive", f"if=none,id=fixtures,format=raw,readonly=on,file={FIXTURES}",
    "-device", "virtio-blk-pci,drive=fixtures",
    "-drive", f"if=none,id=hot,format=raw,readonly=on,file={hot_blank}",
    "-device", "virtio-blk-pci,drive=hot",
    "-qmp", f"unix:{qmp_sock},server,nowait",
    "-nic", "none",
    "-vga", "none", "-device", "VGA,romfile=/usr/share/seabios/vgabios-stdvga.bin",
    "-display", "none",
    "-serial", f"file:{serial_log}",
    "-no-reboot",
]

print("[snap] Booting PureDarwin once to capture desktop-ready snapshot (-smp 3 -m 3072)...", flush=True)
proc = subprocess.Popen(qemu_cmd, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, text=True)

qmp = None
for _ in range(50):
    if qmp_sock.exists():
        try:
            qmp = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
            qmp.settimeout(30.0)
            qmp.connect(str(qmp_sock))
            qmp.recv(4096)
            qmp.sendall(b'{"execute":"qmp_capabilities"}\n')
            qmp.recv(4096)
            break
        except Exception:
            qmp = None
    time.sleep(0.2)

t0 = time.time()
ready = False
while time.time() - t0 < 180:
    if proc.poll() is not None:
        print("[snap] ERROR: QEMU exited early:", proc.returncode, proc.stderr.read(), flush=True)
        sys.exit(1)
    if "OPENMAC_DESKTOP_READY" in serial_log.read_text(errors="replace"):
        ready = True
        print(f"[snap] OPENMAC_DESKTOP_READY at t={int(time.time()-t0)}s! Running savevm desktop-ready...", flush=True)
        break
    time.sleep(1.0)

if not ready:
    print("[snap] ERROR: Timed out waiting for OPENMAC_DESKTOP_READY", flush=True)
    proc.kill()
    sys.exit(1)

qmp.sendall(json.dumps({"execute": "human-monitor-command", "arguments": {"command-line": "savevm desktop-ready"}}).encode() + b"\n")
resp = qmp.recv(4096).decode(errors="replace")
print("[snap] savevm response:", resp.strip(), flush=True)
qmp.sendall(b'{"execute":"quit"}\n')
qmp.close()
proc.wait(timeout=15)
out = subprocess.check_output(["qemu-img", "snapshot", "-l", str(boot_qcow2)], text=True)
print("[snap] Snapshots in boot.qcow2:\n" + out, flush=True)
