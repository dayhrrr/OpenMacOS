#!/usr/bin/env python3
"""Comprehensive Mach-O audit for Google Chrome for Testing 158 on OpenMac / PureDarwin."""
import json
import os
import re
import struct
import subprocess
import sys
from collections import defaultdict
from pathlib import Path

CHROME_APP = Path("/workspace/openmacos-work/chrome-158/chrome-mac-x64/Google Chrome for Testing.app")
SDK_ROOT = Path("/workspace/openmacos-work/sdk")
OVERLAY_013 = Path("/workspace/openmacos-work/overlays/0.13/OpenMac-0.13-Test-Overlay/overlay")
OUT_JSON = Path("/workspace/openmacos-work/parallel-chrome/chrome-audit-report.json")


def run(cmd):
    return subprocess.run(cmd, text=True, capture_output=True)


_resolve_cache = {}
def safe_resolve_in_root(guest_path: str, root: Path, max_hops: int = 16):
    key = (guest_path, str(root))
    if key in _resolve_cache:
        return _resolve_cache[key]
    if not guest_path.startswith("/"):
        _resolve_cache[key] = None
        return None
    cur = guest_path
    res = None
    for _ in range(max_hops):
        p = root / cur.lstrip("/")
        if os.path.islink(p):
            target = os.readlink(p)
            cur = target if target.startswith("/") else os.path.normpath(os.path.join(os.path.dirname(cur), target))
            continue
        if p.is_file():
            res = p
            break
        parts = cur.lstrip("/").split("/")
        built = ""
        followed = False
        for i, part in enumerate(parts):
            built = f"{built}/{part}"
            cp = root / built.lstrip("/")
            if os.path.islink(cp):
                target = os.readlink(cp)
                rest = "/".join(parts[i + 1:])
                base = target if target.startswith("/") else os.path.normpath(os.path.join(os.path.dirname(built), target))
                cur = os.path.normpath(f"{base}/{rest}") if rest else base
                followed = True
                break
        if not followed:
            res = p if p.is_file() else None
            break
    _resolve_cache[key] = res
    return res


def build_overlay_map(overlay_dirs):
    omap = {}
    for ov in overlay_dirs:
        mf = ov / "manifest.json"
        if mf.is_file():
            data = json.loads(mf.read_text())
            for entry in data.get("files", []):
                p = ov / "payload" / entry["file"]
                if p.is_file():
                    omap[entry["target"]] = p
    return omap


_hdr_cache = {}
def parse_macho_headers(binary: Path):
    key = str(binary)
    if key in _hdr_cache:
        return _hdr_cache[key]
    r = run(["llvm-objdump-19", "--macho", "--private-headers", "--arch=x86_64", str(binary)])
    if r.returncode != 0:
        r = run(["llvm-objdump-19", "--macho", "--private-headers", str(binary)])
    deps = []
    rpaths = []
    id_dylib = None
    has_chained_fixups = False
    cur_cmd = None
    for line in r.stdout.splitlines():
        s = line.strip()
        if s.startswith("cmd "):
            cur_cmd = s.split()[1]
            if cur_cmd == "LC_DYLD_CHAINED_FIXUPS":
                has_chained_fixups = True
        elif s.startswith("name "):
            val = s.split("name ", 1)[1].split(" (offset")[0].strip()
            if cur_cmd in ("LC_LOAD_DYLIB", "LC_LOAD_WEAK_DYLIB", "LC_REEXPORT_DYLIB", "LC_LOAD_UPWARD_DYLIB"):
                deps.append({
                    "path": val,
                    "cmd": cur_cmd,
                    "weak": cur_cmd == "LC_LOAD_WEAK_DYLIB",
                    "reexport": cur_cmd == "LC_REEXPORT_DYLIB",
                    "upward": cur_cmd == "LC_LOAD_UPWARD_DYLIB",
                })
            elif cur_cmd == "LC_ID_DYLIB":
                id_dylib = val
        elif s.startswith("path ") and cur_cmd == "LC_RPATH":
            rpaths.append(s.split("path ", 1)[1].split(" (offset")[0].strip())
    res = {
        "deps": deps,
        "rpaths": rpaths,
        "id_dylib": id_dylib,
        "has_chained_fixups": has_chained_fixups,
    }
    _hdr_cache[key] = res
    return res


