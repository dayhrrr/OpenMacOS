#!/usr/bin/env python3
"""Full transitive closure Mach-O audit for Chrome 158 against PureDarwin 2026.12 SDK (root.ext4)."""
import json
import os
import re
import struct
import subprocess
import sys
from collections import defaultdict, deque
from pathlib import Path

sys.path.insert(0, "/workspace/openmacos-work/parallel-chrome/scripts")
import chrome_audit as ca

SDK_ROOT = ca.SDK_ROOT
CHROME_APP = ca.CHROME_APP

def resolve_sdk(dep_path: str, loader: Path, exec_dir: Path):
    if dep_path.startswith("@executable_path/"):
        cand = (exec_dir / dep_path[len("@executable_path/"):]).resolve()
        return cand if cand.is_file() else None
    if dep_path.startswith("@loader_path/"):
        cand = (loader.parent / dep_path[len("@loader_path/"):]).resolve()
        return cand if cand.is_file() else None
    if dep_path.startswith("@rpath/"):
        rel = dep_path[len("@rpath/"):]
        hdr = ca.parse_macho_headers(loader)
        for rp in hdr["rpaths"]:
            if rp.startswith("@executable_path"):
                base = exec_dir / rp[len("@executable_path"):].lstrip("/")
            elif rp.startswith("@loader_path"):
                base = loader.parent / rp[len("@loader_path"):].lstrip("/")
            else:
                base = Path(rp)
            cand = (base / rel).resolve()
            if cand.is_file():
                return cand
        return None
    if dep_path.startswith("/"):
        return ca.safe_resolve_in_root(dep_path, SDK_ROOT)
    return None

rec_cache = {}
def get_exports_rec(binary: Path, visited=None):
    key = str(binary)
    if visited is None and key in rec_cache:
        return rec_cache[key]
    is_top = visited is None
    if is_top:
        visited = set()
    if key in visited:
        return set()
    visited.add(key)
    syms = set(ca.get_direct_exports(binary))
    hdr = ca.parse_macho_headers(binary)
    for d in hdr["deps"]:
        if d["reexport"]:
            t = resolve_sdk(d["path"], binary, binary.parent)
            if t and t.is_file():
                syms |= get_exports_rec(t, visited)
    if is_top:
        rec_cache[key] = syms
    return syms

