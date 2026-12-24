#!/usr/bin/env python3
"""Link a Darwin dylib, adding $UNIX2003 trampolines for undefined versioned symbols."""
from __future__ import annotations

import argparse
import os
import subprocess
import tempfile


def undefined_unix2003(nm: str, obj: str) -> list[str]:
    out = subprocess.check_output([nm, obj], text=True, stderr=subprocess.DEVNULL)
    names = []
    seen = set()
    for line in out.splitlines():
        parts = line.split()
        if len(parts) >= 2 and parts[0] == "U" and parts[1].endswith("$UNIX2003"):
            if parts[1] not in seen:
                seen.add(parts[1])
                names.append(parts[1])
    return names


def write_trampolines(path: str, symbols: list[str]) -> None:
    lines = [".text"]
    for sym in symbols:
        base = sym[: -len("$UNIX2003")]
        lines += [f'.globl "{sym}"', f'"{sym}":', f"    jmp {base}"]
    with open(path, "w") as fh:
        fh.write("\n".join(lines) + "\n")


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--sdk", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--install-name", required=True)
    ap.add_argument("--lib", action="append", default=[])
    ap.add_argument("objects", nargs="+")
    args = ap.parse_args()
    clang = "clang-19"
    ld = "ld64.lld-19"
    nm = "llvm-nm-19"
    with tempfile.TemporaryDirectory() as td:
        tramp_s = os.path.join(td, "tramp.s")
        tramp_o = os.path.join(td, "tramp.o")
        undef: list[str] = []
        seen: set[str] = set()
        for obj in args.objects:
            for name in undefined_unix2003(nm, obj):
                if name not in seen:
                    seen.add(name)
                    undef.append(name)
        extra = []
        if undef:
            write_trampolines(tramp_s, undef)
            subprocess.check_call([
                clang, "-target", "x86_64-apple-macos10.13", "-isysroot", args.sdk,
                "-c", tramp_s, "-o", tramp_o,
            ])
            extra = [tramp_o]
        cmd = [
            ld, "-arch", "x86_64", "-platform_version", "macos", "26.5", "26.5",
            "-dylib", "-install_name", args.install_name, "-syslibroot", args.sdk,
            *args.objects, *extra, *args.lib, os.path.join(args.sdk, "usr/lib/libSystem.B.dylib"),
            "-o", args.out,
        ]
        print("+", " ".join(cmd))
        subprocess.check_call(cmd)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