_direct_export_cache = {}
def get_direct_exports(binary: Path):
    key = str(binary)
    if key in _direct_export_cache:
        return _direct_export_cache[key]
    syms = set()
    r = run(["llvm-nm-19", "-gU", "--defined-only", "--arch=x86_64", str(binary)])
    if r.returncode != 0:
        r = run(["llvm-nm-19", "-gU", "--defined-only", str(binary)])
    for line in r.stdout.splitlines():
        parts = line.split()
        if parts:
            syms.add(parts[-1])
    r2 = run(["llvm-objdump-19", "--macho", "--exports-trie", "--arch=x86_64", str(binary)])
    if r2.returncode != 0:
        r2 = run(["llvm-objdump-19", "--macho", "--exports-trie", str(binary)])
    for line in r2.stdout.splitlines():
        s = line.strip()
        if not s or s.startswith("Exports trie:") or s.endswith(":"):
            continue
        m = re.search(r"\s(_[^\s\[]+)", " " + s)
        if m:
            syms.add(m.group(1))
    _direct_export_cache[key] = syms
    return syms


def parse_undefined_nm(binary: Path):
    r = run(["llvm-nm-19", "-u", "-m", "--arch=x86_64", str(binary)])
    if r.returncode != 0:
        r = run(["llvm-nm-19", "-u", "-m", str(binary)])
    out = []
    pat = re.compile(r"\(undefined\)\s+(weak\s+)?external\s+(\S+)(?:\s+\(from\s+([^)]+)\))?")
    for line in r.stdout.splitlines():
        m = pat.search(line)
        if not m:
            continue
        out.append({"symbol": m.group(2), "weak": bool(m.group(1)), "lib_short": m.group(3) or "flat-namespace"})
    return out


def parse_chained_fixups_imports(binary: Path):
    data = binary.read_bytes()
    if len(data) < 32:
        return None
    magic = struct.unpack_from("<I", data, 0)[0]
    if magic != 0xFEEDFACF:
        return None
    ncmds = struct.unpack_from("<I", data, 16)[0]
    off = 32
    fixups_off = None
    dylib_ordinals = []
    for _ in range(ncmds):
        cmd, cmdsize = struct.unpack_from("<II", data, off)
        if cmd in (0xC, 0x80000018, 0x8000001F, 0x80000023):
            name_off = struct.unpack_from("<I", data, off + 8)[0]
            raw = data[off + name_off: off + cmdsize].split(b"\0", 1)[0].decode("utf-8", errors="replace")
            dylib_ordinals.append((raw, cmd == 0x80000018))
        elif cmd == 0x80000034:
            fixups_off, fixups_size = struct.unpack_from("<II", data, off + 8)
        off += cmdsize
    if fixups_off is None:
        return None
    (fixups_ver, starts_off, imports_off, symbols_off, imports_count, imports_format, symbols_format) = struct.unpack_from(
        "<7I", data, fixups_off
    )
    if symbols_format != 0:
        return {"imports_count": imports_count, "note": f"compressed symbols_format={symbols_format}"}
    imports = []
    imp_base = fixups_off + imports_off
    sym_base = fixups_off + symbols_off
    for i in range(imports_count):
        if imports_format == 1:
            val = struct.unpack_from("<I", data, imp_base + i * 4)[0]
            lib_ord = val & 0xFF
            if lib_ord >= 0xF0:
                lib_ord -= 0x100
            weak_imp = bool((val >> 8) & 1)
            name_off = (val >> 9) & 0x7FFFFF
        elif imports_format == 2:
            val = struct.unpack_from("<I", data, imp_base + i * 8)[0]
            lib_ord = val & 0xFF
            if lib_ord >= 0xF0:
                lib_ord -= 0x100
            weak_imp = bool((val >> 8) & 1)
            name_off = (val >> 9) & 0x7FFFFF
        elif imports_format == 3:
            val = struct.unpack_from("<Q", data, imp_base + i * 16)[0]
            lib_ord = val & 0xFFFF
            if lib_ord >= 0xFFF0:
                lib_ord -= 0x10000
            weak_imp = bool((val >> 16) & 1)
            name_off = (val >> 17) & 0xFFFFFFFF
        else:
            break
        end = data.find(b"\0", sym_base + name_off)
        sym_name = data[sym_base + name_off:end].decode("utf-8", errors="replace")
        if 1 <= lib_ord <= len(dylib_ordinals):
            lib_path, lib_weak = dylib_ordinals[lib_ord - 1]
        elif lib_ord == 0:
            lib_path, lib_weak = "self", False
        elif lib_ord == -1:
            lib_path, lib_weak = "main-executable", False
        elif lib_ord == -2:
            lib_path, lib_weak = "flat-namespace", False
        elif lib_ord == -3:
            lib_path, lib_weak = "weak-lookup", True
        else:
            lib_path, lib_weak = f"ordinal:{lib_ord}", False
        imports.append({
            "symbol": sym_name,
            "lib_path": lib_path,
            "lib_weak": lib_weak,
            "weak_import": weak_imp,
        })
    return {"imports_count": imports_count, "imports": imports}


