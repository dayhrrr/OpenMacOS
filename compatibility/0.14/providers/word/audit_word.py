#!/usr/bin/env python3
"""Comprehensive Mach-O auditor for Microsoft Word 16.115.3 against OpenMac SDK + overlays."""
import concurrent.futures
import json
import os
import re
import struct
import subprocess
import sys
from collections import defaultdict
from pathlib import Path

MAGICS = {0xfeedface, 0xcefaedfe, 0xfeedfacf, 0xcffaedfe, 0xcafebabe, 0xbebafeca, 0xcafebabf, 0xbfbafeca}

def run(cmd):
    return subprocess.run(cmd, text=True, capture_output=True)

def find_all_machos(root: Path):
    machos = []
    for dirpath, _, filenames in os.walk(root):
        for fn in filenames:
            p = Path(dirpath) / fn
            if p.is_symlink():
                continue
            try:
                with open(p, "rb") as f:
                    data = f.read(4)
                if len(data) == 4 and struct.unpack(">I", data)[0] in MAGICS:
                    machos.append(p)
            except Exception:
                pass
    return sorted(machos)

_HEADERS_CACHE = {}
def parse_headers(binary: Path):
    k = str(binary)
    if k in _HEADERS_CACHE: return _HEADERS_CACHE[k]
    """Return (deps, rpaths, has_x86_64) where deps is list of (path, cmd)."""
    r = run(["llvm-objdump-19", "--macho", "--private-headers", "--arch=x86_64", str(binary)])
    has_x86_64 = (r.returncode == 0 and "Mach header" in r.stdout)
    if not has_x86_64:
        r = run(["llvm-objdump-19", "--macho", "--private-headers", str(binary)])
    deps = []
    rpaths = []
    cur_cmd = None
    for line in r.stdout.splitlines():
        s = line.strip()
        if s.startswith("cmd "):
            cur_cmd = s.split()[1]
        elif s.startswith("name ") and cur_cmd in ("LC_LOAD_DYLIB", "LC_LOAD_WEAK_DYLIB", "LC_REEXPORT_DYLIB", "LC_LOAD_UPWARD_DYLIB"):
            path = s.split("name ", 1)[1].split(" (offset")[0].strip()
            deps.append((path, cur_cmd))
        elif s.startswith("path ") and cur_cmd == "LC_RPATH":
            rpaths.append(s.split("path ", 1)[1].split(" (offset")[0].strip())
    res = (deps, rpaths, has_x86_64)
    _HEADERS_CACHE[k] = res
    return res

def parse_undefined_nm(binary: Path, has_x86_64: bool):
    """Return list of (symbol, from_lib, is_weak_sym)."""
    cmd = ["llvm-nm-19", "-m", "-u"]
    if has_x86_64:
        cmd.append("--arch=x86_64")
    cmd.append(str(binary))
    r = run(cmd)
    out = []
    # Example lines:
    #                  (undefined) external _OBJC_CLASS_$_MXMetricManager (from MetricKit)
    #                  (undefined) weak external _$s10AppIntents... (from AppIntents)
    #                  (undefined) external _foo (dynamically looked up)
    pat = re.compile(r"^\s*(?:[0-9a-fA-F]+\s+)?\(undefined\)\s+(weak\s+)?(?:external|private external)\s+(\S+)(?:\s+\((?:from\s+([^)]+)|([^)]+))\))?")
    for line in r.stdout.splitlines():
        m = pat.match(line)
        if m:
            is_weak = bool(m.group(1))
            sym = m.group(2)
            from_lib = m.group(3) or m.group(4) or ""
            out.append((sym, from_lib.strip(), is_weak))
    return out

def get_direct_exports(binary: Path):
    syms = set()
    # 1) exports-trie (catches re-exported symbols and modern Mach-O exports)
    r = run(["llvm-objdump-19", "--macho", "--exports-trie", "--arch=x86_64", str(binary)])
    if r.returncode != 0:
        r = run(["llvm-objdump-19", "--macho", "--exports-trie", str(binary)])
    for line in r.stdout.splitlines():
        s = line.strip()
        if not s or s.startswith("/") or s.startswith("Exports trie"):
            continue
        # Format: "0x00001234  _sym" or "[re-export] _sym (from ...)" or "0x00001234  _sym [weak_def]"
        parts = s.split()
        for p in parts:
            if p.startswith("_") or p.startswith("$"):
                syms.add(p)
                break
    # 2) llvm-nm -gU --defined-only
    r2 = run(["llvm-nm-19", "-gU", "--defined-only", "--arch=x86_64", str(binary)])
    if r2.returncode != 0:
        r2 = run(["llvm-nm-19", "-gU", "--defined-only", str(binary)])
    for line in r2.stdout.splitlines():
        parts = line.split()
        if parts:
            syms.add(parts[-1])
    return syms

