#!/usr/bin/env python3
"""Universal Mach-O inspector: dylibs, undefined symbols, ObjC names, Swift ABI imports.

Pure-Python, no llvm required. Read-only. Does not copy or disassemble Apple code.
"""
from __future__ import annotations

import argparse
import json
import os
import struct
import sys
from typing import Any

MH_MAGIC_64 = 0xFEEDFACF
MH_CIGAM_64 = 0xCFFAEDFE
FAT_MAGIC = 0xCAFEBABE
FAT_CIGAM = 0xBEBAFECA
LC_SEGMENT_64 = 0x19
LC_SYMTAB = 0x2
LC_LOAD_DYLIB = 0xC
LC_ID_DYLIB = 0xD
LC_LOAD_WEAK_DYLIB = 0x18
LC_REEXPORT_DYLIB = 0x1F | 0x80000000
LC_LOAD_UPWARD_DYLIB = 0x23 | 0x80000000
N_STAB = 0xE0
N_TYPE = 0x0E
N_UNDF = 0x0
N_EXT = 0x01


def _u32(data: bytes, off: int, le: bool) -> int:
    return struct.unpack_from("<I" if le else ">I", data, off)[0]


def _u64(data: bytes, off: int, le: bool) -> int:
    return struct.unpack_from("<Q" if le else ">Q", data, off)[0]


def slice_macho(data: bytes) -> bytes:
    if len(data) < 8:
        raise ValueError("too small")
    magic = struct.unpack_from(">I", data, 0)[0]
    if magic in (FAT_MAGIC, FAT_CIGAM):
        be = magic == FAT_MAGIC
        nfat = struct.unpack_from(">I" if be else "<I", data, 4)[0]
        best = None
        for i in range(nfat):
            off = 8 + i * 20
            cputype, _, offset, size, _ = struct.unpack_from(">IIIII" if be else "<IIIII", data, off)
            # Prefer x86_64 (0x01000007)
            if cputype == 0x01000007:
                return data[offset : offset + size]
            if best is None:
                best = data[offset : offset + size]
        if best is None:
            raise ValueError("empty fat Mach-O")
        return best
    return data