def scan_dynamic_clues(binary: Path):
    data = binary.read_bytes()
    fw_paths = sorted(set(
        m.decode("utf-8", errors="ignore")
        for m in re.findall(rb"/System/Library/(?:Private)?Frameworks/[A-Za-z0-9_+.-]+\.framework(?:/[A-Za-z0-9_/.+-]+)?", data)
    ))
    usr_libs = sorted(set(
        m.decode("utf-8", errors="ignore")
        for m in re.findall(rb"/usr/lib/[A-Za-z0-9_/.+-]+\.dylib", data)
    ))
    return {"framework_paths": fw_paths, "usr_lib_paths": usr_libs}


def main():
    extra_overlays = [Path(p) for p in sys.argv[1:]] if len(sys.argv) > 1 else []
    overlays = [OVERLAY_013] + extra_overlays
    overlay_map = build_overlay_map(overlays)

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

    def resolve_lib(dep_path: str, loader: Path, exec_dir: Path):
        if dep_path.startswith("@executable_path/"):
            cand = (exec_dir / dep_path[len("@executable_path/"):]).resolve()
            return cand if cand.is_file() else None
        if dep_path.startswith("@loader_path/"):
            cand = (loader.parent / dep_path[len("@loader_path/"):]).resolve()
            return cand if cand.is_file() else None
        if dep_path.startswith("@rpath/"):
            rel = dep_path[len("@rpath/"):]
            hdr = parse_macho_headers(loader)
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
        if dep_path in overlay_map:
            return overlay_map[dep_path]
        if dep_path.startswith("/"):
            return safe_resolve_in_root(dep_path, SDK_ROOT)
        return None

    recursive_export_cache = {}
    def get_exports_recursive(binary: Path, visited=None):
        key = str(binary)
        if visited is None and key in recursive_export_cache:
            return recursive_export_cache[key]
        is_top = visited is None
        if is_top:
            visited = set()
        if key in visited:
            return set()
        visited.add(key)
        syms = set(get_direct_exports(binary))
        hdr = parse_macho_headers(binary)
        for d in hdr["deps"]:
            if d["reexport"]:
                target = resolve_lib(d["path"], binary, binary.parent)
                if target and target.is_file():
                    syms |= get_exports_recursive(target, visited)
        if is_top:
            recursive_export_cache[key] = syms
        return syms

    missing_libs = {}
    missing_strong = defaultdict(lambda: defaultdict(set))
    missing_weak = defaultdict(lambda: defaultdict(set))
    objc_missing_classes = defaultdict(set)
    binary_reports = []
    all_dynamic_fw = set()
    all_dynamic_usrlib = set()

    main_exec_dir = CHROME_APP / "Contents" / "MacOS"

    for b in machos:
        rel = str(b.relative_to(CHROME_APP))
        exec_dir = b.parent if ("/MacOS/" in rel or "/Helpers/" in rel) else main_exec_dir
        hdr = parse_macho_headers(b)

        short_to_dep = {}
        dep_resolved = {}
        for d in hdr["deps"]:
            dp = d["path"]
            resolved = resolve_lib(dp, b, exec_dir)
            dep_resolved[dp] = (resolved, d["weak"])
            base = Path(dp).name
            short = base.split(".")[0] if base.endswith(".dylib") else base
            short_to_dep[base] = (dp, resolved, d["weak"])
            short_to_dep[short] = (dp, resolved, d["weak"])
            if resolved is None:
                entry = missing_libs.setdefault(dp, {"weak_only": True, "referrers": set()})
                if not d["weak"]:
                    entry["weak_only"] = False
                entry["referrers"].add(rel)

        cf = parse_chained_fixups_imports(b)
        nm_undefs = parse_undefined_nm(b)

        checked_pairs = set()
        if cf and "imports" in cf:
            for imp in cf["imports"]:
                dp = imp["lib_path"]
                sym = imp["symbol"]
                is_weak = imp["weak_import"] or imp["lib_weak"]
                if dp in ("self", "main-executable", "flat-namespace", "weak-lookup") or dp.startswith("@"):
                    continue
                checked_pairs.add((dp, sym))
                resolved = dep_resolved.get(dp, (resolve_lib(dp, b, exec_dir), False))[0]
                if resolved is None:
                    (missing_weak if is_weak else missing_strong)[dp][sym].add(rel)
                    if not is_weak and sym.startswith("_OBJC_CLASS_$_"):
                        objc_missing_classes[dp].add(sym)
                else:
                    ex = get_exports_recursive(resolved)
                    if sym not in ex:
                        (missing_weak if is_weak else missing_strong)[dp][sym].add(rel)
                        if not is_weak and sym.startswith("_OBJC_CLASS_$_"):
                            objc_missing_classes[dp].add(sym)

        for u in nm_undefs:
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
            if dp.startswith("@") or (dp, sym) in checked_pairs:
                continue
            is_weak = u["weak"] or lib_weak
            if resolved is None:
                (missing_weak if is_weak else missing_strong)[dp][sym].add(rel)
                if not is_weak and sym.startswith("_OBJC_CLASS_$_"):
                    objc_missing_classes[dp].add(sym)
            else:
                ex = get_exports_recursive(resolved)
                if sym not in ex:
                    (missing_weak if is_weak else missing_strong)[dp][sym].add(rel)
                    if not is_weak and sym.startswith("_OBJC_CLASS_$_"):
                        objc_missing_classes[dp].add(sym)

        clues = scan_dynamic_clues(b)
        all_dynamic_fw.update(clues["framework_paths"])
        all_dynamic_usrlib.update(clues["usr_lib_paths"])

        binary_reports.append({
            "path": rel,
            "has_chained_fixups": hdr["has_chained_fixups"],
            "chained_imports_count": cf["imports_count"] if cf else 0,
            "nm_undef_count": len(nm_undefs),
            "dep_count": len(hdr["deps"]),
        })

    missing_dynamic_fw = []
    for p in sorted(all_dynamic_fw):
        m = re.match(r"^(/System/Library/(?:Private)?Frameworks/([^/]+)\.framework)$", p)
        if m:
            fw_bin = f"{m.group(1)}/Versions/A/{m.group(2)}"
            alt_bin = f"{m.group(1)}/{m.group(2)}"
            if fw_bin not in overlay_map and not safe_resolve_in_root(fw_bin, SDK_ROOT) and not safe_resolve_in_root(alt_bin, SDK_ROOT):
                missing_dynamic_fw.append(p)
        else:
            if p not in overlay_map and not safe_resolve_in_root(p, SDK_ROOT):
                missing_dynamic_fw.append(p)

    missing_dynamic_usrlib = [
        p for p in sorted(all_dynamic_usrlib)
        if p not in overlay_map and not safe_resolve_in_root(p, SDK_ROOT)
    ]

    report = {
        "chrome_app": str(CHROME_APP),
        "sdk_root": str(SDK_ROOT),
        "overlays": [str(o) for o in overlays],
        "binaries_scanned": binary_reports,
        "missing_libraries": {
            k: {"weak_only": v["weak_only"], "referrers": sorted(v["referrers"])}
            for k, v in sorted(missing_libs.items())
        },
        "missing_strong_symbols": {
            lib: {sym: sorted(refs) for sym, refs in sorted(syms.items())}
            for lib, syms in sorted(missing_strong.items())
        },
        "missing_weak_symbols": {
            lib: {sym: sorted(refs) for sym, refs in sorted(syms.items())}
            for lib, syms in sorted(missing_weak.items())
        },
        "missing_objc_classes": {
            lib: sorted(classes) for lib, classes in sorted(objc_missing_classes.items())
        },
        "dynamic_loading_clues": {
            "all_framework_strings": sorted(all_dynamic_fw),
            "missing_framework_strings": missing_dynamic_fw,
            "all_usr_lib_strings": sorted(all_dynamic_usrlib),
            "missing_usr_lib_strings": missing_dynamic_usrlib,
        },
    }

    if not extra_overlays:
        OUT_JSON.write_text(json.dumps(report, indent=2) + "\n")

    total_strong = sum(len(v) for v in missing_strong.values())
    total_weak = sum(len(v) for v in missing_weak.values())
    print(f"Scanned {len(machos)} Mach-O binaries")
    print(f"Missing libraries: {len(missing_libs)} (required={sum(1 for v in missing_libs.values() if not v['weak_only'])}, weak_only={sum(1 for v in missing_libs.values() if v['weak_only'])})")
    for k, v in sorted(missing_libs.items()):
        tag = "WEAK" if v["weak_only"] else "REQUIRED"
        print(f"  [{tag}] {k}  (refs: {len(v['referrers'])})")
    print(f"\nMissing STRONG symbols: {total_strong} across {len(missing_strong)} libraries")
    for lib, syms in sorted(missing_strong.items()):
        tag = "MISSING_LIB" if lib in missing_libs else "EXISTING_LIB"
        print(f"  [{tag}] {lib}: {len(syms)} strong")
        for s in sorted(syms):
            print(f"    {s}")
    print(f"\nMissing WEAK symbols: {total_weak} across {len(missing_weak)} libraries")
    for lib, syms in sorted(missing_weak.items()):
        tag = "MISSING_LIB" if lib in missing_libs else "EXISTING_LIB"
        print(f"  [{tag}] {lib}: {len(syms)} weak")
        for s in sorted(syms):
            print(f"    {s}")
    print(f"\nMissing dynamic framework string clues ({len(missing_dynamic_fw)}):")
    for p in missing_dynamic_fw:
        print(f"  {p}")
    print(f"Missing dynamic usr/lib string clues ({len(missing_dynamic_usrlib)}):")
    for p in missing_dynamic_usrlib:
        print(f"  {p}")


if __name__ == "__main__":
    main()