def main():
    # Start BFS from all 17 Chrome Mach-O binaries
    machos = []
    for root, dirs, files in os.walk(CHROME_APP):
        for fn in files:
            p = Path(root) / fn
            if p.is_symlink():
                continue
            try:
                with open(p, "rb") as f:
                    hdr = f.read(4)
                if hdr in (b"\xcf\xfa\xed\xfe", b"\xfe\xed\xfa\xcf", b"\xca\xfe\xba\xbe", b"\xbe\xba\xfe\xca"):
                    machos.append(p)
            except OSError:
                pass
    machos.sort()

    main_exec_dir = CHROME_APP / "Contents" / "MacOS"
    q = deque()
    seen = set()
    for m in machos:
        rel = str(m.relative_to(CHROME_APP))
        ed = m.parent if ("/MacOS/" in rel or "/Helpers/" in rel) else main_exec_dir
        q.append((m, rel, ed, True))
        seen.add(str(m.resolve()))

    missing_libs = {}
    missing_strong = defaultdict(lambda: defaultdict(set))
    missing_weak = defaultdict(lambda: defaultdict(set))
    scanned_sys = 0

    while q:
        b, label, exec_dir, is_chrome = q.popleft()
        if not is_chrome:
            scanned_sys += 1
        hdr = ca.parse_macho_headers(b)
        short_to_dep = {}
        dep_resolved = {}
        for d in hdr["deps"]:
            dp = d["path"]
            resolved = resolve_sdk(dp, b, exec_dir)
            dep_resolved[dp] = (resolved, d["weak"])
            base = Path(dp).name
            short = base.split(".")[0] if base.endswith(".dylib") else base
            short_to_dep[base] = (dp, resolved, d["weak"])
            short_to_dep[short] = (dp, resolved, d["weak"])
            if resolved is None:
                entry = missing_libs.setdefault(dp, {"weak_only": True, "referrers": set()})
                if not d["weak"]:
                    entry["weak_only"] = False
                entry["referrers"].add(label)
            else:
                rk = str(resolved.resolve())
                if rk not in seen:
                    seen.add(rk)
                    q.append((resolved, dp, exec_dir, False))

        # Check imports of this binary
        cf = ca.parse_chained_fixups_imports(b)
        checked = set()
        if cf and "imports" in cf:
            for imp in cf["imports"]:
                dp = imp["lib_path"]
                sym = imp["symbol"]
                is_weak = imp["weak_import"] or imp["lib_weak"]
                if dp in ("self", "main-executable", "flat-namespace", "weak-lookup") or dp.startswith("@"):
                    continue
                checked.add((dp, sym))
                resolved = dep_resolved.get(dp, (resolve_sdk(dp, b, exec_dir), False))[0]
                if resolved is None:
                    (missing_weak if is_weak else missing_strong)[dp][sym].add(label)
                else:
                    ex = get_exports_rec(resolved)
                    if sym not in ex:
                        (missing_weak if is_weak else missing_strong)[dp][sym].add(label)

        for u in ca.parse_undefined_nm(b):
            ls = u["lib_short"]
            sym = u["symbol"]
            if ls in ("self", "main-executable", "flat-namespace"):
                continue
            info = short_to_dep.get(ls)
            if not info:
                for k, v in short_to_dep.items():
                    if k.startswith(ls):
                        info = v
                        break
            if not info:
                continue
            dp, resolved, lib_weak = info
            if dp.startswith("@") or (dp, sym) in checked:
                continue
            is_weak = u["weak"] or lib_weak
            if resolved is None:
                (missing_weak if is_weak else missing_strong)[dp][sym].add(label)
            else:
                ex = get_exports_rec(resolved)
                if sym not in ex:
                    (missing_weak if is_weak else missing_strong)[dp][sym].add(label)

    print(f"Transitive closure scanned: {len(machos)} Chrome binaries + {scanned_sys} system libraries = {len(machos)+scanned_sys} total Mach-O files")
    print(f"Transitive missing libraries: {len(missing_libs)}")
    for k, v in sorted(missing_libs.items()):
        tag = "WEAK" if v["weak_only"] else "REQUIRED"
        print(f"  [{tag}] {k} (from: {', '.join(sorted(v['referrers'])[:5])})")
    tot_s = sum(len(v) for v in missing_strong.values())
    tot_w = sum(len(v) for v in missing_weak.values())
    print(f"Transitive missing STRONG symbols: {tot_s} across {len(missing_strong)} libs")
    for lib, syms in sorted(missing_strong.items()):
        print(f"  {lib}: {len(syms)} strong")
        for s, refs in sorted(syms.items())[:25]:
            print(f"    {s}  <-- {', '.join(sorted(refs)[:3])}")
        if len(syms) > 25:
            print(f"    ... (+{len(syms)-25} more)")
    print(f"Transitive missing WEAK symbols: {tot_w} across {len(missing_weak)} libs")
    for lib, syms in sorted(missing_weak.items()):
        print(f"  {lib}: {len(syms)} weak")
        for s, refs in sorted(syms.items())[:15]:
            print(f"    {s}  <-- {', '.join(sorted(refs)[:3])}")

    out = {
        "chrome_binaries": len(machos),
        "system_libraries_in_closure": scanned_sys,
        "missing_libraries": {k: {"weak_only": v["weak_only"], "referrers": sorted(v["referrers"])} for k, v in sorted(missing_libs.items())},
        "missing_strong_symbols": {lib: {s: sorted(r) for s, r in sorted(syms.items())} for lib, syms in sorted(missing_strong.items())},
        "missing_weak_symbols": {lib: {s: sorted(r) for s, r in sorted(syms.items())} for lib, syms in sorted(missing_weak.items())},
    }
    Path("/workspace/openmacos-work/parallel-chrome/transitive-closure.json").write_text(json.dumps(out, indent=2) + "\n")

if __name__ == "__main__":
    main()