def inspect_bytes(data: bytes, path: str = "") -> dict[str, Any]:
    blob = slice_macho(data)
    magic = struct.unpack_from("<I", blob, 0)[0]
    if magic == MH_MAGIC_64:
        le = True
    elif magic == MH_CIGAM_64:
        le = False
        blob = blob  # header fields swapped below via endian flag
    else:
        # try big-endian magic already handled; otherwise not 64-bit Mach-O
        magic_be = struct.unpack_from(">I", blob, 0)[0]
        if magic_be == MH_MAGIC_64:
            le = False
        else:
            raise ValueError(f"not a 64-bit Mach-O: {path}")

    # Re-read with correct endianness. MH_CIGAM_64 means little-endian file on BE host;
    # on LE hosts Darwin x86_64 images are MH_MAGIC_64.
    if struct.unpack_from("<I", blob, 0)[0] == MH_MAGIC_64:
        le = True
    else:
        le = False

    cputype = _u32(blob, 4, le)
    filetype = _u32(blob, 12, le)
    ncmds = _u32(blob, 16, le)
    sizeofcmds = _u32(blob, 20, le)
    off = 32
    dylibs: list[dict[str, Any]] = []
    install_name = None
    reexports: list[str] = []
    symtab = None
    sections: list[dict[str, Any]] = []

    for _ in range(ncmds):
        cmd = _u32(blob, off, le)
        cmdsize = _u32(blob, off + 4, le)
        if cmdsize < 8:
            break
        if cmd == LC_SEGMENT_64:
            nsects = _u32(blob, off + 64, le)
            sect_off = off + 72
            for s in range(nsects):
                so = sect_off + s * 80
                sectname = blob[so : so + 16].split(b"\x00", 1)[0].decode("ascii", "replace")
                segname = blob[so + 16 : so + 32].split(b"\x00", 1)[0].decode("ascii", "replace")
                size = _u64(blob, so + 40, le)
                offset = _u32(blob, so + 48, le)
                sections.append({"seg": segname, "sect": sectname, "offset": offset, "size": size})
        elif cmd in (LC_LOAD_DYLIB, LC_LOAD_WEAK_DYLIB, LC_ID_DYLIB, LC_REEXPORT_DYLIB, LC_LOAD_UPWARD_DYLIB):
            name_off = _u32(blob, off + 8, le)
            raw = blob[off + name_off : off + cmdsize]
            name = raw.split(b"\x00", 1)[0].decode("utf-8", "replace")
            if cmd == LC_ID_DYLIB:
                install_name = name
            elif cmd == LC_REEXPORT_DYLIB:
                reexports.append(name)
            else:
                dylibs.append({"name": name, "weak": cmd == LC_LOAD_WEAK_DYLIB})
        elif cmd == LC_SYMTAB:
            symtab = {
                "symoff": _u32(blob, off + 8, le),
                "nsyms": _u32(blob, off + 12, le),
                "stroff": _u32(blob, off + 16, le),
                "strsize": _u32(blob, off + 20, le),
            }
        off += cmdsize

    exported: list[str] = []
    undefined: list[str] = []
    if symtab:
        strtab = blob[symtab["stroff"] : symtab["stroff"] + symtab["strsize"]]
        for i in range(symtab["nsyms"]):
            so = symtab["symoff"] + i * 16
            n_strx = _u32(blob, so, le)
            n_type = blob[so + 4]
            if n_type & N_STAB:
                continue
            name = strtab[n_strx:].split(b"\x00", 1)[0].decode("utf-8", "replace")
            if not name:
                continue
            typ = n_type & N_TYPE
            if typ == N_UNDF:
                undefined.append(name)
            elif n_type & N_EXT:
                exported.append(name)

    objc_classes = sorted({s[len("_OBJC_CLASS_$_") :] for s in exported if s.startswith("_OBJC_CLASS_$_")})
    objc_undef_classes = sorted({s[len("_OBJC_CLASS_$_") :] for s in undefined if s.startswith("_OBJC_CLASS_$_")})
    methnames: list[str] = []
    for sec in sections:
        if sec["sect"] in ("__objc_methname", "__objc_classname"):
            raw = blob[sec["offset"] : sec["offset"] + sec["size"]]
            methnames.extend([p.decode("utf-8", "replace") for p in raw.split(b"\x00") if p])

    swift_undef = sorted({s for s in undefined if s.startswith("_$s") or s.startswith("_$S") or s.startswith("$s")})
    swift_modules: dict[str, int] = {}
    for s in swift_undef:
        body = s[1:] if s.startswith("_") else s
        # $s7SwiftUI... or $s10Foundation...
        if body.startswith("$s") or body.startswith("$S"):
            rest = body[2:]
            n = 0
            i = 0
            while i < len(rest) and rest[i].isdigit():
                n = n * 10 + int(rest[i])
                i += 1
            mod = rest[i : i + n] if n else ""
            if mod:
                swift_modules[mod] = swift_modules.get(mod, 0) + 1

    return {
        "path": path,
        "cputype": cputype,
        "filetype": filetype,
        "install_name": install_name,
        "dylibs": dylibs,
        "reexports": reexports,
        "exported": sorted(set(exported)),
        "undefined": sorted(set(undefined)),
        "objc_classes": objc_classes,
        "objc_undef_classes": objc_undef_classes,
        "objc_methnames": sorted(set(methnames)),
        "swift_undefined": swift_undef,
        "swift_modules": swift_modules,
        "n_exported": len(set(exported)),
        "n_undefined": len(set(undefined)),
    }


def inspect_path(path: str) -> dict[str, Any]:
    with open(path, "rb") as fh:
        data = fh.read()
    return inspect_bytes(data, path)


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("paths", nargs="+")
    ap.add_argument("-o", "--output")
    ap.add_argument("--summary", action="store_true")
    args = ap.parse_args()
    results = []
    for p in args.paths:
        if os.path.isdir(p):
            for root, _, files in os.walk(p):
                for fn in files:
                    fp = os.path.join(root, fn)
                    try:
                        results.append(inspect_path(fp))
                    except Exception:
                        continue
        else:
            results.append(inspect_path(p))
    if args.summary:
        for r in results:
            print(f"{r['path']}: undef={r['n_undefined']} export={r['n_exported']} dylibs={len(r['dylibs'])} swift={len(r['swift_undefined'])}")
    text = json.dumps(results if len(results) != 1 else results[0], indent=2)
    if args.output:
        with open(args.output, "w") as fh:
            fh.write(text)
    elif not args.summary:
        print(text)
    return 0


if __name__ == "__main__":
    sys.exit(main())
