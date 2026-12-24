#!/usr/bin/env python3
"""Stage and run an OpenMac 0.14 PureDarwin 2026.12 VM with QMP screendumps."""
import json, os, re, shutil, socket, subprocess, sys, tempfile, time
from pathlib import Path

MIB = 1024 * 1024
# Host directories default to the original author layout; override with OPENMAC_WORK / OPENMAC_LOGS / OPENMAC_REPO.
_WORK = os.environ.get("OPENMAC_WORK", "/workspace/openmacos-work").rstrip("/")
_LOGS = os.environ.get("OPENMAC_LOGS", "/workspace/openmacos-logs").rstrip("/")
_REPO = os.environ.get("OPENMAC_REPO", str(Path(__file__).resolve().parents[4])).rstrip("/")
RUN_NAME = sys.argv[1]
PROBE_SCRIPT = Path(sys.argv[2])
TIMEOUT_S = int(sys.argv[3]) if len(sys.argv) > 3 else 480
INSTALL_GHOSTTY = True

VM_DIR = Path(f"{_WORK}/{RUN_NAME}")
LOG_DIR = Path(_LOGS + "")
BASE_IMG = Path(_WORK + "/puredarwin-2026.12.img")
OVERLAY = Path(_WORK + "/overlay-014")
FIXTURES = Path(_WORK + "/fixtures-shared.ext4")
GHOSTTY_APP = Path(_WORK + "/parallel-ghostty/work/dmg-extract/Ghostty.app")

if VM_DIR.exists():
    shutil.rmtree(VM_DIR)

print(f"[stage] Staging {RUN_NAME} with {PROBE_SCRIPT.name}...", flush=True)
subprocess.run([
    "python3", _REPO + "/compatibility/0.14/tools/stage-pd-vm.py",
    str(BASE_IMG), str(VM_DIR),
    "--fixtures-img", str(FIXTURES),
    "--runtime", str(OVERLAY),
    "--probe-script", str(PROBE_SCRIPT),
    "--allow-overwrite",
], check=True)

boot_img = VM_DIR / "boot.img"

# Inject Ghostty.app + patch serial=3 + SWC_WAIT_HW_FB=0 + autologin
print("[stage] Patching boot desktop + installing Ghostty.app...", flush=True)
with boot_img.open("r+b") as f:
    efi = bytearray(f.read(61 * MIB))
    efi = efi.replace(b"gopconsole=1", b"serial=3    ")
    f.seek(0)
    f.write(efi)

with tempfile.TemporaryDirectory() as td:
    td = Path(td)
    root = td / "root.ext4"
    with boot_img.open("rb") as f, root.open("wb") as r:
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
    if INSTALL_GHOSTTY and GHOSTTY_APP.is_dir():
        # Recursively add Ghostty.app into /Applications/Ghostty.app
        cmds.append("mkdir /Applications/Ghostty.app")
        for dirpath, dirnames, filenames in os.walk(GHOSTTY_APP):
            rel = Path(dirpath).relative_to(GHOSTTY_APP)
            guest_dir = "/Applications/Ghostty.app" if str(rel) == "." else f"/Applications/Ghostty.app/{rel.as_posix()}"
            for d in sorted(dirnames):
                p = Path(dirpath) / d
                if p.is_symlink():
                    target = os.readlink(p)
                    cmds.append(f'symlink "{guest_dir}/{d}" "{target}"')
                else:
                    cmds.append(f'mkdir "{guest_dir}/{d}"')
            for fn in sorted(filenames):
                p = Path(dirpath) / fn
                gpath = f"{guest_dir}/{fn}"
                if p.is_symlink():
                    target = os.readlink(p)
                    cmds.append(f'symlink "{gpath}" "{target}"')
                else:
                    cmds.append(f'write "{p}" "{gpath}"')
                    mode = p.stat().st_mode & 0o777
                    if mode & 0o111:
                        cmds.append(f'set_inode_field "{gpath}" mode 0100755')
    cmd_file = td / "debugfs.cmds"
    cmd_file.write_text("\n".join(cmds) + "\n")
    r = subprocess.run(["/sbin/debugfs", "-w", "-f", str(cmd_file), str(root)], capture_output=True, text=True)
    if r.returncode != 0:
        print("debugfs stderr:", r.stderr[:500], flush=True)

    with boot_img.open("r+b") as f, root.open("rb") as r:
        f.seek(61 * MIB)
        f.write(r.read())

