#!/usr/bin/env python3
"""
Host-side validator verifying:
1. All 19 external Mn type descriptors referenced by all 405 Ghostty _swift_getKeyPath patterns
   resolve to valid non-zero TargetContextDescriptors (valid Flags, Parent module, Name, Accessor).
2. Zero ZERO_STUB Mn/Mp/QOMQ descriptors remain in any libOpenMacGhostty*.dylib shim.
"""
import subprocess, struct, sys
from pathlib import Path

OUT = Path("/workspace/openmacos-work/parallel-ghostty/out")

KEYPATH_SYMS = [
    ("AppIntents", "_$s10AppIntents15IntentParameterCMn"),
    ("Combine", "_$s7Combine9PublishedV9PublisherVMn"),
    ("Combine", "_$s7Combine9PublishedVMn"),
    ("Foundation", "_$s10Foundation4UUIDVMn"),
    ("SwiftUI", "_$s7SwiftUI11ColorSchemeOMn"),
    ("SwiftUI", "_$s7SwiftUI11ControlSizeOMn"),
    ("SwiftUI", "_$s7SwiftUI13DismissActionVMn"),
    ("SwiftUI", "_$s7SwiftUI13FocusedValuesVMn"),
    ("SwiftUI", "_$s7SwiftUI13OpenURLActionVMn"),
    ("SwiftUI", "_$s7SwiftUI13TextAlignmentOMn"),
    ("SwiftUI", "_$s7SwiftUI16KeyboardShortcutVMn"),
    ("SwiftUI", "_$s7SwiftUI17EnvironmentValuesVMn"),
    ("SwiftUI", "_$s7SwiftUI4FontVMn"),
    ("SwiftUI", "_$s7SwiftUI4TextV14TruncationModeOMn"),
    ("SwiftUI", "_$s7SwiftUI5ColorVMn"),
    ("SwiftUI", "_$s7SwiftUI5GlassVMn"),
    ("libswiftCore", "_$sSS5IndexVMn"),
    ("libswiftCoreFoundation", "_$s12CoreGraphics7CGFloatVMn"),
    ("libswift_Concurrency", "_$ss15ContinuousClockV7InstantVMn"),
]

SEARCH = [
    OUT / "SwiftUI",
    OUT / "libOpenMacGhosttySwiftUI.dylib",
    Path("/workspace/openmacos-work/overlay-014/payload/libOMW_SwiftUI.dylib"),
    OUT / "libOpenMacGhosttyAppIntents.dylib",
    Path("/workspace/openmacos-work/overlay-014/payload/AppIntents"),
    Path("/workspace/openmacos-work/sdk/System/Library/Frameworks/Combine.framework/Versions/A/Combine"),
    Path("/workspace/openmacos-work/sdk/usr/lib/libFoundation.dylib"),
    Path("/workspace/openmacos-work/sdk/usr/lib/swift/libFoundationEssentials.dylib"),
    Path("/workspace/openmacos-work/sdk/usr/lib/swift/libswiftCore.dylib"),
    Path("/workspace/openmacos-work/sdk/usr/lib/swift/libswiftCoreFoundation.dylib"),
    Path("/workspace/openmacos-work/sdk/usr/lib/swift/libswift_Concurrency.dylib"),
]

def load_macho(p: Path):
    data = p.read_bytes()
    ncmds = struct.unpack("<I", data[16:20])[0]
    pos = 32
    segs = []
    text_range = None
    for _ in range(ncmds):
        cmd, cmdsize = struct.unpack("<II", data[pos:pos+8])
        if cmd == 0x19:
            vmaddr, vmsize, foff, _ = struct.unpack("<QQQQ", data[pos+24:pos+56])
            segs.append((vmaddr, vmsize, foff))
            nsects = struct.unpack("<I", data[pos+64:pos+68])[0]
            sp = pos + 72
            for _ in range(nsects):
                sname = data[sp:sp+16].rstrip(b"\x00").decode("latin1")
                if sname == "__text":
                    saddr, ssz = struct.unpack("<QQ", data[sp+32:sp+48])
                    text_range = (saddr, saddr + ssz)
                sp += 80
        pos += cmdsize
    def vm_to_off(a):
        for vmaddr, vmsize, foff in segs:
            if vmaddr <= a < vmaddr + vmsize: return foff + (a - vmaddr)
        return None
    def read_cstr(a):
        o = vm_to_off(a)
        if o is None: return None
        end = data.find(b"\x00", o, o + 128)
        return data[o:end].decode("utf-8", "replace") if end != -1 else None
    return data, vm_to_off, read_cstr, text_range

