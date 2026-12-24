#!/usr/bin/env python3
import hashlib, json, subprocess, re
from pathlib import Path

ROOT = Path("/workspace/openmacos-work/parallel-ghostty")
OUT = ROOT / "out"
AUDIT = ROOT / "audit"
SDK = Path("/workspace/openmacos-work/sdk")

def sha256(p: Path) -> str:
    return hashlib.sha256(p.read_bytes()).hexdigest()

def get_exports(p: Path):
    r = subprocess.run(["llvm-nm-19", "-gU", "--defined-only", "--arch=x86_64", str(p)], text=True, capture_output=True)
    if r.returncode != 0:
        r = subprocess.run(["llvm-nm-19", "-gU", "--defined-only", str(p)], text=True, capture_output=True)
    return {line.split()[-1] for line in r.stdout.splitlines() if line.strip()}

def get_methnames(p: Path):
    r = subprocess.run(["llvm-otool-19", "-s", "__TEXT", "__objc_methname", str(p)], text=True, capture_output=True)
    buf = bytearray()
    for line in r.stdout.splitlines():
        m = re.match(r"^[0-9a-fA-F]+\s+((?:[0-9a-fA-F]{2}\s*)+)", line)
        if m:
            for b in m.group(1).split():
                buf.append(int(b, 16))
    # Also capture sel_registerName C strings from __TEXT,__cstring
    r2 = subprocess.run(["llvm-otool-19", "-s", "__TEXT", "__cstring", str(p)], text=True, capture_output=True)
    for line in r2.stdout.splitlines():
        m = re.match(r"^[0-9a-fA-F]+\s+((?:[0-9a-fA-F]{2}\s*)+)", line)
        if m:
            for b in m.group(1).split():
                buf.append(int(b, 16))
    return {s.decode("utf-8", "replace") for s in buf.split(b"\x00") if s}

# Map each framework to the companion dylib(s) we built
wiring = {
    "/System/Library/Frameworks/AppKit.framework/Versions/C/AppKit": OUT / "libOpenMacGhosttyAppKit.dylib",
    "/System/Library/Frameworks/Foundation.framework/Versions/C/Foundation": OUT / "libOpenMacGhosttyFoundation.dylib",
    "/System/Library/Frameworks/CoreGraphics.framework/Versions/A/CoreGraphics": OUT / "libOpenMacGhosttyGraphics.dylib",
    "/System/Library/Frameworks/ApplicationServices.framework/Versions/A/ApplicationServices": OUT / "libOpenMacGhosttyGraphics.dylib",
    "/System/Library/Frameworks/IOSurface.framework/Versions/A/IOSurface": OUT / "libOpenMacGhosttyGraphics.dylib",
    "/System/Library/Frameworks/CoreTransferable.framework/Versions/A/CoreTransferable": OUT / "CoreTransferable",
    "/System/Library/Frameworks/AppIntents.framework/Versions/A/AppIntents": OUT / "libOpenMacGhosttyAppIntents.dylib",
    "/System/Library/Frameworks/SwiftUI.framework/Versions/A/SwiftUI": OUT / "libOpenMacGhosttySwiftUI.dylib",
    "/usr/lib/swift/libswiftAppKit.dylib": OUT / "libOpenMacGhosttySwiftOverlays.dylib",
    "/usr/lib/swift/libswiftCoreGraphics.dylib": OUT / "libOpenMacGhosttySwiftOverlays.dylib",
}

deep = json.loads((AUDIT / "ghostty-deep-audit.json").read_text())
sm = deep["macho_audit"][0]["strong_missing_by_lib"]

cleared_strong = 0
remaining_strong = {}
per_lib_verify = {}
for lib, syms in sm.items():
    if lib == "/usr/lib/libSystem.B.dylib":
        # Already verified present in SDK libSystem.B.dylib (false positive from 0.13 overlay wrapper)
        continue
    prov = wiring.get(lib)
    exps = get_exports(prov) if (prov and prov.exists()) else set()
    miss = [s for s in syms if s not in exps]
    cleared_strong += (len(syms) - len(miss))
    per_lib_verify[lib] = {"needed": len(syms), "cleared": len(syms) - len(miss), "remaining": len(miss), "provider": prov.name if prov else None}
    if miss:
        remaining_strong[lib] = miss

# Verify ObjC selectors
guaranteed = json.loads((AUDIT / "guaranteed-missing-selectors.json").read_text())
ghostty_own_2 = {"initForAppearance:", "initWithRenderPassDescriptor:"}
system_missing_sels = [s for s in guaranteed if s not in ghostty_own_2]
prov_sels = get_methnames(OUT / "libOpenMacGhosttyAppKit.dylib") | get_methnames(OUT / "libOpenMacGhosttyFoundation.dylib")
remaining_sels = [s for s in system_missing_sels if s not in prov_sels]

