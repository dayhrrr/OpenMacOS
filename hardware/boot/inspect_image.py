#!/usr/bin/env python3
"""Inspect a GPT disk image used as OpenMac / PureDarwin boot media."""
from __future__ import annotations

import argparse
import json
import struct
import sys
import uuid
from pathlib import Path

EFI_PART = b"EFI PART"
# EFI System Partition type GUID C12A7328-F81F-11D2-BA4B-00A0C93EC93B (GPT mixed endian)
ESP_TYPE = uuid.UUID("C12A7328-F81F-11D2-BA4B-00A0C93EC93B").bytes_le


def parse_gpt(path: Path) -> dict:
    data = path.read_bytes() if path.stat().st_size < 64 * 1024 * 1024 else None
    with path.open("rb") as f:
        f.seek(512)
        hdr = f.read(92)
        if len(hdr) < 92:
            raise ValueError("truncated image")
        sig = hdr[:8]
        if sig != EFI_PART:
            raise ValueError(f"{path} is not a GPT disk image")
        part_lba = struct.unpack_from("<Q", hdr, 72)[0]
        num_parts = struct.unpack_from("<I", hdr, 80)[0]
        part_sz = struct.unpack_from("<I", hdr, 84)[0]
        parts = []
        f.seek(part_lba * 512)
        for i in range(num_parts):
            ent = f.read(part_sz)
            if len(ent) < 56:
                break
            ptype = ent[:16]
            if ptype == bytes(16):
                continue
            first, last = struct.unpack_from("<QQ", ent, 32)
            name = ent[56:128].decode("utf-16le", "ignore").rstrip("\x00")
            start = first * 512
            size = (last - first + 1) * 512
            kind = "esp" if ptype == ESP_TYPE else "data"
            # Detect ext4 magic at superblock offset 1080.
            pos = f.tell()
            f.seek(start + 1080)
            magic = f.read(2)
            f.seek(pos)
            if magic == b"\x53\xef":
                kind = "ext4"
            parts.append({
                "index": i,
                "name": name,
                "kind": kind,
                "first_lba": first,
                "last_lba": last,
                "start_bytes": start,
                "size_bytes": size,
            })
    return {
        "path": str(path),
        "bytes": path.stat().st_size,
        "partitions": parts,
        "has_esp": any(p["kind"] == "esp" for p in parts),
        "has_ext4": any(p["kind"] == "ext4" for p in parts),
    }


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("image", type=Path)
    ap.add_argument("--json", action="store_true")
    args = ap.parse_args()
    info = parse_gpt(args.image)
    if args.json:
        json.dump(info, sys.stdout, indent=2)
        sys.stdout.write("\n")
    else:
        print(f"{info['path']}: {info['bytes']} bytes, {len(info['partitions'])} partitions")
        for p in info["partitions"]:
            print(f"  [{p['index']}] {p['kind']:5} {p['size_bytes']:12}  {p['name']}")
        if not info["has_esp"]:
            print("WARNING: no EFI System Partition found", file=sys.stderr)
            return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
