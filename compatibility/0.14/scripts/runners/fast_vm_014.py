#!/usr/bin/env python3
"""Fast hot-boot runner using desktop-ready QEMU snapshot + /dev/rdiskN hot tar payload.
Usage: python3 fast_vm_014.py <run_name> <run_sh_path> [--overlay <overlay_dir>] [--timeout 180]
"""
import argparse, io, json, os, re, shutil, socket, subprocess, sys, tarfile, tempfile, time
from pathlib import Path

MIB = 1024 * 1024
# Host directories default to the original author layout; override with OPENMAC_WORK / OPENMAC_LOGS / OPENMAC_REPO.
_WORK = os.environ.get("OPENMAC_WORK", "/workspace/openmacos-work").rstrip("/")
_LOGS = os.environ.get("OPENMAC_LOGS", "/workspace/openmacos-logs").rstrip("/")
_REPO = os.environ.get("OPENMAC_REPO", str(Path(__file__).resolve().parents[4])).rstrip("/")
SNAP_DIR = Path(_WORK + "/snap-014")
LOG_DIR = Path(_LOGS + "")
FIXTURES = Path(_WORK + "/fixtures-shared.ext4")

def build_hot_disk(dest: Path, run_sh: Path, overlay_dir: Path | None):
    buf = io.BytesIO()
    with tarfile.open(fileobj=buf, mode="w") as tf:
        # Add run.sh (wrapped to install any overlay files first if present)
        apply_lines = ["#!/bin/sh", "set -e"]
        if overlay_dir and (overlay_dir / "manifest.json").is_file():
            mf = json.loads((overlay_dir / "manifest.json").read_text())
            for e in mf.get("files", []):
                src = overlay_dir / "payload" / e["file"]
                if src.is_file():
                    arc = f"files/{e['file']}"
                    tf.add(str(src), arcname=arc)
                    target = e["target"]
                    parent = str(Path(target).parent)
                    apply_lines.append(f'mkdir -p "{parent}"')
                    apply_lines.append(f'cp -f "/tmp/openmac-hot/{arc}" "{target}"')
        apply_lines.append("sh /tmp/openmac-hot/user_run.sh")
        wrapper = ("\n".join(apply_lines) + "\n").encode()
        ti = tarfile.TarInfo("run.sh")
        ti.size = len(wrapper)
        ti.mode = 0o755
        tf.addfile(ti, io.BytesIO(wrapper))
        tf.add(str(run_sh), arcname="user_run.sh")

    tar_bytes = buf.getvalue()
    # Header sector: "OPENMAC_HOT\n" padded to 512 bytes, followed by tar, padded to 64 MiB
    hdr = b"OPENMAC_HOT\n" + b"\0" * (512 - 12)
    with dest.open("wb") as f:
        f.write(hdr)
        f.write(tar_bytes)
        total = ((512 + len(tar_bytes) + 65535) // 65536) * 65536
        f.truncate(total)

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("run_name")
    ap.add_argument("run_sh", type=Path)
    ap.add_argument("--overlay", type=Path, default=None)
    ap.add_argument("--timeout", type=int, default=180)
    ap.add_argument("--slot", type=int, default=1)
    args = ap.parse_args()

    work = Path(f"{_WORK}/fast-{args.run_name}")
    if work.exists():
        shutil.rmtree(work)
    work.mkdir(parents=True)

    hot_raw = work / "hot.raw"
    build_hot_disk(hot_raw, args.run_sh, args.overlay)

    # Create a tiny copy-on-write qcow2? Actually -snapshot on boot.qcow2 with -loadvm desktop-ready works directly!
    boot_file = SNAP_DIR / ("boot.qcow2" if args.slot == 1 else f"boot-slot{args.slot}.qcow2")
    if not boot_file.exists():
        shutil.copy2(SNAP_DIR / "boot.qcow2", boot_file)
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
    print(f"[fast] Launching {args.run_name} from desktop-ready snapshot (timeout {args.timeout}s)...", flush=True)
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

    def take_shot(name: str):
        if not qmp:
            return
        ppm = LOG_DIR / f"{name}.ppm"
        png = LOG_DIR / f"{name}.png"
        try:
            qmp.sendall((json.dumps({"execute": "screendump", "arguments": {"filename": str(ppm)}}) + "\n").encode())
            qmp.recv(4096)
            time.sleep(0.4)
            if ppm.exists():
                subprocess.run(["python3", "-c", f"from PIL import Image; Image.open('{ppm}').save('{png}')"], check=False)
                print(f"[shot] Captured {png}", flush=True)
        except Exception as e:
            print(f"[shot] Error {name}: {e}", flush=True)

    seen_shots = set()
    done = False
    while time.time() - t0 < args.timeout:
        if proc.poll() is not None:
            print(f"[fast] QEMU exited rc={proc.returncode} at t={int(time.time()-t0)}s stderr={proc.stderr.read()[:300]}", flush=True)
            break
        txt = serial_log.read_text(errors="replace")
        for m in re.finditer(r"OPENMAC_SHOT\s+([A-Za-z0-9_.-]+)", txt):
            sname = m.group(1)
            if sname not in seen_shots:
                seen_shots.add(sname)
                take_shot(sname)
        if "OPENMAC_PROBE_COMPLETE" in txt:
            print(f"[fast] OPENMAC_PROBE_COMPLETE at t={int(time.time()-t0)}s!", flush=True)
            done = True
            break
        time.sleep(1.0)

    if not done and proc.poll() is None:
        print(f"[fast] Timeout at {args.timeout}s, taking final shot...", flush=True)
        take_shot(f"{args.run_name}-timeout")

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

    out_log = LOG_DIR / f"fast-{args.run_name}-serial.log"
    shutil.copy2(serial_log, out_log)
    print(f"[fast] Saved log to {out_log}", flush=True)

if __name__ == "__main__":
    main()
