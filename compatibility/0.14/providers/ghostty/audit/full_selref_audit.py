#!/usr/bin/env python3
import struct, subprocess, re, json
from pathlib import Path
from collections import defaultdict

GHOSTTY = Path("/workspace/openmacos-work/parallel-ghostty/work/dmg-extract/Ghostty.app/Contents/MacOS/ghostty")
X64 = Path("/workspace/openmacos-work/parallel-ghostty/work/ghostty-x86_64")
SDK = Path("/workspace/openmacos-work/sdk")

def parse_macho_selrefs(path: Path):
    m = path.read_bytes()
    if struct.unpack(">I", m[:4])[0] == 0xcafebabe:
        nfat = struct.unpack(">I", m[4:8])[0]
        for i in range(nfat):
            ct, cs, off, sz, al = struct.unpack(">IIIII", m[8+i*20:28+i*20])
            if ct == 0x01000007:
                m = m[off:off+sz]
                break
    ncmds = struct.unpack("<I", m[16:20])[0]
    sections = {}
    pos = 32
    for _ in range(ncmds):
        cmd, cmdsize = struct.unpack("<II", m[pos:pos+8])
        if cmd == 0x19:
            nsects = struct.unpack("<I", m[pos+64:pos+68])[0]
            spos = pos + 72
            for _ in range(nsects):
                sn = m[spos:spos+16].split(b"\x00", 1)[0].decode()
                gn = m[spos+16:spos+32].split(b"\x00", 1)[0].decode()
                addr, size, offset = struct.unpack("<QQI", m[spos+32:spos+52])
                sections[(gn, sn)] = (addr, size, offset)
                spos += 80
        pos += cmdsize
    mn_addr, mn_size, mn_off = sections[("__TEXT", "__objc_methname")]
    sr_addr, sr_size, sr_off = sections[("__DATA", "__objc_selrefs")]
    sels = set()
    for i in range(0, sr_size, 8):
        raw = struct.unpack("<Q", m[sr_off+i:sr_off+i+8])[0]
        target = raw if (mn_addr <= raw < mn_addr + mn_size) else (0x100000000 + (raw & 0xFFFFFFFFF))
        if mn_addr <= target < mn_addr + mn_size:
            o = mn_off + (target - mn_addr)
            end = m.index(b"\x00", o)
            sels.add(m[o:end].decode("utf-8", "replace"))
    return sels

def extract_implemented_methods(fw_path: Path):
    """Use llvm-objdump --macho --objc-meta-data to get ACTUAL implemented methods per class/category."""
    r = subprocess.run(["llvm-objdump-19", "--macho", "--objc-meta-data", "--arch=x86_64", str(fw_path)], text=True, capture_output=True)
    if r.returncode != 0 or not r.stdout:
        r = subprocess.run(["llvm-objdump-19", "--macho", "--objc-meta-data", str(fw_path)], text=True, capture_output=True)
    methods = set()
    by_class = defaultdict(set)
    cur_cls = None
    in_mlist = False
    for line in r.stdout.splitlines():
        s = line.strip()
        if s.startswith("baseMethods") or s.startswith("instanceMethods") or s.startswith("classMethods"):
            in_mlist = True
            continue
        if s.startswith(("baseProtocols", "ivars", "baseProperties", "isa ", "superclass ", "Contents of (__DATA,__objc_protolist)")):
            in_mlist = False
            continue
        if s.startswith("name 0x"):
            # Formats: 'name 0x... (0x...) foo:' or 'name 0x... foo:'
            parts = s.split()
            val = parts[-1]
            if in_mlist:
                methods.add(val)
                if cur_cls:
                    by_class[cur_cls].add(val)
            else:
                if not val.startswith(("@", "v", "c", "q", "Q", "d", "B")) or ":" not in val:
                    cur_cls = val
    return methods, by_class

ghostty_selrefs = parse_macho_selrefs(X64)
ghostty_own_methods, ghostty_classes = extract_implemented_methods(X64)

sdk_methods = set()
sdk_by_class = defaultdict(set)
fw_list = [
    SDK / "System/Library/Frameworks/AppKit.framework/Versions/A/AppKit",
    SDK / "System/Library/Frameworks/Foundation.framework/Versions/C/Foundation",
    SDK / "System/Library/Frameworks/CoreFoundation.framework/Versions/A/CoreFoundation",
    SDK / "System/Library/Frameworks/QuartzCore.framework/Versions/A/QuartzCore",
    SDK / "System/Library/Frameworks/Metal.framework/Versions/A/Metal",
    SDK / "System/Library/Frameworks/MetalKit.framework/Versions/A/MetalKit",
    SDK / "System/Library/Frameworks/SwiftUI.framework/Versions/A/SwiftUI",
    SDK / "System/Library/Frameworks/AppIntents.framework/Versions/A/AppIntents",
    SDK / "System/Library/Frameworks/UserNotifications.framework/Versions/A/UserNotifications",
    SDK / "System/Library/Frameworks/WebKit.framework/Versions/A/WebKit",
    SDK / "System/Library/Frameworks/UniformTypeIdentifiers.framework/Versions/A/UniformTypeIdentifiers",
    SDK / "usr/lib/libobjc.A.dylib",
]
for fw in fw_list:
    if fw.exists():
        m, bc = extract_implemented_methods(fw)
        sdk_methods |= m
        for k, v in bc.items():
            sdk_by_class[k] |= v

# Also check Sparkle.framework methods (since Ghostty calls Sparkle selectors!)
sparkle = GHOSTTY.parent.parent / "Frameworks/Sparkle.framework/Versions/B/Sparkle"
sparkle_methods = set()
if sparkle.exists():
    sparkle_methods, _ = extract_implemented_methods(sparkle)

# Missing selrefs = referenced in Ghostty's __objc_selrefs, NOT implemented in SDK, NOT in Ghostty itself, NOT in Sparkle
truly_missing = sorted(ghostty_selrefs - sdk_methods - ghostty_own_methods - sparkle_methods)

# Also check key AppKit classes specifically
key_classes = ["NSWindow", "NSWindowController", "NSToolbar", "NSTitlebarAccessoryViewController", "NSApplication", "NSWorkspace", "NSView", "NSTextField", "NSControl", "NSStackView", "NSMenu", "NSMenuItem", "NSScreen", "NSAlert", "NSVisualEffectView", "CAMetalLayer", "NSResponder"]
cls_summary = {c: len(sdk_by_class.get(c, set())) for c in key_classes}

out = {
    "ghostty_selrefs": len(ghostty_selrefs),
    "ghostty_own_methods": len(ghostty_own_methods),
    "sdk_implemented_methods": len(sdk_methods),
    "truly_missing_count": len(truly_missing),
    "truly_missing_selrefs": truly_missing,
    "sdk_key_class_method_counts": cls_summary,
}
Path("/workspace/openmacos-work/parallel-ghostty/audit/truly-missing-selrefs.json").write_text(json.dumps(out, indent=2))

print(f"Ghostty selrefs: {len(ghostty_selrefs)}")
print(f"Ghostty own implemented methods: {len(ghostty_own_methods)}")
print(f"SDK implemented methods: {len(sdk_methods)}")
print(f"SDK key class method counts: {cls_summary}")
print(f"\nTRULY MISSING SELREFS ({len(truly_missing)}):")
for s in truly_missing:
    print(" ", s)
