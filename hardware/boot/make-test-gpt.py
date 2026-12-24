#!/usr/bin/env python3
"""Create a tiny synthetic GPT+ESP+ext4 image for host ISO/inspect tests."""
from __future__ import annotations

import argparse
import struct
import uuid
from pathlib import Path

SECTOR = 512
ESP_TYPE = uuid.UUID("C12A7328-F81F-11D2-BA4B-00A0C93EC93B").bytes_le
LINUX_TYPE = uuid.UUID("0FC63DAF-8483-4772-8E79-3D69D8477DE4").bytes_le


def guid() -> bytes:
    return uuid.uuid4().bytes_le


def make(path: Path) -> None:
    # 4 MiB disk: protective MBR, GPT, 1 MiB ESP, rest ext4-like.
    total_sectors = 8192
    img = bytearray(total_sectors * SECTOR)
    # Protective MBR
    img[510:512] = b"\x55\xaa"
    img[450] = 0xEE
    img[454:458] = struct.pack("<I", 1)
    img[458:462] = struct.pack("<I", total_sectors - 1)

    part_lba = 2
    first_usable = 34
    esp_first, esp_last = 2048, 2048 + 2047  # 1 MiB
    ext_first, ext_last = 4096, total_sectors - 34

    def part_entry(ptype: bytes, first: int, last: int, name: str) -> bytes:
        ent = bytearray(128)
        ent[0:16] = ptype
        ent[16:32] = guid()
        struct.pack_into("<QQ", ent, 32, first, last)
        name_utf = name.encode("utf-16le")
        ent[56:56 + len(name_utf)] = name_utf
        return bytes(ent)

    entries = part_entry(ESP_TYPE, esp_first, esp_last, "EFI")
    entries += part_entry(LINUX_TYPE, ext_first, ext_last, "Root")
    entries += bytes(128 * 126)
    img[part_lba * SECTOR: part_lba * SECTOR + len(entries)] = entries

    hdr = bytearray(92)
    hdr[0:8] = b"EFI PART"
    struct.pack_into("<I", hdr, 8, 0x00010000)
    struct.pack_into("<I", hdr, 12, 92)
    struct.pack_into("<Q", hdr, 24, 1)
    struct.pack_into("<Q", hdr, 32, total_sectors - 1)
    struct.pack_into("<Q", hdr, 40, first_usable)
    struct.pack_into("<Q", hdr, 48, total_sectors - 34)
    hdr[56:72] = guid()
    struct.pack_into("<Q", hdr, 72, part_lba)
    struct.pack_into("<I", hdr, 80, 128)
    struct.pack_into("<I", hdr, 84, 128)
    img[SECTOR:SECTOR + 92] = hdr

    # Minimal FAT boot signature on ESP and ext4 magic on root.
    img[esp_first * SECTOR + 510: esp_first * SECTOR + 512] = b"\x55\xaa"
    img[ext_first * SECTOR + 1080: ext_first * SECTOR + 1082] = b"\x53\xef"
    path.write_bytes(img)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("output", type=Path)
    args = ap.parse_args()
    make(args.output)
    print(f"wrote {args.output} ({args.output.stat().st_size} bytes)")


if __name__ == "__main__":
    main()