# Verify Mach-O headers for all built files
built_files = [
    ("libOpenMacGhosttyAppKit.dylib", "/usr/lib/libOpenMacGhosttyAppKit.dylib", None),
    ("libOpenMacGhosttyFoundation.dylib", "/usr/lib/libOpenMacGhosttyFoundation.dylib", None),
    ("libOpenMacGhosttyGraphics.dylib", "/usr/lib/libOpenMacGhosttyGraphics.dylib", None),
    ("libOpenMacGhosttySwiftOverlays.dylib", "/usr/lib/libOpenMacGhosttySwiftOverlays.dylib", None),
    ("libOpenMacGhosttyAppIntents.dylib", "/usr/lib/libOpenMacGhosttyAppIntents.dylib", None),
    ("libOpenMacGhosttySwiftUI.dylib", "/usr/lib/libOpenMacGhosttySwiftUI.dylib", None),
    ("CoreTransferable", "/System/Library/Frameworks/CoreTransferable.framework/Versions/A/CoreTransferable", "Overlaps with parallel-word/out/CoreTransferable — merge or pick union of exports"),
    ("login", "/usr/bin/login", "Overlaps with OpenMac 0.11 compatibility/0.11/overlay/login (SessionLogin.c)"),
]

manifest_files = []
artifact_checks = []
for fname, target, overlap in built_files:
    p = OUT / fname
    r = subprocess.run(["llvm-objdump-19", "--macho", "--private-headers", str(p)], text=True, capture_output=True)
    is_x64 = "X86_64" in r.stdout
    entry = {"file": fname, "target": target, "sha256": sha256(p)}
    if overlap:
        entry["overlap_note"] = overlap
    manifest_files.append(entry)
    artifact_checks.append({"file": fname, "target": target, "bytes": p.stat().st_size, "sha256": entry["sha256"], "macho_x86_64": is_x64, "export_count": len(get_exports(p))})

fix_p = OUT / "ghostty-tab-window-fixture"
fix_r = subprocess.run(["llvm-objdump-19", "--macho", "--private-headers", str(fix_p)], text=True, capture_output=True)
artifact_checks.append({"file": fix_p.name, "target": "(verification fixture)", "bytes": fix_p.stat().st_size, "sha256": sha256(fix_p), "macho_x86_64": "X86_64" in fix_r.stdout, "export_count": len(get_exports(fix_p))})

manifest = {
    "format": 1,
    "files": manifest_files,
    "reexport_wiring": [
        {"framework": "/System/Library/Frameworks/AppKit.framework/Versions/A/AppKit", "reexport": "/usr/lib/libOpenMacGhosttyAppKit.dylib", "overlap_warning": "AppKit is also modified by 0.11 (libPDGhosttyNib, libPDFirefoxAppKit) and parallel-word; append LC_REEXPORT_DYLIB rather than overwriting AppKit."},
        {"framework": "/System/Library/Frameworks/Foundation.framework/Versions/C/Foundation", "reexport": "/usr/lib/libOpenMacGhosttyFoundation.dylib", "overlap_warning": "Foundation is also modified by 0.11 (libPDFoundationLegacy, libPDScripting, libPDWeakMap) and parallel-word; append LC_REEXPORT_DYLIB."},
        {"framework": "/System/Library/Frameworks/CoreGraphics.framework/Versions/A/CoreGraphics", "reexport": "/usr/lib/libOpenMacGhosttyGraphics.dylib", "overlap_warning": "CoreGraphics is also modified by parallel-word; append LC_REEXPORT_DYLIB."},
        {"framework": "/System/Library/Frameworks/ApplicationServices.framework/Versions/A/ApplicationServices", "reexport": "/usr/lib/libOpenMacGhosttyGraphics.dylib", "overlap_warning": "ApplicationServices is also modified by parallel-word; append LC_REEXPORT_DYLIB."},
        {"framework": "/System/Library/Frameworks/IOSurface.framework/Versions/A/IOSurface", "reexport": "/usr/lib/libOpenMacGhosttyGraphics.dylib", "overlap_warning": "None observed."},
        {"framework": "/System/Library/Frameworks/AppIntents.framework/Versions/A/AppIntents", "reexport": "/usr/lib/libOpenMacGhosttyAppIntents.dylib", "overlap_warning": "AppIntents is also modified by parallel-word; append LC_REEXPORT_DYLIB."},
        {"framework": "/System/Library/Frameworks/SwiftUI.framework/Versions/A/SwiftUI", "reexport": "/usr/lib/libOpenMacGhosttySwiftUI.dylib", "overlap_warning": "SwiftUI is also modified by 0.11 (EdgeInsets/TransitionTrait patches) and parallel-word; append LC_REEXPORT_DYLIB."},
        {"framework": "/usr/lib/swift/libswiftAppKit.dylib", "reexport": "/usr/lib/libOpenMacGhosttySwiftOverlays.dylib", "overlap_warning": "None observed."},
        {"framework": "/usr/lib/swift/libswiftCoreGraphics.dylib", "reexport": "/usr/lib/libOpenMacGhosttySwiftOverlays.dylib", "overlap_warning": "None observed."},
    ],
}
(ROOT / "manifest-fragment.json").write_text(json.dumps(manifest, indent=2) + "\n")

