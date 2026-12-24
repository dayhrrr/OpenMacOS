#!/usr/bin/env python3
"""Stage and run isolated PureDarwin 2026.12 QEMU VM for Chrome 158 GUI verification."""
import json
import os
import shutil
import socket
import subprocess
import sys
import time
from pathlib import Path
# Host directories default to the original author layout; override with OPENMAC_WORK / OPENMAC_LOGS / OPENMAC_REPO.
_WORK = os.environ.get("OPENMAC_WORK", "/workspace/openmacos-work").rstrip("/")
_LOGS = os.environ.get("OPENMAC_LOGS", "/workspace/openmacos-logs").rstrip("/")
_REPO = os.environ.get("OPENMAC_REPO", str(Path(__file__).resolve().parents[5])).rstrip("/")

BASE_IMG = Path(_WORK + "/puredarwin-2026.12.img")
FIXTURES_IMG = Path(_WORK + "/fixtures-shared.ext4")
_RUNNERS = Path(__file__).resolve().parents[2] / "scripts" / "runners"
STAGE_SCRIPT = Path(_WORK + "/stage-pd-vm.py")
if not STAGE_SCRIPT.is_file() and (_RUNNERS / "stage-pd-vm.py").is_file():
    STAGE_SCRIPT = _RUNNERS / "stage-pd-vm.py"
PATCH_DESKTOP = Path(_WORK + "/patch-boot-desktop.py")
if not PATCH_DESKTOP.is_file() and (_RUNNERS / "patch-boot-desktop.py").is_file():
    PATCH_DESKTOP = _RUNNERS / "patch-boot-desktop.py"

CHROME_DIR = Path(_WORK + "/parallel-chrome")
VM_DIR = CHROME_DIR / "vm-chrome-gui"
MERGED_OV = VM_DIR / "merged-overlay"
SHOTS_DIR = VM_DIR / "shots"
STAGED_DIR = VM_DIR / "staged"
BOOT_IMG = STAGED_DIR / "boot.img"
VARS_FD = VM_DIR / "vars.fd"
SERIAL_LOG = VM_DIR / "serial.log"
QMP_SOCK = VM_DIR / "qmp.sock"
GUEST_SCRIPT = VM_DIR / "guest-chrome-gui.sh"


def build_merged_overlay():
    if MERGED_OV.exists():
        shutil.rmtree(MERGED_OV)
    (MERGED_OV / "overlay" / "payload").mkdir(parents=True)
    (MERGED_OV / "fixtures").mkdir(parents=True)

    files = []
    for ov_dir in [CHROME_DIR / "out", CHROME_DIR / "runtime-fixes" / "out"]:
        mf = json.loads((ov_dir / "manifest.json").read_text())
        for entry in mf["files"]:
            src = ov_dir / "payload" / entry["file"]
            shutil.copy2(src, MERGED_OV / "overlay" / "payload" / entry["file"])
            files.append(entry)

    # Copy verification fixtures
    for fx in [
        CHROME_DIR / "out" / "fixtures" / "chrome-providers-fixture",
        CHROME_DIR / "runtime-fixes" / "out" / "fixtures" / "chrome-runtime-fixes-fixture",
    ]:
        if fx.is_file():
            shutil.copy2(fx, MERGED_OV / "fixtures" / fx.name)

    (MERGED_OV / "overlay" / "manifest.json").write_text(
        json.dumps({"format": 1, "files": files}, indent=2) + "\n"
    )
    print(f"Merged overlay built: {len(files)} payload files")


def stage_image():
    build_merged_overlay()
    if STAGED_DIR.exists():
        shutil.rmtree(STAGED_DIR)
    subprocess.run([
        "python3", str(STAGE_SCRIPT),
        "--runtime", str(MERGED_OV / "overlay"),
        "--probe-script", str(GUEST_SCRIPT),
        "--allow-overwrite",
        str(BASE_IMG),
        str(STAGED_DIR),
    ], check=True)
    subprocess.run(["python3", str(PATCH_DESKTOP), str(BOOT_IMG)], check=True)
    shutil.copy2("/usr/share/OVMF/OVMF_VARS_4M.fd", VARS_FD)
    print("Staged boot.img + desktop autologin + vars.fd")


def ppm_to_png(ppm_path: Path, png_path: Path):
    # Pure Python PPM (P6) -> PNG converter using PIL if available, else ffmpeg/convert
    try:
        from PIL import Image
        Image.open(ppm_path).save(png_path)
        return
    except Exception:
        pass
    for cmd in (
        ["ffmpeg", "-y", "-loglevel", "error", "-i", str(ppm_path), str(png_path)],
        ["convert", str(ppm_path), str(png_path)],
    ):
        if shutil.which(cmd[0]):
            subprocess.run(cmd, check=True)
            return
    # Pure python minimal PNG fallback
    import struct, zlib
    data = ppm_path.read_bytes()
    # P6\nW H\n255\n...
    parts = data.split(None, 3)
    w, h = int(parts[1]), int(parts[2])
    raw = parts[3]
    rows = b"".join(b"\x00" + raw[y * w * 3:(y + 1) * w * 3] for y in range(h))
    def chunk(tag, payload):
        return struct.pack(">I", len(payload)) + tag + payload + struct.pack(">I", zlib.crc32(tag + payload) & 0xFFFFFFFF)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(rows, 6)) + chunk(b"IEND", b"")
    png_path.write_bytes(png)


