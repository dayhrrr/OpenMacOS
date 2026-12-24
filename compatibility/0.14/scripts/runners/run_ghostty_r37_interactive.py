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
RUN_NAME = "ghostty-r37"
RUN_SH = Path(_WORK + "/run-ghostty-r37.sh")
OVERLAY = Path(_WORK + "/hot-delta-r36")
TIMEOUT = 260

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
print(f"[r37] Launching {RUN_NAME} (timeout {TIMEOUT}s)...", flush=True)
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

def type_text(s):
    for ch in s:
        if ch == ' ':
            hmc("sendkey spc")
        elif ch == '_':
            hmc("sendkey shift-minus")
        elif ch == '\n':
            hmc("sendkey ret")
        elif ch.isupper():
            hmc(f"sendkey shift-{ch.lower()}")
        else:
            hmc(f"sendkey {ch}")
        time.sleep(0.28)

seen_shots = set()
did_type = False
did_supert = False
did_ctrlt = False
done = False

while time.time() - t0 < TIMEOUT:
    if proc.poll() is not None:
        print(f"[r37] QEMU exited rc={proc.returncode} at t={int(time.time()-t0)}s", flush=True)
        break
    txt = serial_log.read_text(errors="replace")
    for m in re.finditer(r"OPENMAC_SHOT\s+([A-Za-z0-9_.-]+)", txt):
        sname = m.group(1)
        if sname not in seen_shots:
            seen_shots.add(sname)
            take_shot(sname)
    if not did_type and "OPENMAC_GHOSTTY_TYPE" in txt:
        did_type = True
        print("[r37] Clicking center (640,400), settling 2s, typing 'echo OPENMAC_GHOSTTY_OK'...", flush=True)
        hmc("mouse_button 1")
        time.sleep(0.15)
        hmc("mouse_button 0")
        time.sleep(2.0)
        type_text("echo OPENMAC_GHOSTTY_OK\n")
        print("[r37] Done typing echo!", flush=True)
    if not did_supert and "OPENMAC_GHOSTTY_SUPERT" in txt:
        did_supert = True
        r1 = hmc("sendkey super_l-t")
        print(f"[r37] sendkey super_l-t -> {r1}", flush=True)
        if r1 and ("invalid" in r1.lower() or "err" in r1.lower()):
            r2 = hmc("sendkey meta_l-t")
            print(f"[r37] fallback sendkey meta_l-t -> {r2}", flush=True)
    if not did_ctrlt and "OPENMAC_GHOSTTY_CTRLT" in txt:
        did_ctrlt = True
        r3 = hmc("sendkey ctrl-t")
        print(f"[r37] sendkey ctrl-t -> {r3}", flush=True)
        time.sleep(6.0)
        print("[r37] Typing 'echo TAB2_OK'...", flush=True)
        type_text("echo TAB2_OK\n")
        print("[r37] Done typing TAB2_OK!", flush=True)
    if "OPENMAC_PROBE_COMPLETE" in txt:
        print(f"[r37] OPENMAC_PROBE_COMPLETE at t={int(time.time()-t0)}s!", flush=True)
        done = True
        break
    time.sleep(0.5)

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
print(f"[r37] Saved log to {out_log}", flush=True)
