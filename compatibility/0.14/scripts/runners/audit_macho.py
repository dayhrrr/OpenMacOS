#!/usr/bin/env python3
"""Transitive Mach-O dylib & symbol auditor against a PureDarwin/OpenMac rootfs + overlays."""
import json
import os
import subprocess
import sys
from pathlib import Path

def run(cmd):
    return subprocess.run(cmd, text=True, capture_output=True)

def parse_macho_deps(binary: Path):
    """Return list of (path, is_weak, is_reexport) for x86_64 slice."""
    r = run(["llvm-objdump-19", "--macho", "--private-headers", "--arch=x86_64", str(binary)])
    if r.returncode != 0:
        r = run(["llvm-objdump-19", "--macho", "--private-headers", str(binary)])
    deps = []
    cur_cmd = None
    for line in r.stdout.splitlines():
        s = line.strip()
        if s.startswith("cmd "):
            cur_cmd = s.split()[1]
        elif s.startswith("name ") and cur_cmd in ("LC_LOAD_DYLIB", "LC_LOAD_WEAK_DYLIB", "LC_REEXPORT_DYLIB", "LC_LOAD_UPWARD_DYLIB"):
            path = s.split("name ", 1)[1].split(" (offset")[0].strip()
            deps.append((path, cur_cmd == "LC_LOAD_WEAK_DYLIB", cur_cmd == "LC_REEXPORT_DYLIB"))
    return deps

def parse_rpaths(binary: Path):
    r = run(["llvm-objdump-19", "--macho", "--private-headers", "--arch=x86_64", str(binary)])
    if r.returncode != 0:
        r = run(["llvm-objdump-19", "--macho", "--private-headers", str(binary)])
    rpaths = []
    cur_cmd = None
    for line in r.stdout.splitlines():
        s = line.strip()
        if s.startswith("cmd "):
            cur_cmd = s.split()[1]
        elif s.startswith("path ") and cur_cmd == "LC_RPATH":
            rpaths.append(s.split("path ", 1)[1].split(" (offset")[0].strip())
    return rpaths

def get_exports(binary: Path, cache: dict):
    key = str(binary)
    if key in cache:
        return cache[key]
    r = run(["llvm-nm-19", "-gU", "--defined-only", "--arch=x86_64", str(binary)])
    if r.returncode != 0:
        r = run(["llvm-nm-19", "-gU", "--defined-only", str(binary)])
    syms = set()
    for line in r.stdout.splitlines():
        parts = line.split()
        if parts:
            syms.add(parts[-1])
    # Also follow LC_REEXPORT_DYLIB recursively!
    cache[key] = syms
    return syms

def get_exports_recursive(binary: Path, resolve_fn, cache: dict, visited=None):
    if visited is None:
        visited = set()
    key = str(binary)
    if key in visited:
        return set()
    visited.add(key)
    syms = set(get_exports(binary, cache))
    for dep_path, is_weak, is_reexport in parse_macho_deps(binary):
        if is_reexport:
            target = resolve_fn(dep_path, binary)
            if target and target.is_file():
                syms |= get_exports_recursive(target, resolve_fn, cache, visited)
    return syms

def get_undefined_by_dylib(binary: Path):
    """Parse llvm-objdump --macho --bind / --lazy-bind / --weak-bind to get exact (dylib_ordinal_or_name, symbol) pairs."""
    r = run(["llvm-objdump-19", "--macho", "--bind", "--lazy-bind", "--arch=x86_64", str(binary)])
    if r.returncode != 0:
        r = run(["llvm-objdump-19", "--macho", "--bind", "--lazy-bind", str(binary)])
    needed = {}  # dylib_name -> set of symbols
    for line in r.stdout.splitlines():
        parts = line.split()
        if len(parts) >= 6 and parts[0].startswith("__"):
            # segment section address type addend dylib symbol [flags]
            # or for lazy-bind: segment section address dylib symbol
            # Let's check format carefully
            if parts[3] in ("pointer", "text_absolute32", "text_pcrel32"):
                dylib = parts[5]
                sym = parts[6] if len(parts) > 6 else ""
            else:
                dylib = parts[3]
                sym = parts[4] if len(parts) > 4 else ""
            if sym and sym != "weak_import":
                needed.setdefault(dylib, set()).add(sym)
    return needed

