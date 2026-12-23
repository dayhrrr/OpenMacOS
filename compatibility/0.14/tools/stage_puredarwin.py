#!/usr/bin/env python3
"""GPT-aware PureDarwin 2026.12 / OpenMacOS VM image stager.

Fixes 4 hard limitations of legacy compatibility/0.11/stage-vm.py:
1. Dynamically parses the GPT partition table to locate the ext4 root partition
   (works on puredarwin-2026.12.img at 61 MiB / 1921 MiB AND OpenMac 0.11 at 65 MiB / 6144 MiB).
2. Removes the arbitrary 32-file manifest cap.
3. Allows /System/Library/PrivateFrameworks/, /usr/local/lib/, /Library/LaunchDaemons/, and /etc/.
4. Supports --fast-argon to set SWC_WAIT_HW_FB=0 in /etc/neuswc.env (saves 30s per QEMU boot).

Never modifies the source boot image; always writes a new disposable copy.
"""

from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path, PurePosixPath
import plistlib
import re
import shutil
import stat
import struct
import subprocess
import sys
import tempfile

MIB = 1024 * 1024
ALLOWED_PREFIXES = (
    "/usr/lib/",
    "/usr/local/lib/",
    "/System/Library/Frameworks/",
    "/System/Library/PrivateFrameworks/",
    "/Library/LaunchDaemons/",
    "/etc/",
)
SYSTEM_TOOLS = {
    "/usr/bin/login",
    "/usr/bin/ping",
    "/usr/sbin/arp",
    "/usr/sbin/ifconfig",
    "/usr/sbin/netstat",
    "/usr/sbin/route",
}


def find_ext4_partition(image: Path) -> tuple[int, int]:
    """Return (start_bytes, size_bytes) of the first ext4 partition in a GPT disk image."""
    with image.open("rb") as f:
        f.seek(512)
        hdr = f.read(92)
        sig, _rev, _hsz, _crc, _res, _cur, _bak, _fl, _ll, _guid, part_lba, num_parts, part_sz, _pcrc = (
            struct.unpack("<8sIIIIQQQQ16sQIII", hdr)
        )
        if sig != b"EFI PART":
            raise ValueError(f"Not a GPT disk image: {image}")
        f.seek(part_lba * 512)
        for _ in range(num_parts):
            ent = f.read(part_sz)
            ptype, _pguid, first_lba, last_lba, _attrs = struct.unpack("<16s16sQQQ", ent[:56])
            if ptype == bytes(16):
                continue
            start_b = first_lba * 512
            size_b = (last_lba - first_lba + 1) * 512
            pos = f.tell()
            f.seek(start_b + 1080)
            magic = f.read(2)
            f.seek(pos)
            if magic == b"\x53\xef":
                return start_b, size_b
    raise ValueError(f"No ext4 root partition found in GPT of {image}")


def sparse_transfer(src, dst, length: int) -> None:
    for remaining in range(length, 0, -MIB):
        count = min(MIB, remaining)
        block = src.read(count)
        if len(block) != count:
            raise EOFError("truncated disk image")
        if block.count(0) == count:
            dst.seek(count, 1)
        else:
            dst.write(block)


def run_debugfs(exe: str, image: Path, cmd: str, write: bool = False) -> str:
    args = [exe, *(["-w"] if write else []), "-R", cmd, str(image)]
    return subprocess.run(args, check=True, text=True, capture_output=True).stdout


def quote(path: Path) -> str:
    s = str(path)
    if any(c in s for c in ('"', "\\", "\n", "\r")):
        raise ValueError(f"unsupported path: {s}")
    return f'"{s}"'


def install_file(
    exe: str,
    partition: Path,
    scratch: Path,
    host: Path,
    guest: str,
    mode: int,
    previous: str | None = None,
    allow_overwrite: bool = False,
) -> None:
    for parent in reversed(PurePosixPath(guest).parents):
        if str(parent) == "/":
            continue
        state = run_debugfs(exe, partition, f"stat {parent}")
        if "Inode:" not in state:
            run_debugfs(exe, partition, f"mkdir {parent}", True)
    state = run_debugfs(exe, partition, f"stat {guest}")
    check = scratch / "check"
    check.unlink(missing_ok=True)
    if "Inode:" in state:
        if previous is not None:
            run_debugfs(exe, partition, f"dump {guest} {quote(check)}")
            actual = hashlib.sha256(check.read_bytes()).hexdigest()
            check.unlink()
            if actual != previous:
                raise ValueError(f"previous SHA-256 mismatch at {guest}: expected {previous}, got {actual}")
            run_debugfs(exe, partition, f"rm {guest}", True)
        elif allow_overwrite:
            run_debugfs(exe, partition, f"rm {guest}", True)
        else:
            raise ValueError(f"destination already exists without previous hash: {guest}")
    run_debugfs(exe, partition, f"write {quote(host.resolve())} {guest}", True)
    run_debugfs(exe, partition, f"set_inode_field {guest} mode 0{(stat.S_IFREG | mode):o}", True)
    run_debugfs(exe, partition, f"dump {guest} {quote(check)}")
    if not check.is_file() or check.read_bytes() != host.read_bytes():
        raise ValueError(f"readback verification failed for {guest}")
    check.unlink(missing_ok=True)


