#!/usr/bin/env python3
import json, os, re, shutil, socket, subprocess, sys, time
from pathlib import Path
# Look for fast_vm_014.py next to this script (repository layout) or in OPENMAC_WORK.
sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(1, os.environ.get("OPENMAC_WORK", "/workspace/openmacos-work"))
import fast_vm_014
_WORK = os.environ.get("OPENMAC_WORK", "/workspace/openmacos-work").rstrip("/")
_LOGS = os.environ.get("OPENMAC_LOGS", "/workspace/openmacos-logs").rstrip("/")

SNAP_DIR = Path(_WORK + "/snap-014")
LOG_DIR = Path(_LOGS + "")
FIXTURES = Path(_WORK + "/fixtures-shared.ext4")
RUN_NAME = "word-r27"
RUN_SH = Path(_WORK + "/run-word-r27.sh")
OVERLAY = Path(_WORK + "/hot-delta-r31")
TIMEOUT = 630

work = Path(f"{_WORK}/fast-{RUN_NAME}")
if work.exists():
    shutil.rmtree(work)
work.mkdir(parents=True)
hot_raw = work / "hot.raw"
fast_vm_014.build_hot_disk(hot_raw, RUN_SH, OVERLAY)

boot_file = SNAP_DIR / "boot.qcow2"
qmp_sock = work / "qmp.sock"
serial_log = work / "serial.log"
serial_log.write_text("")

qemu_cmd = [
    "qemu-system-x86_64", "-L", "/usr/share/qemu",
    "-machine", "q35,accel=tcg", "-cpu", "EPYC-Rome,check=off",
    "-smp", "3", "-m", "3072",
    "-drive", "if=pflash,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.fd",
    "-drive", f"if=pflash,format=raw,readonly=on,file={SNAP_DIR / 'vars.fd'}",
    "-drive", f"if=none,id=boot,format=qcow2,file={boot_file}",
    "-device", "virtio-blk-pci,drive=boot",
    "-drive", f"if=none,id=fixtures,format=raw,readonly=on,file={FIXTURES}",
    "-device", "virtio-blk-pci,drive=fixtures",
    "-drive", f"if=none,id=hot,format=raw,readonly=on,file={hot_raw}",
    "-device", "virtio-blk-pci,drive=hot",
    "-loadvm", "desktop-ready",
    "-qmp", f"unix:{qmp_sock},server,nowait",
    "-nic", "none",
    "-vga", "none", "-device", "VGA,romfile=/usr/share/seabios/vgabios-stdvga.bin",
    "-display", "none",
    "-serial", f"file:{serial_log}",
    "-no-reboot",
]

t0 = time.time()
print(f"[r27] Launching {RUN_NAME} (timeout {TIMEOUT}s)...", flush=True)
proc = subprocess.Popen(qemu_cmd, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, text=True)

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

def qmp_cmd(obj):
    if not qmp:
        return None
    qmp.sendall((json.dumps(obj) + "\n").encode())
    try:
        return qmp.recv(4096).decode(errors="replace").strip()
    except Exception as e:
        return f"ERR:{e}"

def hmc(cmd):
    return qmp_cmd({"execute": "human-monitor-command", "arguments": {"command-line": cmd}})

def take_shot(name):
    ppm = LOG_DIR / f"{name}.ppm"
    png = LOG_DIR / f"{name}.png"
    qmp_cmd({"execute": "screendump", "arguments": {"filename": str(ppm)}})
    time.sleep(0.4)
    if ppm.exists():
        subprocess.run(["python3", "-c", f"from PIL import Image; Image.open('{ppm}').save('{png}')"], check=False)
        print(f"[shot] Captured {png}", flush=True)

seen_shots = set()
did_drag = False
done = False

while time.time() - t0 < TIMEOUT:
    if proc.poll() is not None:
        print(f"[r27] QEMU exited rc={proc.returncode} at t={int(time.time()-t0)}s", flush=True)
        break
    txt = serial_log.read_text(errors="replace")
    for m in re.finditer(r"OPENMAC_SHOT\s+([A-Za-z0-9_.-]+)", txt):
        sname = m.group(1)
        if sname not in seen_shots:
            seen_shots.add(sname)
            take_shot(sname)
    if not did_drag and "OPENMAC_DRAG_AND_CLICK" in txt:
        did_drag = True
        print(f"[r27] Moving cursor to modal title bar (640, 64) at t={int(time.time()-t0)}s...", flush=True)
        for _ in range(12):
            hmc("mouse_move 0 -28")
            time.sleep(0.10)
        time.sleep(2.5)
        print("[r27] Dragging modal UP by 40px...", flush=True)
        hmc("mouse_button 1")
        time.sleep(0.4)
        for _ in range(10):
            hmc("mouse_move 0 -4")
            time.sleep(0.12)
        time.sleep(0.5)
        hmc("mouse_button 0")
        time.sleep(2.0)
        take_shot("r27-word-after-drag")

        print("[r27] Moving cursor to 'Skip to read-only mode >' (+190, +670) -> ~(830, 694)...", flush=True)
        for _ in range(10):
            hmc("mouse_move 19 67")
            time.sleep(0.12)
        time.sleep(3.5)
        take_shot("r27-word-aim")
        print("[r27] Clicking 'Skip to read-only mode >'...", flush=True)
        hmc("mouse_button 1")
        time.sleep(0.25)
        hmc("mouse_button 0")
        print("[r27] Click sent!", flush=True)
    if "OPENMAC_PROBE_COMPLETE" in txt:
        print(f"[r27] OPENMAC_PROBE_COMPLETE at t={int(time.time()-t0)}s!", flush=True)
        done = True
        break
    time.sleep(1.0)

if not done and proc.poll() is None:
    print(f"[r27] Timeout at {TIMEOUT}s, taking final shot...", flush=True)
    take_shot("word-r27-timeout")

try:
    qmp_cmd({"execute": "quit"})
    if qmp:
        qmp.close()
except Exception:
    pass
try:
    proc.wait(timeout=10)
except Exception:
    proc.kill()

out_log = LOG_DIR / f"fast-{RUN_NAME}-serial.log"
shutil.copy2(serial_log, out_log)
print(f"[r27] Saved log to {out_log}", flush=True)
