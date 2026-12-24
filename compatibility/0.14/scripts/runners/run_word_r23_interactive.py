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
RUN_NAME = "word-r23"
RUN_SH = Path(_WORK + "/run-word-r23.sh")
OVERLAY = Path(_WORK + "/hot-delta-r27")
TIMEOUT = 520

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
print(f"[r23] Launching {RUN_NAME} (timeout {TIMEOUT}s)...", flush=True)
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
        return qmp.recv(4096).decode(errors="replace")
    except Exception as e:
        return f"ERR:{e}"

def take_shot(name):
    ppm = LOG_DIR / f"{name}.ppm"
    png = LOG_DIR / f"{name}.png"
    qmp_cmd({"execute": "screendump", "arguments": {"filename": str(ppm)}})
    time.sleep(0.4)
    if ppm.exists():
        subprocess.run(["python3", "-c", f"from PIL import Image; Image.open('{ppm}').save('{png}')"], check=False)
        print(f"[shot] Captured {png}", flush=True)

def send_rel_move(dx, dy, steps=10):
    sx = dx // steps
    sy = dy // steps
    rx = dx - sx * steps
    ry = dy - sy * steps
    for i in range(steps):
        mx = sx + (rx if i == steps - 1 else 0)
        my = sy + (ry if i == steps - 1 else 0)
        qmp_cmd({"execute": "input-send-event", "arguments": {"events": [
            {"type": "rel", "data": {"axis": "x", "value": mx}},
            {"type": "rel", "data": {"axis": "y", "value": my}},
        ]}})
        time.sleep(0.05)

def send_click():
    qmp_cmd({"execute": "input-send-event", "arguments": {"events": [
        {"type": "btn", "data": {"down": True, "button": "left"}}
    ]}})
    time.sleep(0.15)
    qmp_cmd({"execute": "input-send-event", "arguments": {"events": [
        {"type": "btn", "data": {"down": False, "button": "left"}}
    ]}})

seen_shots = set()
did_click = False
did_keys = False
done = False

while time.time() - t0 < TIMEOUT:
    if proc.poll() is not None:
        print(f"[r23] QEMU exited rc={proc.returncode} at t={int(time.time()-t0)}s", flush=True)
        break
    txt = serial_log.read_text(errors="replace")
    for m in re.finditer(r"OPENMAC_SHOT\s+([A-Za-z0-9_.-]+)", txt):
        sname = m.group(1)
        if sname not in seen_shots:
            seen_shots.add(sname)
            take_shot(sname)
    if not did_click and "OPENMAC_INTERACT_CLICK" in txt:
        did_click = True
        print(f"[r23] Sending relative move (+185, +326) to 'Skip to read-only mode >' at t={int(time.time()-t0)}s...", flush=True)
        send_rel_move(185, 326, steps=12)
        time.sleep(0.5)
        take_shot("r23-word-aim")
        send_click()
        print("[r23] Sent left click!", flush=True)
    if not did_keys and "OPENMAC_INTERACT_KEYS" in txt:
        did_keys = True
        print(f"[r23] Sending Escape + Return keys at t={int(time.time()-t0)}s...", flush=True)
        for k in ["esc", "ret"]:
            qmp_cmd({"execute": "send-key", "arguments": {"keys": [{"type": "qcode", "data": k}]}})
            time.sleep(1.5)
    if "OPENMAC_PROBE_COMPLETE" in txt:
        print(f"[r23] OPENMAC_PROBE_COMPLETE at t={int(time.time()-t0)}s!", flush=True)
        done = True
        break
    time.sleep(1.0)

if not done and proc.poll() is None:
    print(f"[r23] Timeout at {TIMEOUT}s, taking final shot...", flush=True)
    take_shot("word-r23-timeout")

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
print(f"[r23] Saved log to {out_log}", flush=True)
