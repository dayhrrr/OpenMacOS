#!/usr/bin/env python3
import json, os, re, subprocess, sys
from pathlib import Path
from collections import defaultdict

SDK = Path("/workspace/openmacos-work/sdk")
OV013 = Path("/workspace/openmacos-work/overlays/0.13/OpenMac-0.13-Test-Overlay/overlay")
GAPP = Path("/workspace/openmacos-work/parallel-ghostty/work/dmg-extract/Ghostty.app")
OUT_DIR = Path("/workspace/openmacos-work/parallel-ghostty/audit")
OUT_DIR.mkdir(parents=True, exist_ok=True)

def run(cmd):
    return subprocess.run(cmd, text=True, capture_output=True)

# Load 0.13 overlay map
ov_map = {}
mf = OV013 / "manifest.json"
if mf.is_file():
    for e in json.loads(mf.read_text()).get("files", []):
        ov_map[e["target"]] = OV013 / "payload" / e["file"]

def parse_deps(binary: Path):
    r = run(["llvm-objdump-19", "--macho", "--private-headers", "--arch=x86_64", str(binary)])
    if r.returncode != 0:
        r = run(["llvm-objdump-19", "--macho", "--private-headers", str(binary)])
    deps = []
    cur = None
    for line in r.stdout.splitlines():
        s = line.strip()
        if s.startswith("cmd "):
            cur = s.split()[1]
        elif s.startswith("name ") and cur in ("LC_LOAD_DYLIB", "LC_LOAD_WEAK_DYLIB", "LC_REEXPORT_DYLIB", "LC_LOAD_UPWARD_DYLIB"):
            p = s.split("name ", 1)[1].split(" (offset")[0].strip()
            deps.append((p, cur == "LC_LOAD_WEAK_DYLIB", cur == "LC_REEXPORT_DYLIB"))
    return deps

def resolve(dep_path: str, loader: Path, exec_dir: Path):
    if dep_path.startswith("@rpath/"):
        rel = dep_path[len("@rpath/"):]
        for cand in [exec_dir.parent / "Frameworks" / rel, loader.parent / rel]:
            if cand.exists():
                return cand.resolve()
        return None
    if dep_path in ov_map and ov_map[dep_path].exists():
        return ov_map[dep_path]
    if dep_path.startswith("/"):
        cand = SDK / dep_path.lstrip("/")
        if cand.exists():
            return cand.resolve()
    return None

export_cache = {}
def get_exports_recursive(binary: Path, exec_dir: Path, visited=None):
    if visited is None:
        visited = set()
    key = str(binary.resolve())
    if key in export_cache:
        return export_cache[key]
    if key in visited:
        return set()
    visited.add(key)
    r = run(["llvm-nm-19", "-gU", "--defined-only", "--arch=x86_64", str(binary)])
    if r.returncode != 0:
        r = run(["llvm-nm-19", "-gU", "--defined-only", str(binary)])
    syms = set()
    for line in r.stdout.splitlines():
        parts = line.split()
        if parts:
            syms.add(parts[-1])
    for dep, is_weak, is_reexp in parse_deps(binary):
        if is_reexp:
            rp = resolve(dep, binary, exec_dir)
            if rp and rp.is_file():
                syms |= get_exports_recursive(rp, exec_dir, visited)
    export_cache[key] = syms
    return syms

# 1. Mach-O undefined symbol audit via llvm-nm -u -m
def audit_macho_binary(binary: Path, exec_dir: Path):
    deps = parse_deps(binary)
    # map short name -> (full_path, resolved_path, is_weak)
    short_map = {}
    missing_libs = []
    for p, is_weak, is_reexp in deps:
        rp = resolve(p, binary, exec_dir)
        base = os.path.basename(p)
        short = base.split(".")[0] if base.endswith(".dylib") else base
        short_map[base] = (p, rp, is_weak)
        short_map[short] = (p, rp, is_weak)
        if base.startswith("lib"):
            short_map[base.split(".")[0]] = (p, rp, is_weak)
        if rp is None and not p.startswith("@"):
            missing_libs.append({"path": p, "weak": is_weak})

    r = run(["llvm-nm-19", "-u", "-m", "--arch=x86_64", str(binary)])
    if r.returncode != 0:
        r = run(["llvm-nm-19", "-u", "-m", str(binary)])

    strong_missing = defaultdict(list)
    weak_missing = defaultdict(list)
    total_strong = 0
    total_weak = 0

    pat = re.compile(r"\(undefined\)\s+(weak\s+)?external\s+(\S+)(?:\s+\(from\s+([^)]+)\))?")
    for line in r.stdout.splitlines():
        m = pat.search(line)
        if not m:
            continue
        is_weak_sym = bool(m.group(1))
        sym = m.group(2)
        lib_short = (m.group(3) or "UNKNOWN").strip()
        if is_weak_sym:
            total_weak += 1
        else:
            total_strong += 1
        info = short_map.get(lib_short)
        if not info:
            # try matching basename prefix
            for k, v in short_map.items():
                if k == lib_short or v[0].endswith("/" + lib_short) or os.path.basename(v[0]).startswith(lib_short + "."):
                    info = v
                    break
        if not info:
            (weak_missing if is_weak_sym else strong_missing)[lib_short].append(sym)
            continue
        full_p, rp, is_weak_lib = info
        if rp is None:
            (weak_missing if (is_weak_sym or is_weak_lib) else strong_missing)[full_p].append(sym)
            continue
        if full_p.startswith("@"):
            continue
        exps = get_exports_recursive(rp, exec_dir)
        if sym not in exps:
            (weak_missing if (is_weak_sym or is_weak_lib) else strong_missing)[full_p].append(sym)

    return {
        "binary": str(binary.relative_to(GAPP)),
        "total_strong_imports": total_strong,
        "total_weak_imports": total_weak,
        "missing_libs": missing_libs,
        "strong_missing_by_lib": {k: sorted(v) for k, v in sorted(strong_missing.items())},
        "weak_missing_by_lib": {k: sorted(v) for k, v in sorted(weak_missing.items())},
    }

