#!/usr/bin/env python3
"""Scan Mach-O binaries, update the compatibility database, and rank missing symbols."""
from __future__ import annotations

import argparse
import json
import os
import sys
from collections import Counter, defaultdict

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from macho_inspect import inspect_path  # noqa: E402
import compat_db  # noqa: E402


def iter_macho(root: str):
    for dirpath, _, files in os.walk(root):
        for fn in files:
            path = os.path.join(dirpath, fn)
            try:
                with open(path, "rb") as fh:
                    magic = fh.read(4)
                if magic in (b"\xcf\xfa\xed\xfe", b"\xfe\xed\xfa\xcf", b"\xca\xfe\xba\xbe", b"\xbe\xba\xfe\xca"):
                    yield path
            except OSError:
                continue


def framework_from_dylib(name: str) -> str:
    base = os.path.basename(name)
    if ".framework" in name:
        parts = name.split("/")
        for p in parts:
            if p.endswith(".framework"):
                return p[: -len(".framework")]
    return base


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("roots", nargs="+")
    ap.add_argument("--app", default="unknown")
    ap.add_argument("-o", "--output")
    args = ap.parse_args()

    db = compat_db.load()
    if not db.get("frameworks"):
        compat_db.seed_from_audit(db)

    undef_count: Counter[str] = Counter()
    dylib_count: Counter[str] = Counter()
    swift_count: Counter[str] = Counter()
    binaries = []

    for root in args.roots:
        paths = [root] if os.path.isfile(root) else list(iter_macho(root))
        for path in paths:
            try:
                info = inspect_path(path)
            except Exception as exc:
                print(f"skip {path}: {exc}", file=sys.stderr)
                continue
            binaries.append(path)
            for d in info["dylibs"]:
                dylib_count[d["name"]] += 1
                fw = framework_from_dylib(d["name"])
                rec = db["frameworks"].setdefault(fw, {"name": fw, "status": "missing", "affected_apps": []})
                if args.app not in rec.setdefault("affected_apps", []):
                    rec["affected_apps"].append(args.app)
            for sym in info["undefined"]:
                undef_count[sym] += 1
                db["symbols"].setdefault(sym, {"name": sym, "kind": "import", "status": "missing", "affected_apps": []})
                apps = db["symbols"][sym].setdefault("affected_apps", [])
                if args.app not in apps:
                    apps.append(args.app)
            for mod, n in info["swift_modules"].items():
                swift_count[mod] += n
            for sel in info["objc_methnames"]:
                db["objc"]["selectors"].setdefault(sel, {"name": sel, "status": "unknown", "affected_apps": []})
                apps = db["objc"]["selectors"][sel].setdefault("affected_apps", [])
                if args.app not in apps:
                    apps.append(args.app)

    db["apps"][args.app] = {"binaries": len(binaries), "roots": args.roots}
    compat_db.save(db)

    ranked = [{"symbol": s, "count": n} for s, n in undef_count.most_common(200)]
    report = {
        "app": args.app,
        "binaries": len(binaries),
        "top_undefined": ranked,
        "dylibs": dylib_count.most_common(),
        "swift_modules": swift_count.most_common(),
    }
    out = args.output or os.path.join(os.path.dirname(HERE), "db", f"scan_{args.app}.json")
    with open(out, "w") as fh:
        json.dump(report, fh, indent=2)
        fh.write("\n")
    print(json.dumps({"binaries": len(binaries), "unique_undefined": len(undef_count), "report": out}, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