def lib_short_name(dep_path: str):
    base = os.path.basename(dep_path)
    if base.endswith(".dylib"):
        base = base[:-6]
    # libSystem.B -> libSystem
    if "." in base and base.startswith("lib"):
        base_no_ver = base.split(".")[0]
        return {base, base_no_ver, os.path.basename(dep_path)}
    return {base, os.path.basename(dep_path)}

def classify_symbol(sym: str):
    if sym.startswith("_OBJC_"):
        return "objc"
    if sym.startswith("_$s") or sym.startswith("_$S") or sym.startswith("_swift_") or sym.startswith("__swift_") or sym.startswith("_$ss"):
        return "swift"
    return "c_cpp"

def main():
    app_root = Path("/workspace/openmacos-work/word-app/Microsoft Word.app")
    sdk_root = Path("/workspace/openmacos-work/sdk")
    overlay_manifests = [Path("/workspace/openmacos-work/overlays/0.13/OpenMac-0.13-Test-Overlay/overlay/manifest.json")]
    out_dir = Path("/workspace/openmacos-work/parallel-word")
    extra_manifest = None
    if len(sys.argv) > 1:
        extra_manifest = Path(sys.argv[1])
        overlay_manifests.append(extra_manifest)
    out_prefix = sys.argv[2] if len(sys.argv) > 2 else "word-audit-report"

    # Build overlay map: target_path -> local_file
    overlay_map = {}
    for mf in overlay_manifests:
        if mf.is_file():
            data = json.loads(mf.read_text())
            base_dir = mf.parent
            for entry in data.get("files", []):
                # Support both overlay/payload/<file> and direct relative path
                cand = base_dir / "payload" / entry["file"]
                if not cand.is_file():
                    cand = base_dir / "out" / entry["file"]
                if not cand.is_file():
                    cand = base_dir / entry["file"]
                if cand.is_file():
                    overlay_map[entry["target"]] = cand
                    # Also alias /System/Library/Frameworks/X.framework/X -> .../Versions/A/X
                    m = re.match(r"^(/System/Library/Frameworks/([^/]+)\.framework)/Versions/A/\2$", entry["target"])
                    if m:
                        overlay_map[f"{m.group(1)}/{m.group(2)}"] = cand

    exec_dir = app_root / "Contents" / "MacOS"

    def resolve_lib(dep_path: str, loader: Path, loader_rpaths: list):
        if dep_path.startswith("@executable_path/"):
            cand = (exec_dir / dep_path[len("@executable_path/"):]).resolve()
            if cand.is_file():
                return cand
        if dep_path.startswith("@loader_path/"):
            cand = (loader.parent / dep_path[len("@loader_path/"):]).resolve()
            if cand.is_file():
                return cand
        if dep_path.startswith("@rpath/"):
            rel = dep_path[len("@rpath/"):]
            search_rpaths = list(loader_rpaths) + ["@executable_path/../Frameworks", "@loader_path/../Frameworks"]
            for rp in search_rpaths:
                if rp.startswith("@executable_path"):
                    base = exec_dir / rp[len("@executable_path"):].lstrip("/")
                elif rp.startswith("@loader_path"):
                    base = loader.parent / rp[len("@loader_path"):].lstrip("/")
                else:
                    base = Path(rp)
                cand = (base / rel).resolve()
                if cand.is_file():
                    return cand
        if dep_path in overlay_map:
            return overlay_map[dep_path]
        if dep_path.startswith("/"):
            cand = sdk_root / dep_path.lstrip("/")
            if cand.exists():
                real = cand.resolve() if cand.is_symlink() else cand
                if real.is_file():
                    return real
        return None

    all_machos = find_all_machos(app_root)
    print(f"Scanning {len(all_machos)} Mach-O files in {app_root}...", flush=True)

    # Parse headers and undefined symbols in parallel
    def inspect_one(p: Path):
        deps, rpaths, has_x86 = parse_headers(p)
        undefs = parse_undefined_nm(p, has_x86)
        return p, deps, rpaths, has_x86, undefs

    inspected = {}
    with concurrent.futures.ThreadPoolExecutor(max_workers=8) as ex:
        for p, deps, rpaths, has_x86, undefs in ex.map(inspect_one, all_machos):
            inspected[p] = (deps, rpaths, has_x86, undefs)

    # Compute transitive closure from Contents/MacOS/Microsoft Word (startup graph)
    main_bin = app_root / "Contents" / "MacOS" / "Microsoft Word"
    startup_set = set()
    queue = [main_bin]
    while queue:
        cur = queue.pop(0)
        if cur in startup_set or cur not in inspected:
            continue
        startup_set.add(cur)
        deps, rpaths, _, _ = inspected[cur]
        for dep_path, cmd in deps:
            target = resolve_lib(dep_path, cur, rpaths)
            if target and target in inspected and target not in startup_set:
                queue.append(target)

    print(f'Phase 1 done (inspected {len(inspected)} Mach-Os, startup={len(startup_set)})', flush=True)
    # Export cache (recursive through LC_REEXPORT_DYLIB)
    direct_export_cache = {}
    rec_export_cache = {}

    def get_exports_recursive(lib_path: Path, visited=None):
        key = str(lib_path)
        if key in rec_export_cache:
            return rec_export_cache[key]
        if visited is None:
            visited = set()
        if key in visited:
            return set()
        visited.add(key)
        if key not in direct_export_cache:
            direct_export_cache[key] = get_direct_exports(lib_path)
        syms = set(direct_export_cache[key])
        deps, rpaths, _ = parse_headers(lib_path)
        for dep_path, cmd in deps:
            if cmd == "LC_REEXPORT_DYLIB":
                t = resolve_lib(dep_path, lib_path, rpaths)
                if t and t.is_file():
                    syms |= get_exports_recursive(t, visited)
        rec_export_cache[key] = syms
        return syms

    # Collect missing libs and missing symbols
    missing_libs = {}  # dep_path -> {strong_referrers: set, weak_referrers: set, in_startup: bool}
    missing_strong_syms = defaultdict(lambda: defaultdict(lambda: {"referrers": set(), "in_startup": False, "kind": ""}))
    missing_weak_syms = defaultdict(lambda: defaultdict(lambda: {"referrers": set(), "in_startup": False, "kind": ""}))
    # Also track ALL symbols requested from missing libraries!
    missing_lib_syms = defaultdict(lambda: {"strong": defaultdict(set), "weak": defaultdict(set)})

    for p in all_machos:
        rel = str(p.relative_to(app_root))
        in_startup = p in startup_set
        deps, rpaths, has_x86, undefs = inspected[p]

        # Build short_name -> list of (dep_path, cmd, resolved_path)
        name_to_dep = {}
        for dep_path, cmd in deps:
            resolved = resolve_lib(dep_path, p, rpaths)
            is_weak_lib = (cmd == "LC_LOAD_WEAK_DYLIB")
            if resolved is None:
                entry = missing_libs.setdefault(dep_path, {"strong_referrers": set(), "weak_referrers": set(), "in_startup": False})
                if is_weak_lib:
                    entry["weak_referrers"].add(rel)
                else:
                    entry["strong_referrers"].add(rel)
                if in_startup:
                    entry["in_startup"] = True
            for sn in lib_short_name(dep_path):
                name_to_dep.setdefault(sn, []).append((dep_path, cmd, resolved))

        for sym, from_lib, is_weak_sym in undefs:
            if not from_lib or from_lib in ("dynamically looked up", "self"):
                continue
            candidates = name_to_dep.get(from_lib, [])
            if not candidates:
                # Try matching basename prefix
                for dep_path, cmd, resolved in deps:
                    if os.path.basename(dep_path).startswith(from_lib):
                        candidates.append((dep_path, cmd, resolved))
            if not candidates:
                continue
            dep_path, cmd, resolved = candidates[0]
            is_weak_lib = (cmd == "LC_LOAD_WEAK_DYLIB")
            effective_weak = is_weak_sym or is_weak_lib
            if resolved is None:
                if effective_weak:
                    missing_lib_syms[dep_path]["weak"][sym].add(rel)
                else:
                    missing_lib_syms[dep_path]["strong"][sym].add(rel)
            else:
                exports = get_exports_recursive(resolved)
                if sym not in exports:
                    kind = classify_symbol(sym)
                    bucket = missing_weak_syms if effective_weak else missing_strong_syms
                    rec = bucket[dep_path][sym]
                    rec["referrers"].add(rel)
                    rec["kind"] = kind
                    if in_startup:
                        rec["in_startup"] = True

    # Scan startup binaries for dlopen / CFBundle / NSClassFromString / .framework hints
    fw_hints = defaultdict(set)
    fw_pat = re.compile(rb"(/System/Library/(?:Private)?Frameworks/[A-Za-z0-9_]+\.framework(?:/[A-Za-z0-9_/]+)?)")
    for p in sorted(startup_set):
        rel = str(p.relative_to(app_root))
        try:
            data = p.read_bytes()
            for m in fw_pat.finditer(data):
                s = m.group(1).decode("ascii", errors="ignore")
                # Normalize to framework name
                m2 = re.match(r"^(/System/Library/(?:Private)?Frameworks/[A-Za-z0-9_]+\.framework)", s)
                if m2:
                    fw = m2.group(1)
                    if not (sdk_root / fw.lstrip("/")).exists():
                        fw_hints[fw].add(rel)
        except Exception:
            pass

    # Serialize JSON report
    def ser_sym_map(m):
        out = {}
        for lib, syms in sorted(m.items()):
            out[lib] = {
                sym: {
                    "kind": info["kind"],
                    "in_startup": info["in_startup"],
                    "referrers": sorted(info["referrers"]),
                }
                for sym, info in sorted(syms.items())
            }
        return out

    report = {
        "total_machos": len(all_machos),
        "startup_machos_count": len(startup_set),
        "startup_machos": sorted(str(p.relative_to(app_root)) for p in startup_set),
        "all_machos": [str(p.relative_to(app_root)) for p in all_machos],
        "missing_libraries": {
            lib: {
                "in_startup": info["in_startup"],
                "strong_referrers": sorted(info["strong_referrers"]),
                "weak_referrers": sorted(info["weak_referrers"]),
                "strong_symbols": {s: sorted(r) for s, r in sorted(missing_lib_syms[lib]["strong"].items())},
                "weak_symbols": {s: sorted(r) for s, r in sorted(missing_lib_syms[lib]["weak"].items())},
            }
            for lib, info in sorted(missing_libs.items())
        },
        "missing_strong_symbols_in_existing_libs": ser_sym_map(missing_strong_syms),
        "missing_weak_symbols_in_existing_libs": ser_sym_map(missing_weak_syms),
        "runtime_framework_string_hints_not_in_sdk": {k: sorted(v) for k, v in sorted(fw_hints.items())},
    }
    json_path = out_dir / f"{out_prefix}.json"
    json_path.write_text(json.dumps(report, indent=2))

    print(f"=== AUDIT SUMMARY ({out_prefix}) ===")
    print(f"Total Mach-Os: {len(all_machos)} | Startup transitive closure: {len(startup_set)}")
    print(f"\n--- Missing Libraries ({len(missing_libs)}) ---")
    for lib, info in sorted(missing_libs.items()):
        s_cnt = len(missing_lib_syms[lib]["strong"])
        w_cnt = len(missing_lib_syms[lib]["weak"])
        st = "STARTUP" if info["in_startup"] else "non-startup"
        print(f"  [{st}] {lib}: strong_refs={len(info['strong_referrers'])}, weak_refs={len(info['weak_referrers'])}, strong_syms={s_cnt}, weak_syms={w_cnt}")

    total_strong_exist = sum(len(v) for v in missing_strong_syms.values())
    total_weak_exist = sum(len(v) for v in missing_weak_syms.values())
    print(f"\n--- Missing STRONG symbols in existing libs: {total_strong_exist} across {len(missing_strong_syms)} libs ---")
    for lib, syms in sorted(missing_strong_syms.items(), key=lambda kv: -len(kv[1])):
        st_syms = sum(1 for v in syms.values() if v["in_startup"])
        kinds = defaultdict(int)
        for v in syms.values():
            kinds[v["kind"]] += 1
        print(f"  {lib}: {len(syms)} total ({st_syms} in startup) {dict(kinds)}")
        for sym in sorted(syms.keys())[:10]:
            print(f"    - {sym}")

    print(f"\n--- Missing WEAK symbols in existing libs: {total_weak_exist} across {len(missing_weak_syms)} libs ---")
    for lib, syms in sorted(missing_weak_syms.items(), key=lambda kv: -len(kv[1]))[:20]:
        st_syms = sum(1 for v in syms.values() if v["in_startup"])
        print(f"  {lib}: {len(syms)} total ({st_syms} in startup)")

if __name__ == "__main__":
    main()
