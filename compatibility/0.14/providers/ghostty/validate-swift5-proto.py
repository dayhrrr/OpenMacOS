#!/usr/bin/env python3
"""Validate __TEXT,__swift5_proto conformance descriptors, witness tables, dyld bindings, and headerpad."""
import struct, subprocess, sys
from pathlib import Path

DYLIB = Path("/workspace/openmacos-work/parallel-ghostty/out/libOpenMacGhosttySwiftUI.dylib")
SWIFTUI = Path("/workspace/openmacos-work/overlay-014/payload/SwiftUI")

data = DYLIB.read_bytes()
ncmds, sizeofcmds = struct.unpack("<II", data[16:24])
pos = 32
segs = []
proto_sec = None
first_sect_off = None
for _ in range(ncmds):
    cmd, cmdsize = struct.unpack("<II", data[pos:pos+8])
    if cmd == 0x19:
        segname = data[pos+8:pos+24].rstrip(b"\x00").decode()
        vmaddr, vmsize, foff, _, _, _, nsects = struct.unpack("<QQQQIII", data[pos+24:pos+68])
        segs.append((vmaddr, vmsize, foff))
        spos = pos + 72
        for _ in range(nsects):
            sname = data[spos:spos+16].rstrip(b"\x00").decode()
            saddr, ssize, soff = struct.unpack("<QQI", data[spos+32:spos+52])
            if segname == "__TEXT" and soff > 0:
                first_sect_off = soff if first_sect_off is None else min(first_sect_off, soff)
            if sname == "__swift5_proto":
                proto_sec = (saddr, ssize, soff)
            spos += 80
    pos += cmdsize

def vm_to_off(a):
    for vmaddr, vmsize, foff in segs:
        if vmaddr <= a < vmaddr + vmsize:
            return foff + (a - vmaddr)
    return None

assert proto_sec is not None, "MISSING __TEXT,__swift5_proto section!"
saddr, ssize, soff = proto_sec
assert ssize == 8 * 4, f"Expected 8 __swift5_proto entries (32 bytes), got {ssize}"

r = subprocess.run(["llvm-nm-19", "-n", str(DYLIB)], text=True, capture_output=True, check=True)
sym_at = {}
for l in r.stdout.splitlines():
    p = l.split()
    if len(p) >= 3:
        sym_at[int(p[0], 16)] = p[2]

# Check every undefined symbol from SwiftUI exists in SwiftUI
sw_exports = set()
r2 = subprocess.run(["llvm-nm-19", "-gU", str(SWIFTUI)], text=True, capture_output=True, check=True)
for l in r2.stdout.splitlines():
    p = l.split()
    if len(p) >= 3:
        sw_exports.add(p[2])

r3 = subprocess.run(["llvm-nm-19", "-u", str(DYLIB)], text=True, capture_output=True, check=True)
for l in r3.stdout.splitlines():
    sym = l.strip().split()[-1]
    if "7SwiftUI" in sym:
        assert sym in sw_exports, f"MISSING SwiftUI export for undefined {sym}!"

expected_mcs = {
    "_$s7SwiftUI14RadialGradientVAA10ShapeStyleAAMc",
    "_$s7SwiftUI14RadialGradientVAA4ViewAAMc",
    "_$s7SwiftUI15AngularGradientVAA10ShapeStyleAAMc",
    "_$s7SwiftUI15AngularGradientVAA4ViewAAMc",
    "_$s7SwiftUI19ConcentricRectangleVAA4ViewAAMc",
    "_$s7SwiftUI19ConcentricRectangleVAA5ShapeAAMc",
    "_$s7SwiftUI19_TaskValueModifier2VyxGAA12ViewModifierAAMc",
    "pd_concrete_TaskValueModifier2_ViewModifier_Mc",
}
found_mcs = set()
for i in range(0, ssize, 4):
    rel = struct.unpack("<i", data[soff+i:soff+i+4])[0]
    mc_va = saddr + i + rel
    mc_sym = sym_at.get(mc_va)
    assert mc_sym in expected_mcs, f"Unexpected __swift5_proto entry -> 0x{mc_va:x} ({mc_sym})"
    found_mcs.add(mc_sym)

    mo = vm_to_off(mc_va)
    proto_rel, type_rel, wt_rel, flags = struct.unpack("<iiiI", data[mo:mo+16])
    proto_va = (mc_va + 0) + proto_rel
    type_va = (mc_va + 4) + type_rel
    wt_va = (mc_va + 8) + wt_rel
    assert (proto_va & 1) == 1, f"{mc_sym}: proto pointer must be indirect (low bit 1)"
    assert sym_at.get(type_va, "").endswith("VMn"), f"{mc_sym}: type_va 0x{type_va:x} ({sym_at.get(type_va)}) is not a VMn"
    assert sym_at.get(wt_va, "").endswith("WP"), f"{mc_sym}: wt_va 0x{wt_va:x} ({sym_at.get(wt_va)}) is not a WP"
    assert flags == 0, f"{mc_sym}: expected flags=0, got 0x{flags:x}"

    # Verify WP[0] == mc_va and WP[3..6] are non-zero code pointers
    wo = vm_to_off(wt_va)
    w = struct.unpack("<7Q", data[wo:wo+56])
    assert w[0] == mc_va, f"{mc_sym}: WP[0]=0x{w[0]:x} != mc_va 0x{mc_va:x}"
    for k in (3, 4, 5, 6):
        assert w[k] != 0, f"{mc_sym}: WP[{k}] is NULL!"
    print(f"  OK {mc_sym} -> type={sym_at[type_va]} wt={sym_at[wt_va]} (WP[3..6] non-null)")

assert found_mcs == expected_mcs, f"Missing conformances: {expected_mcs - found_mcs}"

# Verify headerpad headroom for LC_REEXPORT_DYLIB /usr/lib/libOMW_SwiftUI.dylib (~56 bytes)
headroom = first_sect_off - (32 + sizeofcmds)
assert headroom >= 0x100, f"Headerpad headroom too small: {headroom} bytes"
print(f"PASS: all 7 __TEXT,__swift5_proto conformances valid, all SwiftUI imports resolved, headerpad headroom = {headroom} bytes (0x{headroom:x})")
