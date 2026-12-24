#!/usr/bin/env python3
"""Generate a Darwin Swift ABI export dylib for imported Swift symbols.

Metadata-like symbols (Mn, Ma, Mp, Mc, ...) become data descriptors.
Other symbols become x86_64 trampolines that return zero. This unblocks dyld
binding. It is not a full SwiftUI runtime.
"""
from __future__ import annotations

import argparse
import json
import os
import subprocess
import sys

META_SUFFIXES = (
    "Mn", "Ma", "Mp", "Mc", "Mf", "MZ", "MF", "Ml", "MJ", "Mu", "HN",
)


def is_metadata(sym: str) -> bool:
    body = sym[1:] if sym.startswith("_") else sym
    return any(body.endswith(suf) for suf in META_SUFFIXES) or body.endswith("Hr") or body.endswith("HC")


def collect_symbols(summary_path: str) -> list[str]:
    data = json.load(open(summary_path))
    out = []
    for mod, syms in (data.get("swift_modules_of_interest") or {}).items():
        out.extend(syms)
    # also keep uniqueness, preserve order
    seen = set()
    uniq = []
    for s in out:
        if s not in seen:
            seen.add(s)
            uniq.append(s)
    return uniq


def write_asm(symbols: list[str], path: str) -> tuple[int, int]:
    meta = funcs = 0
    with open(path, "w") as fh:
        fh.write("/* Generated Swift ABI exports. Clean-room; not Apple SwiftUI. */\n")
        fh.write(".section __TEXT,__text,regular,pure_instructions\n")
        for i, sym in enumerate(symbols):
            name = sym if sym.startswith("_") else "_" + sym
            if is_metadata(sym):
                continue
            fh.write(f".globl {name}\n.p2align 4, 0x90\n{name}:\n")
            fh.write("    xorl %eax, %eax\n    xorl %edx, %edx\n    retq\n")
            funcs += 1
        fh.write(".section __DATA,__data\n")
        for i, sym in enumerate(symbols):
            name = sym if sym.startswith("_") else "_" + sym
            if not is_metadata(sym):
                continue
            fh.write(f".globl {name}\n.p2align 3\n{name}:\n")
            # Non-zero descriptor so a null check does not immediately fail.
            fh.write("    .quad 0x0000000000000001\n")
            fh.write("    .quad 0x0000000000000000\n")
            fh.write("    .quad 0x0000000000000000\n")
            fh.write("    .quad 0x0000000000000000\n")
            meta += 1
    return meta, funcs


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--summary", required=True)
    ap.add_argument("--out-dir", required=True)
    ap.add_argument("--sdk", default=os.environ.get("OPENMAC_SDK", "/workspace/openmacos-work/sdk"))
    args = ap.parse_args()
    os.makedirs(args.out_dir, exist_ok=True)
    symbols = collect_symbols(args.summary)
    asm = os.path.join(args.out_dir, "SwiftABI.s")
    meta, funcs = write_asm(symbols, asm)
    obj = os.path.join(args.out_dir, "SwiftABI.o")
    dylib = os.path.join(args.out_dir, "SwiftUI")
    sdk = args.sdk
    subprocess.check_call([
        "clang-19", "-target", "x86_64-apple-macos26.5", "-c", asm, "-o", obj
    ])
    subprocess.check_call([
        "ld64.lld-19", "-arch", "x86_64", "-platform_version", "macos", "26.5", "26.5",
        "-no_fixup_chains", "-syslibroot", sdk, "-dylib",
        "-install_name", "/System/Library/Frameworks/SwiftUI.framework/Versions/A/SwiftUI",
        obj, f"{sdk}/usr/lib/libSystem.B.dylib", "-o", dylib
    ])
    report = {
        "symbols": len(symbols),
        "metadata_exports": meta,
        "function_exports": funcs,
        "dylib": dylib,
    }
    json.dump(report, open(os.path.join(args.out_dir, "swift_abi_report.json"), "w"), indent=2)
    print(json.dumps(report))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