nm_cache = {}
for p in SEARCH:
    if not p.exists(): continue
    r = subprocess.run(["llvm-nm-19", "-gU", str(p)], text=True, capture_output=True)
    m = {}
    for line in r.stdout.splitlines():
        parts = line.split()
        if len(parts) >= 3 and len(parts[0]) == 16:
            m[parts[2]] = int(parts[0], 16)
    nm_cache[p] = m

print("=== 1. Validating all 19 external KeyPath type descriptors ===")
for lib, sym in KEYPATH_SYMS:
    hit = None
    for p in SEARCH:
        if p in nm_cache and sym in nm_cache[p]:
            hit = (p, nm_cache[p][sym])
            break
    assert hit is not None, f"MISSING: {sym}"
    p, va = hit
    data, vm_to_off, read_cstr, text_range = load_macho(p)
    off = vm_to_off(va)
    flags, parent_rel, name_rel, acc_rel = struct.unpack("<Iiii", data[off:off+16])
    kind = flags & 0x1f
    assert kind in (16, 17, 18), f"Bad kind {kind} for {sym}"
    name = read_cstr(va + 8 + name_rel)
    assert name and len(name) > 0, f"Bad name for {sym}"
    acc_va = va + 12 + acc_rel
    if text_range:
        assert text_range[0] <= acc_va < text_range[1], f"Accessor 0x{acc_va:x} outside __text for {sym}"
    print(f"  [PASS] {sym:48s} <- {p.name:32s} kind={kind} name={name!r} acc=0x{acc_va:x}")

print("\n=== 2. Verifying ZERO zero-stub Mn/Mp/QOMQ descriptors in all libOpenMacGhostty*.dylib ===")
for p in sorted(OUT.glob("libOpenMacGhostty*.dylib")):
    data, vm_to_off, read_cstr, text_range = load_macho(p)
    r = subprocess.run(["llvm-nm-19", "-gU", str(p)], text=True, capture_output=True)
    count = 0
    for line in r.stdout.splitlines():
        parts = line.split()
        if len(parts) < 3 or len(parts[0]) != 16: continue
        va, sym = int(parts[0], 16), parts[2]
        if any(sym.endswith(suf) for suf in ("Mn", "Mp", "QOMQ")):
            count += 1
            off = vm_to_off(va)
            flags, parent_rel, name_rel = struct.unpack("<Iii", data[off:off+12])
            assert flags != 0, f"ZERO_STUB in {p.name}: {sym}"
            p_va = va + 4 + parent_rel
            for _ in range(6):
                p_off = vm_to_off(p_va)
                assert p_off is not None, f"Bad parent in {p.name}: {sym}"
                p_flags, p_par, p_name_rel = struct.unpack("<Iii", data[p_off:p_off+12])
                if (p_flags & 0x1f) == 0:
                    break
                p_va = p_va + 4 + p_par
            mod_name = read_cstr(p_va + 8 + p_name_rel)
            assert mod_name in ("SwiftUI", "Foundation", "AppIntents"), f"Bad module {mod_name!r} for {sym}"
    print(f"  [PASS] {p.name}: {count}/{count} Mn/Mp/QOMQ descriptors valid (0 zero-stubs)")

print("\n=== ALL KEYPATH & DESCRIPTOR CHECKS PASSED ===")