def main():
    sdk_root = Path(sys.argv[1])
    overlay_roots = [Path(p) for p in sys.argv[2].split(":") if p]
    app_binaries = [Path(p) for p in sys.argv[3:]]

    # Build overlay map: guest_path -> host_path
    overlay_map = {}
    for ov in overlay_roots:
        mf = ov / "manifest.json"
        if mf.is_file():
            data = json.loads(mf.read_text())
            for entry in data.get("files", []):
                overlay_map[entry["target"]] = ov / "payload" / entry["file"]

    def resolve_lib(dep_path: str, loader: Path, exec_dir: Path = None):
        if dep_path.startswith("@executable_path/") and exec_dir:
            cand = (exec_dir / dep_path[len("@executable_path/"):]).resolve()
            if cand.is_file():
                return cand
        if dep_path.startswith("@loader_path/"):
            cand = (loader.parent / dep_path[len("@loader_path/"):]).resolve()
            if cand.is_file():
                return cand
        if dep_path.startswith("@rpath/"):
            rel = dep_path[len("@rpath/"):]
            for rp in parse_rpaths(loader):
                if rp.startswith("@executable_path") and exec_dir:
                    base = exec_dir / rp[len("@executable_path"):].lstrip("/")
                elif rp.startswith("@loader_path"):
                    base = loader.parent / rp[len("@loader_path"):].lstrip("/")
                else:
                    base = Path(rp)
                cand = (base / rel).resolve()
                if cand.is_file():
                    return cand
        if dep_path in overlay_map and overlay_map[dep_path].is_file():
            return overlay_map[dep_path]
        if dep_path.startswith("/"):
            cand = sdk_root / dep_path.lstrip("/")
            if cand.exists():
                return cand.resolve() if cand.is_symlink() else cand
        return None

    # Map basename -> full path in SDK/overlays for bind table lookup
    # Note: llvm-objdump --bind prints short library name (e.g., "CoreMedia", "libSystem", "Foundation")
    # Better: map ordinal from LC_LOAD_DYLIB!
    export_cache = {}
    missing_libs = {}       # dep_path -> {"weak": bool, "referrers": set}
    missing_symbols = {}    # dep_path -> {sym -> set of referrers}
    visited_bins = set()

    def audit_binary(binary: Path, exec_dir: Path, depth=0):
        bkey = str(binary.resolve())
        if bkey in visited_bins or depth > 6:
            return
        visited_bins.add(bkey)

        deps = parse_macho_deps(binary)
        # Build short_name -> (dep_path, resolved_path) map
        short_to_dep = {}
        for dep_path, is_weak, is_reexport in deps:
            resolved = resolve_lib(dep_path, binary, exec_dir)
            base = Path(dep_path).name
            short = base.split(".")[0] if base.endswith(".dylib") else base
            short_to_dep[base] = (dep_path, resolved, is_weak)
            short_to_dep[short] = (dep_path, resolved, is_weak)
            if resolved is None:
                entry = missing_libs.setdefault(dep_path, {"weak": True, "referrers": set()})
                if not is_weak:
                    entry["weak"] = False
                entry["referrers"].add(binary.name)
            elif dep_path.startswith("@"):
                # Recurse into app's own bundled frameworks/dylibs!
                audit_binary(resolved, exec_dir, depth + 1)

        # Check undefined symbols bound to each dylib
        needed = get_undefined_by_dylib(binary)
        for dylib_short, syms in needed.items():
            if dylib_short in ("self", "main-executable", "flat-namespace"):
                continue
            info = short_to_dep.get(dylib_short)
            if not info:
                # Try matching any dep whose basename starts with dylib_short
                for k, v in short_to_dep.items():
                    if k.startswith(dylib_short):
                        info = v
                        break
            if not info:
                continue
            dep_path, resolved, is_weak = info
            if resolved is None:
                # Already reported as missing library; still record symbols needed from it!
                for sym in syms:
                    missing_symbols.setdefault(dep_path, {}).setdefault(sym, set()).add(binary.name)
                continue
            if dep_path.startswith("@"):
                continue
            exported = get_exports_recursive(resolved, lambda p, l: resolve_lib(p, l, exec_dir), export_cache)
            for sym in syms:
                if sym not in exported:
                    missing_symbols.setdefault(dep_path, {}).setdefault(sym, set()).add(binary.name)

    for b in app_binaries:
        audit_binary(b, b.parent)

    print("=== MISSING LIBRARIES (NON-WEAK) ===")
    for lib, info in sorted(missing_libs.items()):
        if not info["weak"]:
            print(f"  [REQUIRED] {lib}  (from: {', '.join(sorted(info['referrers'])[:5])})")
    print("=== MISSING LIBRARIES (WEAK) ===")
    for lib, info in sorted(missing_libs.items()):
        if info["weak"]:
            print(f"  [WEAK]     {lib}  (from: {', '.join(sorted(info['referrers'])[:5])})")
    print("=== MISSING SYMBOLS BY LIBRARY ===")
    total_syms = 0
    for lib, syms in sorted(missing_symbols.items()):
        is_missing_lib = lib in missing_libs
        tag = "MISSING_LIB" if is_missing_lib else "EXISTING_LIB"
        print(f"  [{tag}] {lib}: {len(syms)} missing symbols")
        total_syms += len(syms)
        for sym in sorted(syms)[:30]:
            print(f"    {sym}")
        if len(syms) > 30:
            print(f"    ... (+{len(syms)-30} more)")
    print(f"TOTAL MISSING SYMBOLS: {total_syms}")

if __name__ == "__main__":
    main()
