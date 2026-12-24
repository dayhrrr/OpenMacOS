#!/usr/bin/env python3
"""GPT-aware OpenMac/PureDarwin VM staging script (supports both 61MiB/1921MiB PureDarwin and 65MiB/6144MiB OpenMac images)."""
import argparse
import hashlib
import json
from pathlib import Path, PurePosixPath
import plistlib
import re
import stat
import struct
import subprocess
import tempfile

MIB = 1024 * 1024
GUEST_DIRECTORY = "/opt/openmac-compat"
DAEMON = "/System/Library/LaunchDaemons/org.openmac.compatibility-probe.plist"
SYSTEM_TOOLS = {"/usr/bin/login", "/usr/bin/ping", "/usr/sbin/arp", "/usr/sbin/ifconfig", "/usr/sbin/netstat", "/usr/sbin/route"}


def find_ext4_root_partition(base: Path):
    size = base.stat().st_size
    with base.open("rb") as f:
        f.seek(512)
        hdr = f.read(92)
        sig, rev, hsize, crc, res, cur_lba, bak_lba, first_lba, last_lba, guid, part_lba, num_parts, part_size = struct.unpack("<8sIIIIQQQQ16sQII", hdr[:88])
        if sig != b"EFI PART":
            raise ValueError("expected GPT disk image")
        for i in range(num_parts):
            f.seek(part_lba * 512 + i * part_size)
            entry = f.read(part_size)
            if entry[:16] == b"\x00" * 16:
                continue
            start_lba, end_lba, _ = struct.unpack_from("<QQQ", entry, 32)
            start_b = start_lba * 512
            len_b = (end_lba - start_lba + 1) * 512
            if start_b + len_b <= size:
                f.seek(start_b + 1080)
                if f.read(2) == b"\x53\xef":
                    return start_b, len_b
    raise ValueError("no ext4 root partition found in GPT")


def sparse_transfer(source, destination, length):
    for remaining in range(length, 0, -MIB):
        count = min(MIB, remaining)
        block = source.read(count)
        if len(block) != count:
            raise EOFError("truncated disk image")
        if block.count(b"\x00") == count:
            destination.seek(count, 1)
        else:
            destination.write(block)


def debugfs(executable, image, command, write=False):
    args = [executable, *(["-w"] if write else []), "-R", command, str(image)]
    return subprocess.run(args, check=True, text=True, capture_output=True).stdout


def quote(path):
    value = str(path)
    if any(character in value for character in ('"', "\\", "\n", "\r")):
        raise ValueError("unsupported temporary pathname")
    return f'"{value}"'


def install_file(executable, partition, scratch, host, guest, mode, previous=None, allow_overwrite=False):
    for parent in reversed(PurePosixPath(guest).parents):
        if str(parent) == "/":
            continue
        state = debugfs(executable, partition, f"stat {parent}")
        if "Inode:" not in state:
            debugfs(executable, partition, f"mkdir {parent}", True)
            state = debugfs(executable, partition, f"stat {parent}")
        if "Type: directory" not in state:
            raise ValueError(f"expected a directory at {parent}")
    state = debugfs(executable, partition, f"stat {guest}")
    check = scratch / "check"
    check.unlink(missing_ok=True)
    if previous is not None:
        if "Type: regular" not in state:
            raise ValueError(f"expected a regular file to replace at {guest}")
        debugfs(executable, partition, f"dump {guest} {quote(check)}")
        if not check.is_file() or hashlib.sha256(check.read_bytes()).hexdigest() != previous:
            raise ValueError(f"unexpected original file at {guest}")
        check.unlink()
        debugfs(executable, partition, f"rm {guest}", True)
    elif "Inode:" in state:
        if allow_overwrite:
            debugfs(executable, partition, f"rm {guest}", True)
        else:
            raise ValueError(f"destination already exists: {guest}")
    debugfs(executable, partition, f"write {quote(host.resolve())} {guest}", True)
    debugfs(executable, partition, f"set_inode_field {guest} mode 0{(stat.S_IFREG | mode):o}", True)
    debugfs(executable, partition, f"dump {guest} {quote(check)}")
    state = debugfs(executable, partition, f"stat {guest}")
    if not check.is_file() or check.read_bytes() != host.read_bytes() or f"Mode:  0{mode:o}" not in state:
        raise ValueError(f"failed to stage {guest}")


