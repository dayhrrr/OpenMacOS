#!/usr/bin/env python3
"""Generate implementation scaffolding from unresolved symbols. Does not mark stubs complete."""
from __future__ import annotations

import argparse
import json
import os
import re

IDENT = re.compile(r"^_?[A-Za-z][A-Za-z0-9_]*$")


def c_name(sym: str) -> str | None:
    s = sym[1:] if sym.startswith("_") else sym
    if s.startswith("OBJC_") or s.startswith("$"):
        return None
    if IDENT.match(s):
        return s
    return None


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("symbols_json", help="scan report or list of symbol names")
    ap.add_argument("-o", "--outdir", required=True)
    ap.add_argument("--framework", default="Scaffold")
    args = ap.parse_args()
    data = json.load(open(args.symbols_json))
    names = []
    if isinstance(data, dict) and "top_undefined" in data:
        names = [x["symbol"] for x in data["top_undefined"]]
    elif isinstance(data, list):
        names = data
    os.makedirs(args.outdir, exist_ok=True)
    lines = [
        f"/* Scaffold for {args.framework}. Status: placeholder until real behaviour is written. */",
        "#include <stddef.h>",
        "",
    ]
    exported = []
    for sym in names:
        n = c_name(sym)
        if not n:
            continue
        lines.append(f"void {n}(void) {{ /* TODO: implement {n} */ }}")
        exported.append(n)
    src = os.path.join(args.outdir, args.framework + "_scaffold.c")
    with open(src, "w") as fh:
        fh.write("\n".join(lines) + "\n")
    with open(os.path.join(args.outdir, "expected_exports.txt"), "w") as fh:
        fh.write("\n".join("_" + e for e in exported) + "\n")
    print(src)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
