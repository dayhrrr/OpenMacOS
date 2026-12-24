#!/usr/bin/env python3
"""Generate clean x86_64 Mach-O assembly shims for missing Swift ABI symbols from word-audit-report.json."""
import json
from pathlib import Path

# Defaults are relative to this file (repository layout); override with OPENMAC_WORD_AUDIT / OPENMAC_WORD_SWIFT_GEN.
import os
_HERE = Path(__file__).resolve().parent
REPORT = Path(os.environ.get("OPENMAC_WORD_AUDIT", _HERE / "audit" / "word-audit-report.json"))
OUT_DIR = Path(os.environ.get("OPENMAC_WORD_SWIFT_GEN", _HERE / "swift_gen"))
OUT_DIR.mkdir(parents=True, exist_ok=True)

r = json.loads(REPORT.read_text())

# Map library target path -> short companion filename (or standalone framework name)
SWIFT_COMPANIONS = {
    "/System/Library/Frameworks/AppKit.framework/Versions/C/AppKit": "AppKit_swift",
    "/System/Library/Frameworks/SwiftUI.framework/Versions/A/SwiftUI": "SwiftUI_swift",
    "/System/Library/Frameworks/Accessibility.framework/Versions/A/Accessibility": "Accessibility_swift",
    "/System/Library/Frameworks/Foundation.framework/Versions/C/Foundation": "Foundation_swift",
    "/System/Library/Frameworks/StoreKit.framework/Versions/A/StoreKit": "StoreKit_swift",
    "/System/Library/Frameworks/AppIntents.framework/Versions/A/AppIntents": "AppIntents_swift",
    "/System/Library/Frameworks/WidgetKit.framework/Versions/A/WidgetKit": "WidgetKit_swift",
    "/usr/lib/swift/libswiftCoreGraphics.dylib": "libswiftCoreGraphics_swift",
    "/usr/lib/swift/libswiftQuartzCore.dylib": "libswiftQuartzCore_swift",
    "/usr/lib/swift/libswiftUniformTypeIdentifiers.dylib": "libswiftUTType_swift",
}

STANDALONE_SWIFT = {
    "/System/Library/Frameworks/CoreTransferable.framework/Versions/A/CoreTransferable": "CoreTransferable",
    "/System/Library/Frameworks/_StoreKit_SwiftUI.framework/Versions/A/_StoreKit_SwiftUI": "_StoreKit_SwiftUI",
    "/usr/lib/swift/libswiftCallKit.dylib": "libswiftCallKit",
    "/usr/lib/swift/libswiftCoreLocation.dylib": "libswiftCoreLocation",
    "/usr/lib/swift/libswiftIntents.dylib": "libswiftIntents",
    "/usr/lib/swift/libswiftMapKit.dylib": "libswiftMapKit",
    "/usr/lib/swift/libswiftSpatial.dylib": "libswiftSpatial",
}

DATA_SUFFIXES = ("Mn", "Mp", "Mc", "N", "WP", "Tb", "Tn", "Tq", "MV", "wv", "WV", "Ws", "Bo", "ML")

def is_data_symbol(sym: str) -> bool:
    for suf in DATA_SUFFIXES:
        if sym.endswith(suf):
            return True
    return False

def emit_asm(name: str, syms: list[str], skip: set[str] = None):
    skip = skip or set()
    lines = [
        f"/* Auto-generated dyld-unblocking Swift ABI shim for {name} */",
        "/* Note: provides Mach-O symbol exports; runtime Swift execution requires full Swift runtime/metadata. */",
        "",
    ]
    text_syms = []
    data_syms = []
    for s in sorted(set(syms)):
        if s in skip:
            continue
        if is_data_symbol(s):
            data_syms.append(s)
        else:
            text_syms.append(s)

    if text_syms:
        lines.append(".section __TEXT,__text,regular,pure_instructions")
        for s in text_syms:
            lines.append(f".globl {s}")
            lines.append(".p2align 4, 0x90")
            lines.append(f"{s}:")
            lines.append("    xorl %eax, %eax")
            lines.append("    xorl %edx, %edx")
            lines.append("    retq")
        lines.append("")

    if data_syms:
        lines.append(".section __DATA_CONST,__const")
        for s in data_syms:
            lines.append(f".globl {s}")
            lines.append(".p2align 3")
            lines.append(f"{s}:")
            lines.append("    .space 64, 0")
        lines.append("")

    (OUT_DIR / f"{name}.s").write_text("\n".join(lines) + "\n")
    return len(text_syms), len(data_syms)

# Real C overrides for libswiftCoreGraphics CGColor.black/clear/white
CG_REAL_SYMS = {
    "_$sSo10CGColorRefa12CoreGraphicsE5blackABvgZ",
    "_$sSo10CGColorRefa12CoreGraphicsE5clearABvgZ",
    "_$sSo10CGColorRefa12CoreGraphicsE5whiteABvgZ",
}

cg_real_c = """#include <CoreGraphics/CoreGraphics.h>
CGColorRef omw_cgcolor_black(void) __asm__("_$sSo10CGColorRefa12CoreGraphicsE5blackABvgZ");
CGColorRef omw_cgcolor_clear(void) __asm__("_$sSo10CGColorRefa12CoreGraphicsE5clearABvgZ");
CGColorRef omw_cgcolor_white(void) __asm__("_$sSo10CGColorRefa12CoreGraphicsE5whiteABvgZ");

CGColorRef omw_cgcolor_black(void) { return CGColorGetConstantColor(kCGColorBlack); }
CGColorRef omw_cgcolor_clear(void) { return CGColorGetConstantColor(kCGColorClear); }
CGColorRef omw_cgcolor_white(void) { return CGColorGetConstantColor(kCGColorWhite); }
"""
(OUT_DIR / "libswiftCoreGraphics_real.c").write_text(cg_real_c)

total_text = 0
total_data = 0

for lib, name in SWIFT_COMPANIONS.items():
    strong_map = r["missing_strong_symbols_in_existing_libs"].get(lib, {})
    weak_map = r["missing_weak_symbols_in_existing_libs"].get(lib, {})
    syms = [s for s, info in strong_map.items() if info["kind"] == "swift"]
    syms += [s for s, info in weak_map.items() if info["kind"] == "swift"]
    skip = CG_REAL_SYMS if name == "libswiftCoreGraphics_swift" else set()
    t, d = emit_asm(name, syms, skip=skip)
    total_text += t
    total_data += d
    print(f"Generated {name}.s: {t} text, {d} data")

for lib, name in STANDALONE_SWIFT.items():
    info = r["missing_libraries"].get(lib, {})
    syms = list(info.get("strong_symbols", {}).keys()) + list(info.get("weak_symbols", {}).keys())
    t, d = emit_asm(name, syms)
    total_text += t
    total_data += d
    print(f"Generated {name}.s: {t} text, {d} data")

print(f"Total generated Swift ABI symbols: {total_text} text + {total_data} data = {total_text + total_data}")