class QMPClient:
    def __init__(self, sock_path: Path):
        self.sock = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        self.sock.settimeout(10.0)
        self.sock.connect(str(sock_path))
        self.f = self.sock.makefile("rwb", buffering=0)
        self._recv()  # greeting
        self.cmd("qmp_capabilities")

    def _recv(self):
        line = self.f.readline()
        return json.loads(line.decode()) if line else {}

    def cmd(self, execute, arguments=None):
        msg = {"execute": execute}
        if arguments:
            msg["arguments"] = arguments
        self.f.write((json.dumps(msg) + "\n").encode())
        while True:
            resp = self._recv()
            if "return" in resp or "error" in resp:
                return resp

    def screendump(self, ppm_path: Path):
        return self.cmd("screendump", {"filename": str(ppm_path)})

    def close(self):
        try:
            self.sock.close()
        except Exception:
            pass


def run_vm(max_seconds=360):
    SHOTS_DIR.mkdir(parents=True, exist_ok=True)
    for p in [SERIAL_LOG, QMP_SOCK]:
        if p.exists():
            p.unlink()

    cmd = [
        "qemu-system-x86_64",
        "-L", "/usr/share/qemu",
        "-machine", "q35,accel=tcg",
        "-cpu", "EPYC-Rome,check=off",
        "-smp", "2",
        "-m", "3072",
        "-drive", "if=pflash,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.fd",
        "-drive", f"if=pflash,format=raw,file={VARS_FD}",
        "-drive", f"if=none,id=boot,format=raw,file={BOOT_IMG},snapshot=on",
        "-device", "virtio-blk-pci,drive=boot",
        "-drive", f"if=none,id=fixtures,format=raw,file={FIXTURES_IMG},readonly=on",
        "-device", "virtio-blk-pci,drive=fixtures",
        "-qmp", f"unix:{QMP_SOCK},server,nowait",
        "-nic", "none",
        "-vga", "none",
        "-device", "VGA,romfile=/usr/share/seabios/vgabios-stdvga.bin",
        "-display", "none",
        "-serial", f"file:{SERIAL_LOG}",
        "-no-reboot",
    ]
    proc = subprocess.Popen(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE)
    print(f"Started QEMU pid={proc.pid}")

    # Wait for QMP socket
    qmp = None
    for _ in range(30):
        if QMP_SOCK.exists():
            try:
                qmp = QMPClient(QMP_SOCK)
                break
            except Exception:
                pass
        time.sleep(0.5)

    seen_shots = set()
    t0 = time.time()
    done = False
    try:
        while time.time() - t0 < max_seconds:
            if proc.poll() is not None:
                print(f"QEMU exited with {proc.returncode}")
                break
            if SERIAL_LOG.is_file():
                txt = SERIAL_LOG.read_text(errors="replace")
                for line in txt.splitlines():
                    if "OPENMAC_SHOT " in line:
                        tag = line.split("OPENMAC_SHOT ", 1)[1].strip().split()[0]
                        if tag and tag not in seen_shots and qmp:
                            seen_shots.add(tag)
                            ppm = SHOTS_DIR / f"{tag}.ppm"
                            png = SHOTS_DIR / f"{tag}.png"
                            try:
                                qmp.screendump(ppm)
                                time.sleep(0.3)
                                if ppm.is_file() and ppm.stat().st_size > 100:
                                    ppm_to_png(ppm, png)
                                    print(f"Captured shot: {png.name} ({png.stat().st_size} bytes)", flush=True)
                            except Exception as e:
                                print(f"Shot {tag} failed: {e}", flush=True)
                if "OPENMAC_PROBE_COMPLETE" in txt:
                    done = True
                    print("OPENMAC_PROBE_COMPLETE detected!", flush=True)
                    break
            time.sleep(2.0)
    finally:
        if qmp:
            qmp.close()
        if proc.poll() is None:
            proc.terminate()
            try:
                proc.wait(timeout=5)
            except subprocess.TimeoutExpired:
                proc.kill()
        print(f"Run finished in {time.time() - t0:.1f}s (done={done}, shots={sorted(seen_shots)})")


if __name__ == "__main__":
    if "--no-stage" not in sys.argv:
        stage_image()
    run_vm(max_seconds=360)
