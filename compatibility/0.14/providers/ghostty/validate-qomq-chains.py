#!/usr/bin/env python3
"""Validate every TargetOpaqueTypeDescriptor (QOMQ) parent chain & trailing entries in Ghostty shims."""
import subprocess, struct
from pathlib import Path

OUT = Path("/workspace/openmacos-work/parallel-ghostty/out")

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
        end = data.find(b"\x00", o, o + 128)
        return data[o:end].decode("utf-8", "replace")
    return data, vm_to_off, read_cstr, text_range

EXPECTED = {
    # 1-param SwiftUI View QOMQs: Opaque(2,2,4) -> Anon(1,1,2) -> Ext(1,1,2) -> Mod("SwiftUI")
    "_$s7SwiftUI4ViewPAAE10monospacedyQrSbFQOMQ": [(4,2,2,4), (2,1,1,2), (1,1,1,2), (0, "SwiftUI")],
    "_$s7SwiftUI4ViewPAAE13onMoveCommand7performQryAA0eF9DirectionOcSg_tFQOMQ": [(4,2,2,4), (2,1,1,2), (1,1,1,2), (0, "SwiftUI")],
    "_$s7SwiftUI4ViewPAAE6onDrop2of8delegateQrSay22UniformTypeIdentifiers6UTTypeVG_AA0E8Delegate_ptFQOMQ": [(4,2,2,4), (2,1,1,2), (1,1,1,2), (0, "SwiftUI")],
    "_$s7SwiftUI4ViewPAAE12pointerStyleyQrAA07PointerE0VSgFQOMQ": [(4,2,2,4), (2,1,1,2), (1,1,1,2), (0, "SwiftUI")],
    # 2-param SwiftUI View QOMQs (unconstrained Value): Opaque(3,2,5) -> Anon(2,1,3) -> Ext(1,1,2) -> Mod("SwiftUI")
    "_$s7SwiftUI4ViewPAAE12focusedValueyQrs15WritableKeyPathCyAA13FocusedValuesVqd__SgG_AItlFQOMQ": [(4,3,2,5), (2,2,1,3), (1,1,1,2), (0, "SwiftUI")],
    "_$s7SwiftUI4ViewPAAE12focusedValueyQrs15WritableKeyPathCyAA13FocusedValuesVqd__SgG_qd__tlFQOMQ": [(4,3,2,5), (2,2,1,3), (1,1,1,2), (0, "SwiftUI")],
    # 1-param AppIntents QOMQ: Opaque(2,0,2) -> Anon(1,0,1) -> Ext(1,0,1) -> Mod("AppIntents")
    "_$s10AppIntents0A4EnumPAAE28defaultResolverSpecificationQrvpZQOMQ": [(4,2,0,2), (2,1,0,1), (1,1,0,1), (0, "AppIntents")],
}

checked = 0
for p in [OUT / "libOpenMacGhosttySwiftUI.dylib", OUT / "libOpenMacGhosttyAppIntents.dylib"]:
    data, vm_to_off, read_cstr, text_range = load_macho(p)
    r = subprocess.run(["llvm-nm-19", "-gU", str(p)], text=True, capture_output=True, check=True)
    for line in r.stdout.splitlines():
        parts = line.split()
        if len(parts) < 3 or not parts[2].endswith("QOMQ"): continue
        va, sym = int(parts[0], 16), parts[2]
        exp = EXPECTED[sym]
        cur = va
        for depth, want in enumerate(exp):
            o = vm_to_off(cur)
            fl, par = struct.unpack("<Ii", data[o:o+8])
            kind = fl & 0x1f
            assert kind == want[0], f"{sym} depth {depth}: kind {kind} != {want[0]}"
            if kind == 0:
                mrel = struct.unpack("<i", data[o+8:o+12])[0]
                mname = read_cstr(cur + 8 + mrel)
                assert mname == want[1], f"{sym}: mod {mname!r} != {want[1]!r}"
            else:
                hdr_off = 12 if kind == 1 else 8
                np, nr, nk, ne = struct.unpack("<HHHH", data[o+hdr_off:o+hdr_off+8])
                assert (np, nr, nk) == want[1:], f"{sym} depth {depth}: {(np,nr,nk)} != {want[1:]}"
                if kind == 4:
                    # Verify trailing underlying types
                    uoff = hdr_off + 8 + ((np + 3) & ~3) + nr * 12
                    n_under = fl >> 16
                    u0_va = cur + uoff
                    u0_rel = struct.unpack("<i", data[vm_to_off(u0_va):vm_to_off(u0_va)+4])[0]
                    assert read_cstr(u0_va + u0_rel) == "x", f"{sym}: bad Underlying[0]"
                    if n_under >= 2:
                        u1_va = u0_va + 4
                        u1_rel = struct.unpack("<i", data[vm_to_off(u1_va):vm_to_off(u1_va)+4])[0]
                        mva = u1_va + u1_rel
                        mo = vm_to_off(mva)
                        assert data[mo:mo+2] == b"\xff\x09", f"{sym}: bad Underlying[1] tag"
                        fn_rel = struct.unpack("<i", data[mo+2:mo+6])[0]
                        fn_va = mva + 2 + fn_rel
                        assert text_range[0] <= fn_va < text_range[1], f"{sym}: Underlying[1] fn 0x{fn_va:x} outside __text"
            cur = cur + 4 + par
        print(f"  [PASS] {p.name}: {sym} (4-level Opaque->Anon->Ext->Mod chain verified)")
        checked += 1

assert checked == len(EXPECTED), f"Expected {len(EXPECTED)} QOMQs, checked {checked}"
print(f"\n=== ALL {checked}/{checked} QOMQ CHAINS PASSED ===")
