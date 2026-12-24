#!/usr/bin/env python3
"""Safely prepend or append an LC_REEXPORT_DYLIB load command into an unsigned 64-bit Mach-O dylib."""
import argparse
import hashlib
import struct
from pathlib import Path


def patch_reexport(original: bytes, expected_sha256: str, identifier: str, library: str, prepend: bool) -> bytes:
    actual_sha = hashlib.sha256(original).hexdigest()
    if actual_sha != expected_sha256:
        raise ValueError(f"sha256 mismatch: expected {expected_sha256}, got {actual_sha}")
    magic, _, _, filetype, count, size, flags, _ = struct.unpack_from("<8I", original, 0)
    if magic != 0xFEEDFACF or filetype != 6:
        raise ValueError("expected 64-bit Mach-O dylib")
    end = 32 + size
    cursor = 32
    found_id = None
    first_section = len(original)
    insert_at = end

    for _ in range(count):
        command, length = struct.unpack_from("<2I", original, cursor)
        if length < 8 or cursor + length > end:
            raise ValueError("invalid load command")
        if command == 0x1D:
            raise ValueError("signed input is unsupported")
        if command in (0xD, 0x8000001F):
            text_off = cursor + struct.unpack_from("<I", original, cursor + 8)[0]
            name = original[text_off:cursor + length].split(b"\0", 1)[0].decode()
            if command == 0xD:
                found_id = name
            if command == 0x8000001F:
                if name == library:
                    raise ValueError(f"already reexports {library}")
                if prepend and insert_at == end:
                    insert_at = cursor
        if command == 0x19:
            nsects = struct.unpack_from("<I", original, cursor + 64)[0]
            for s in range(nsects):
                foff = struct.unpack_from("<I", original, cursor + 72 + 80 * s + 48)[0]
                if foff:
                    first_section = min(first_section, foff)
        cursor += length

    if cursor != end or found_id != identifier:
        raise ValueError(f"unexpected layout or id ({found_id} != {identifier})")

    payload = library.encode() + b"\0"
    cmd_len = (24 + len(payload) + 7) & ~7
    if end + cmd_len > first_section or any(original[end:end + cmd_len]):
        raise ValueError(f"insufficient zeroed header space (need {cmd_len}, avail {first_section - end})")

    new_cmd = struct.pack("<6I", 0x8000001F, cmd_len, 24, 0, 0x10000, 0x10000) + payload.ljust(cmd_len - 24, b"\0")
    result = bytearray(original)
    if prepend and insert_at < end:
        tail = bytes(result[insert_at:end])
        result[insert_at:insert_at + cmd_len] = new_cmd
        result[insert_at + cmd_len:end + cmd_len] = tail
    else:
        result[end:end + cmd_len] = new_cmd
    struct.pack_into("<3I", result, 16, count + 1, size + cmd_len, flags & ~0x100000)
    return bytes(result)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("source", type=Path)
    ap.add_argument("output", type=Path)
    ap.add_argument("sha256")
    ap.add_argument("identifier")
    ap.add_argument("library")
    ap.add_argument("--prepend", action="store_true")
    args = ap.parse_args()
    args.output.write_bytes(patch_reexport(args.source.read_bytes(), args.sha256, args.identifier, args.library, args.prepend))


if __name__ == "__main__":
    main()