bins = [
    GAPP / "Contents/MacOS/ghostty",
    GAPP / "Contents/Frameworks/Sparkle.framework/Versions/B/Sparkle",
    GAPP / "Contents/PlugIns/DockTilePlugin.plugin/Contents/MacOS/DockTilePlugin",
]
macho_results = [audit_macho_binary(b, GAPP / "Contents/MacOS") for b in bins if b.exists()]

# 2. Extract Objective-C selectors from Ghostty and compare with SDK AppKit/Foundation/QuartzCore/Metal
def get_objc_meta(binary: Path):
    r = run(["llvm-objdump-19", "--macho", "--objc-meta-data", "--arch=x86_64", str(binary)])
    if r.returncode != 0:
        r = run(["llvm-objdump-19", "--macho", "--objc-meta-data", str(binary)])
    return r.stdout

def extract_defined_objc_methods(binary: Path):
    """Parse __objc_classlist / __objc_catlist methods from llvm-objdump --objc-meta-data."""
    txt = get_objc_meta(binary)
    classes = defaultdict(set)
    all_sels = set()
    cur_cls = None
    in_methods = False
    for line in txt.splitlines():
        s = line.strip()
        if s.startswith("name ") and "0x" in s:
            # class or method name
            m = re.search(r"name 0x[0-9a-f]+ (.+)$", s)
            if m:
                val = m.group(1).strip()
                if in_methods:
                    all_sels.add(val)
                    if cur_cls:
                        classes[cur_cls].add(val)
                else:
                    if not val.startswith("v") and not val.startswith("@") and " " not in val:
                        cur_cls = val
        elif "baseMethods" in s or "instanceMethods" in s or "classMethods" in s:
            in_methods = True
        elif "baseProtocols" in s or "ivars" in s or "baseProperties" in s or "isa 0x" in s:
            in_methods = False
    return classes, all_sels

def extract_selrefs(binary: Path):
    r = run(["llvm-objdump-19", "--macho", "--section=__DATA,__objc_selrefs", "--arch=x86_64", str(binary)])
    sels = set()
    # Also try otool -v -s __DATA __objc_selrefs
    r2 = run(["llvm-otool-19", "-v", "-s", "__DATA", "__objc_selrefs", "-arch", "x86_64", str(binary)])
    for line in r2.stdout.splitlines():
        m = re.search(r"__TEXT:__objc_methname:(.+)$", line)
        if m:
            sels.add(m.group(1).strip())
    return sels

ghostty_bin = GAPP / "Contents/MacOS/ghostty"
ghostty_selrefs = extract_selrefs(ghostty_bin)

# Also extract all method names defined in SDK AppKit, Foundation, QuartzCore, Metal, CoreFoundation
sdk_fw_sels = set()
sdk_classes = {}
for fw in [
    SDK / "System/Library/Frameworks/AppKit.framework/Versions/A/AppKit",
    SDK / "System/Library/Frameworks/Foundation.framework/Versions/A/Foundation",
    SDK / "System/Library/Frameworks/QuartzCore.framework/Versions/A/QuartzCore",
    SDK / "System/Library/Frameworks/Metal.framework/Versions/A/Metal",
    SDK / "System/Library/Frameworks/CoreFoundation.framework/Versions/A/CoreFoundation",
    SDK / "System/Library/Frameworks/SwiftUI.framework/Versions/A/SwiftUI",
    SDK / "System/Library/Frameworks/MetalKit.framework/Versions/A/MetalKit",
    SDK / "System/Library/Frameworks/AppIntents.framework/Versions/A/AppIntents",
]:
    if fw.exists():
        cls_map, sels = extract_defined_objc_methods(fw)
        sdk_fw_sels |= sels
        for k, v in cls_map.items():
            sdk_classes.setdefault(k, set()).update(v)