def install_overlay(exe: str, partition: Path, scratch: Path, overlay_dir: Path, allow_overwrite: bool) -> int:
    mf = overlay_dir / "manifest.json"
    if not mf.is_file():
        mf = overlay_dir / "manifest-fragment.json"
    data = json.loads(mf.read_text())
    if data.get("format") != 1:
        raise ValueError(f"unsupported manifest format in {mf}")
    count = 0
    for entry in data["files"]:
        guest, fname = entry["target"], entry["file"]
        if not (guest.startswith(ALLOWED_PREFIXES) or guest in SYSTEM_TOOLS):
            raise ValueError(f"disallowed guest target: {guest}")
        if not re.fullmatch(r"/[A-Za-z0-9_./+\-]+", guest) or ".." in PurePosixPath(guest).parts:
            raise ValueError(f"invalid guest target: {guest}")
        host = overlay_dir / "payload" / fname
        if hashlib.sha256(host.read_bytes()).hexdigest() != entry["sha256"]:
            raise ValueError(f"SHA-256 mismatch for payload {fname}")
        mode = int(str(entry.get("mode", "755")), 8)
        install_file(exe, partition, scratch, host, guest, mode, entry.get("previous"), allow_overwrite)
        count += 1
    return count


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("base", type=Path, help="Base PureDarwin/OpenMac GPT boot image (read-only)")
    parser.add_argument("output", type=Path, help="New output image path (or staging dir if --fixtures)")
    parser.add_argument("--overlay", type=Path, action="append", default=[], help="Overlay dir(s) to apply in order")
    parser.add_argument("--fixtures", type=Path, help="Optional fixtures directory to pack into fixtures.ext4")
    parser.add_argument("--probe-script", type=Path, help="Optional guest probe script installed as LaunchDaemon")
    parser.add_argument("--fast-argon", action="store_true", help="Set SWC_WAIT_HW_FB=0 in /etc/neuswc.env")
    parser.add_argument("--allow-overwrite", action="store_true", help="Allow overwriting existing files without previous hash")
    parser.add_argument("--debugfs", default=shutil.which("debugfs") or "/usr/sbin/debugfs")
    parser.add_argument("--mke2fs", default=shutil.which("mke2fs") or "/usr/sbin/mke2fs")
    args = parser.parse_args()

    if not args.base.is_file() or args.output.exists():
        parser.error("base must exist and output must not exist")

    root_start, root_size = find_ext4_partition(args.base)
    boot_size = args.base.stat().st_size

    out_img = args.output
    if args.fixtures:
        args.output.mkdir(parents=True, exist_ok=False)
        out_img = args.output / "boot.img"
        data_img = args.output / "fixtures.ext4"
        total = sum(p.stat().st_size for p in args.fixtures.rglob("*") if not p.is_symlink() and p.is_file())
        with data_img.open("xb") as f:
            f.truncate(((total + 384 * MIB + MIB - 1) // MIB) * MIB)
        subprocess.run(
            [args.mke2fs, "-F", "-q", "-t", "ext4", "-b", "4096", "-m", "0", "-O", "^orphan_file",
             "-L", "OpenMacLab", "-d", str(args.fixtures), str(data_img)],
            check=True,
        )

    with tempfile.TemporaryDirectory(prefix="puredarwin-stage-") as tmp:
        scratch = Path(tmp)
        partition = scratch / "root.ext4"
        with args.base.open("rb") as src, partition.open("wb") as dst:
            src.seek(root_start)
            sparse_transfer(src, dst, root_size)
            dst.truncate(root_size)

        total_installed = 0
        for ov in args.overlay:
            total_installed += install_overlay(args.debugfs, partition, scratch, ov, args.allow_overwrite)

        if args.fast_argon:
            env_tmp = scratch / "neuswc.env"
            cur = run_debugfs(args.debugfs, partition, "cat /etc/neuswc.env")
            patched = cur.replace("SWC_WAIT_HW_FB=30", "SWC_WAIT_HW_FB=0")
            env_tmp.write_text(patched)
            install_file(args.debugfs, partition, scratch, env_tmp, "/etc/neuswc.env", 0o644, allow_overwrite=True)

        if args.probe_script:
            guest_script = "/opt/openmac-compat/guest-probe.sh"
            daemon = scratch / "probe.plist"
            daemon.write_bytes(plistlib.dumps({
                "Label": "org.openmac.compatibility-probe",
                "ProgramArguments": ["/bin/bash", guest_script],
                "RunAtLoad": True,
                "StandardOutPath": "/dev/console",
                "StandardErrorPath": "/dev/console",
            }))
            install_file(args.debugfs, partition, scratch, daemon,
                         "/Library/LaunchDaemons/org.openmac.compatibility-probe.plist", 0o644, allow_overwrite=True)
            install_file(args.debugfs, partition, scratch, args.probe_script, guest_script, 0o755, allow_overwrite=True)

        with args.base.open("rb") as src, partition.open("rb") as root_f, out_img.open("xb") as dst:
            sparse_transfer(src, dst, root_start)
            sparse_transfer(root_f, dst, root_size)
            src.seek(root_start + root_size)
            sparse_transfer(src, dst, boot_size - root_start - root_size)
            dst.truncate(boot_size)

    print(f"Staged {out_img.resolve()} (root@{root_start//MIB}MiB/{root_size//MIB}MiB, installed {total_installed} overlay files)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