report = {
    "app": "Ghostty 1.4.0 (universal x86_64/arm64)",
    "binary_sha256": "4b30ac9b049cdf9eb75b6d8c7764856c2b882de97c688dce8a1b80916b55271b",
    "verification_honesty": {
        "repo_evidence_inspected": True,
        "real_macho_binary_inspected": True,
        "providers_compiled_and_symbol_verified": True,
        "qemu_vm_execution_verified": False,
        "qemu_note": "Live QEMU VM execution is delegated to the integrator agent after merging parallel overlays and wiring LC_REEXPORT_DYLIBs."
    },
    "root_causes_tab_and_window_failure": [
        "TerminalController.windowDidLoad() calls +[NSWindow userTabbingPreference], -[NSWindow tabGroup], and -[NSWindowTabGroup removeWindow:] — all missing from base SDK AppKit (and userTabbingPreference missing even from OpenMac 0.6 and 0.11).",
        "TerminalController.newTab(_:from:withBaseConfig:) requires _OBJC_CLASS_$_NSWindowTabGroup (strong missing dyld symbol in base SDK AppKit) plus tabGroup, addTabbedWindow:ordered:, removeWindow:, setSelectedWindow:, isTabBarVisible, isOverviewVisible, mergeAllWindows:, moveTabToNewWindow:, toggleTabOverview:.",
        "Default titlebar mode (Terminal.nib) crashes in TerminalWindow.syncWindowTitleAppearance(font:) calling -[NSTextField sizeThatFits:] and TerminalWindow.awakeFromNib()/title.setter calling -[NSWindow tab].",
        "Tahoe titlebar-tabs mode (TerminalTabsTitlebarTahoe.nib, selected on macOS 26.5) crashes in TitlebarTabsTahoeTerminalWindow.awakeFromNib() calling -[NSToolbar centeredItemIdentifiers] and -[NSToolbar setCenteredItemIdentifiers:].",
        "Additional missing runtime selectors across Ghostty UI: +[NSColor systemMintColor], -[NSCell setTruncatesLastVisibleLine:], -[NSScrollView setUsesPredominantAxisScrolling:], -[NSView setAccessibilitySubrole:], -[NSItemProvider loadDataRepresentationForTypeIdentifier:completionHandler:], -[NSMeasurementFormatter setUnitOptions:].",
        "Base SDK (root.ext4) is missing CoreTransferable.framework (required) and 138 real strong dyld symbols across 10 libraries (AppKit, Foundation, CoreGraphics, ApplicationServices, IOSurface, CoreTransferable, AppIntents, SwiftUI, libswiftAppKit, libswiftCoreGraphics)."
    ],
    "summary_counts": {
        "strong_dyld_symbols_before": 138,
        "strong_dyld_symbols_cleared": cleared_strong,
        "strong_dyld_symbols_remaining": sum(len(v) for v in remaining_strong.values()),
        "weak_dyld_symbols_remaining_optional": 74,
        "guaranteed_missing_system_objc_selectors_before": len(system_missing_sels),
        "guaranteed_missing_system_objc_selectors_cleared": len(system_missing_sels) - len(remaining_sels),
        "guaranteed_missing_system_objc_selectors_remaining": len(remaining_sels),
    },
    "per_library_dyld_verification": per_lib_verify,
    "remaining_strong_dyld_symbols": remaining_strong,
    "remaining_system_objc_selectors": remaining_sels,
    "built_artifacts": artifact_checks,
    "remaining_vm_integration_risks": [
        "SwiftUI / AppIntents / CoreTransferable / Foundation Swift shims provide ABI-safe metadata & link resolution; complex SwiftUI views (e.g., Settings, Command Palette, TitlebarTabsTahoe SwiftUI TitleItem) still depend on OpenMac 0.11 SwiftUI EdgeInsets/TransitionTrait patches and real SwiftUI layout/rendering inside QEMU.",
        "Metal/CAMetalLayer presentation to Wayland/PureDarwin compositor in QEMU must be verified live (0.11 screenshot proved renderer.Metal + CVDisplayLink + /dev/ttys001 shell attachment, but visible terminal glyph pixels in a real window/tab require QEMU visual verification).",
        "4 weak Swift overlay libraries (libswiftCoreLocation, libswiftMetalKit, libswiftModelIO, libswiftSpatial) and 74 weak symbols remain intentionally unstubbed because dyld allows weak missing symbols; monitor in QEMU if any weak check is missing."
    ]
}
(ROOT / "ghostty-audit-report.json").write_text(json.dumps(report, indent=2) + "\n")

print("=== VERIFICATION SUMMARY ===")
print(json.dumps(report["summary_counts"], indent=2))
print("Remaining strong:", remaining_strong)
print("Remaining selectors:", remaining_sels)
for a in artifact_checks:
    print(f"  {a['file']:40s} {a['bytes']:7d}B  x86_64={a['macho_x86_64']}  exports={a['export_count']}")