# Also extract Ghostty's own defined methods so we don't flag Ghostty's own selectors as missing from SDK
ghostty_cls_map, ghostty_own_sels = extract_defined_objc_methods(ghostty_bin)
missing_sels = sorted(ghostty_selrefs - sdk_fw_sels - ghostty_own_sels)

# Filter window/tab/titlebar/toolbar/appkit-related missing selectors
ui_keywords = ("tab", "window", "title", "toolbar", "bar", "sheet", "panel", "screen", "menu", "view", "layer", "metal", "surface", "display", "focus", "responder", "appearance", "color", "font", "scroll", "split", "delegate", "workspace", "dock", "icon", "full", "frame", "content", "cursor", "event", "key", "mouse", "drag", "drop", "paste", "clip", "alert", "notif", "scene", "host", "nib", "coder", "archive", "open", "close", "order", "makeKey", "front", "visible", "active", "launch", "terminate", "hide", "miniatur", "zoom", "resize", "move", "origin", "size", "rect", "bounds", "layout", "constraint", "tracking", "tooltip", "popover", "accessory", "visualEffect", "material", "vibran", "blending", "corner", "shadow", "opaque", "alpha", "background", "backing", "scale", "safeArea", "insets", "margin", "padding", "stack", "grid", "text", "string", "attrib", "input", "ime", "marked", "selected", "insert", "doCommand", "interpret", "valid", "perform")
missing_ui_sels = [s for s in missing_sels if any(k in s.lower() for k in ui_keywords)]

# Print summary
report = {
    "macho_audit": macho_results,
    "ghostty_selrefs_count": len(ghostty_selrefs),
    "sdk_defined_sels_count": len(sdk_fw_sels),
    "ghostty_own_sels_count": len(ghostty_own_sels),
    "missing_sels_total": len(missing_sels),
    "missing_ui_sels_count": len(missing_ui_sels),
    "missing_ui_sels": missing_ui_sels,
    "missing_all_sels": missing_sels,
    "sdk_NSWindow_method_count": len(sdk_classes.get("NSWindow", set())),
    "sdk_NSWindow_tab_methods": sorted([m for m in sdk_classes.get("NSWindow", set()) if "tab" in m.lower() or "title" in m.lower() or "toolbar" in m.lower()]),
    "sdk_NSWindowTab_exists": "NSWindowTab" in sdk_classes,
    "sdk_NSWindowTabGroup_exists": "NSWindowTabGroup" in sdk_classes,
    "sdk_NSTitlebarAccessoryViewController_methods": sorted(sdk_classes.get("NSTitlebarAccessoryViewController", set())),
}

(OUT_DIR / "ghostty-deep-audit.json").write_text(json.dumps(report, indent=2))

print("=== MACHO AUDIT SUMMARY ===")
for r in macho_results:
    print(f"Binary: {r['binary']} (strong={r['total_strong_imports']}, weak={r['total_weak_imports']})")
    if r["missing_libs"]:
        print("  Missing libs:", r["missing_libs"])
    sm = r["strong_missing_by_lib"]
    wm = r["weak_missing_by_lib"]
    print(f"  STRONG missing symbols: {sum(len(v) for v in sm.values())} across {len(sm)} libs")
    for k, v in sm.items():
        print(f"    [STRONG] {k}: {len(v)} (sample: {v[:5]})")
    print(f"  WEAK missing symbols: {sum(len(v) for v in wm.values())} across {len(wm)} libs")
    for k, v in wm.items():
        print(f"    [WEAK] {k}: {len(v)} (sample: {v[:5]})")

print(f"\n=== OBJC SELECTOR AUDIT ===")
print(f"Ghostty selrefs: {len(ghostty_selrefs)}, SDK sels: {len(sdk_fw_sels)}, Ghostty own: {len(ghostty_own_sels)}")
print(f"Missing selectors total: {len(missing_sels)}, UI-related: {len(missing_ui_sels)}")
print(f"SDK NSWindowTab exists: {report['sdk_NSWindowTab_exists']}, NSWindowTabGroup exists: {report['sdk_NSWindowTabGroup_exists']}")
print(f"SDK NSWindow tab/title/toolbar methods ({len(report['sdk_NSWindow_tab_methods'])}): {report['sdk_NSWindow_tab_methods']}")
print(f"SDK NSTitlebarAccessoryViewController methods: {report['sdk_NSTitlebarAccessoryViewController_methods']}")
print("\nMissing UI selectors (first 80):")
for s in missing_ui_sels[:80]:
    print("  ", s)