def install_runtime(executable, partition, scratch, runtime, allow_overwrite=False):
    manifest = json.loads((runtime / "manifest.json").read_text())
    if manifest.get("format") != 1:
        raise ValueError("unsupported runtime manifest format")
    files = manifest["files"]
    seen = set()
    for entry in files:
        guest, name = entry["target"], entry["file"]
        if (not (guest.startswith(("/usr/lib/", "/System/Library/Frameworks/", "/System/Library/PrivateFrameworks/")) or guest in SYSTEM_TOOLS) or
                not re.fullmatch(r"/[A-Za-z0-9_./-]+", guest) or
                ".." in PurePosixPath(guest).parts or str(PurePosixPath(guest)) != guest or
                guest in seen or not re.fullmatch(r"[A-Za-z0-9_.-]+", name) or name in (".", "..")):
            raise ValueError(f"invalid runtime manifest entry: {guest}")
        seen.add(guest)
        host = runtime / "payload" / name
        if not stat.S_ISREG(host.lstat().st_mode) or hashlib.sha256(host.read_bytes()).hexdigest() != entry["sha256"]:
            raise ValueError(f"runtime payload checksum mismatch: {name}")
        install_file(executable, partition, scratch, host, guest, 0o755, entry.get("previous"), allow_overwrite=allow_overwrite)


def provision(base, output, debugfs_path, runtimes=None, probe_script=None, allow_overwrite=False):
    boot_size = base.stat().st_size
    root_start, root_size = find_ext4_root_partition(base)
    print(f"Detected ext4 root partition: start={root_start // MIB}MiB size={root_size // MIB}MiB")
    with tempfile.TemporaryDirectory(prefix="openmac-stage-") as directory:
        scratch = Path(directory)
        partition = scratch / "root.ext4"
        with base.open("rb") as source, partition.open("wb") as root:
            source.seek(root_start)
            sparse_transfer(source, root, root_size)
            root.truncate(root_size)

        for rt in (runtimes or []):
            install_runtime(debugfs_path, partition, scratch, rt, allow_overwrite=allow_overwrite)
        if probe_script is not None:
            guest_script = GUEST_DIRECTORY + "/guest-probe.sh"
            daemon = scratch / "probe.plist"
            daemon.write_bytes(plistlib.dumps({
                "Label": "org.openmac.compatibility-probe",
                "ProgramArguments": ["/bin/sh", guest_script],
                "RunAtLoad": True,
                "StandardOutPath": "/dev/console",
                "StandardErrorPath": "/dev/console",
            }))
            install_file(debugfs_path, partition, scratch, daemon, DAEMON, 0o644, allow_overwrite=True)
            install_file(debugfs_path, partition, scratch, probe_script, guest_script, 0o644, allow_overwrite=True)

        with base.open("rb") as source, partition.open("rb") as root, output.open("xb") as target:
            sparse_transfer(source, target, root_start)
            sparse_transfer(root, target, root_size)
            source.seek(root_start + root_size)
            sparse_transfer(source, target, boot_size - root_start - root_size)
            target.truncate(boot_size)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("base", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--fixtures", type=Path)
    parser.add_argument("--fixtures-img", type=Path, help="reuse an existing fixtures.ext4 image via symlink")
    parser.add_argument("--debugfs", default="/sbin/debugfs")
    parser.add_argument("--mke2fs", default="/sbin/mke2fs")
    parser.add_argument("--runtime", type=Path, action="append", default=[])
    parser.add_argument("--probe-script", type=Path, default=Path(__file__).resolve().parents[2] / "0.11" / "guest-probe.sh")
    parser.add_argument("--allow-overwrite", action="store_true")
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=False)
    data = args.output / "fixtures.ext4"
    if args.fixtures_img:
        data.symlink_to(args.fixtures_img.resolve())
    elif args.fixtures:
        total = sum(path.stat().st_size for path in args.fixtures.rglob("*")
                    if not path.is_symlink() and path.is_file())
        with data.open("xb") as file:
            file.truncate(((total + 400 * MIB + MIB - 1) // MIB) * MIB)
        subprocess.run([args.mke2fs, "-F", "-q", "-t", "ext4", "-b", "4096", "-m", "0", "-O", "^orphan_file",
                        "-L", "OpenMacLab", "-d", str(args.fixtures), str(data)], check=True)
    provision(args.base, args.output / "boot.img", args.debugfs, args.runtime, args.probe_script, allow_overwrite=args.allow_overwrite)
    print(f"Staged: {args.output.resolve()}")

if __name__ == "__main__":
    main()