# Copy OVMF VARS
vars_fd = VM_DIR / "vars.fd"
shutil.copy2("/usr/share/OVMF/OVMF_VARS_4M.fd", vars_fd)

# Check if another qemu is running
other_qemu = subprocess.run(["pgrep", "-f", "qemu-system-x86_64"], capture_output=True).returncode == 0
smp = "2" if other_qemu else "4"
mem = "3072" if other_qemu else "4096"
print(f"[qemu] Launching {RUN_NAME} (-smp {smp} -m {mem}, timeout {TIMEOUT_S}s)...", flush=True)

qmp_sock = VM_DIR / "qmp.sock"
serial_log = VM_DIR / "serial.log"
serial_log.write_text("")

qemu_cmd = [
    "qemu-system-x86_64", "-L", "/usr/share/qemu",
    "-machine", "q35,accel=tcg", "-cpu", "EPYC-Rome,check=off",
    "-smp", smp, "-m", mem,
    "-drive", "if=pflash,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.fd",
    "-drive", f"if=pflash,format=raw,file={vars_fd}",
    "-drive", f"if=none,id=boot,format=raw,file={boot_img},snapshot=on",
    "-device", "virtio-blk-pci,drive=boot",
    "-drive", f"if=none,id=fixtures,format=raw,file={FIXTURES},readonly=on",
    "-device", "virtio-blk-pci,drive=fixtures",
    "-qmp", f"unix:{qmp_sock},server,nowait",
    "-nic", "none",
    "-vga", "none", "-device", "VGA,romfile=/usr/share/seabios/vgabios-stdvga.bin",
    "-display", "none",
    "-serial", f"file:{serial_log}",
    "-no-reboot",
]

proc = subprocess.Popen(qemu_cmd, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, text=True)

# Connect QMP
qmp = None
for _ in range(50):
    if qmp_sock.exists():
        try:
            qmp = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
            qmp.settimeout(5.0)
            qmp.connect(str(qmp_sock))
            qmp.recv(4096)
            qmp.sendall(b'{"execute":"qmp_capabilities"}\n')
            qmp.recv(4096)
            break
        except Exception:
            qmp = None
    time.sleep(0.2)

def take_shot(name: str):
    if not qmp:
        return
    ppm = LOG_DIR / f"{name}.ppm"
    png = LOG_DIR / f"{name}.png"
    try:
        cmd = json.dumps({"execute": "screendump", "arguments": {"filename": str(ppm)}}) + "\n"
        qmp.sendall(cmd.encode())
        qmp.recv(4096)
        time.sleep(0.5)
        if ppm.exists():
            subprocess.run(["python3", "-c", f"from PIL import Image; Image.open('{ppm}').save('{png}')"], check=False)
            if not png.exists():
                subprocess.run(["convert", str(ppm), str(png)], check=False)
            print(f"[shot] Captured {png}", flush=True)
    except Exception as e:
        print(f"[shot] Error {name}: {e}", flush=True)

seen_shots = set()
t0 = time.time()
done = False
while time.time() - t0 < TIMEOUT_S:
    if proc.poll() is not None:
        print(f"[qemu] Exited with code {proc.returncode} at t={int(time.time()-t0)}s", flush=True)
        break
    txt = serial_log.read_text(errors="replace")
    for m in re.finditer(r"OPENMAC_SHOT\s+([A-Za-z0-9_.-]+)", txt):
        sname = m.group(1)
        if sname not in seen_shots:
            seen_shots.add(sname)
            take_shot(sname)
    if "OPENMAC_PROBE_COMPLETE" in txt:
        print(f"[qemu] OPENMAC_PROBE_COMPLETE at t={int(time.time()-t0)}s!", flush=True)
        done = True
        break
    time.sleep(1.5)

if not done and proc.poll() is None:
    print(f"[qemu] Timeout at {TIMEOUT_S}s, taking final shot and quitting...", flush=True)
    take_shot(f"{RUN_NAME}-timeout")

try:
    if qmp:
        qmp.sendall(b'{"execute":"quit"}\n')
        qmp.close()
except Exception:
    pass
try:
    proc.wait(timeout=10)
except Exception:
    proc.kill()

shutil.copy2(serial_log, LOG_DIR / f"{RUN_NAME}-serial.log")
print(f"[done] Serial log saved to {LOG_DIR / (RUN_NAME + '-serial.log')}", flush=True)
