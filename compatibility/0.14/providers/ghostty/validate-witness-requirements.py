#!/usr/bin/env python3
"""Validate every ProtocolDescriptor (Mp) and its trailing TargetProtocolRequirement (Tq/Tl/Tb) bounds."""
import subprocess, struct
from pathlib import Path

OUT = Path("/workspace/openmacos-work/parallel-ghostty/out")

CHECKS = [
    (OUT / "libOpenMacGhosttySwiftUI.dylib", "_$s7SwiftUI12DropDelegateMp", [
        "_$s7SwiftUI12DropDelegateP07performC04infoSbAA0C4InfoV_tFTq",
        "_$s7SwiftUI12DropDelegateP08validateC04infoSbAA0C4InfoV_tFTq",
        "_$s7SwiftUI12DropDelegateP10dropExited4infoyAA0C4InfoV_tFTq",
        "_$s7SwiftUI12DropDelegateP11dropEntered4infoyAA0C4InfoV_tFTq",
        "_$s7SwiftUI12DropDelegateP11dropUpdated4infoAA0C8ProposalVSgAA0C4InfoV_tFTq",
    ]),
    (OUT / "libOpenMacGhosttySwiftUI.dylib", "_$s7SwiftUI15FocusedValueKeyMp", [
        "_$s5Value7SwiftUI07FocusedA3KeyPTl",
    ]),
    (OUT / "libOpenMacGhosttyAppIntents.dylib", "_$s10AppIntents26StaticDisplayRepresentableMp", [
        "_$s10AppIntents26StaticDisplayRepresentablePAA04CasedE0Tb",
        "_$s10AppIntents26StaticDisplayRepresentablePAA04TypedE0Tb",
    ]),
    (OUT / "CoreTransferable", "_$s16CoreTransferable0B0Mp", [
        "_$s14Representation16CoreTransferable0C0PTl",
        "_$s16CoreTransferable0B0P22transferRepresentation0D0QzvgZTq",
    ]),
]

for p, mp_sym, req_syms in CHECKS:
    data = p.read_bytes()
    ncmds = struct.unpack("<I", data[16:20])[0]
    pos = 32
    segs = []
    for _ in range(ncmds):
        cmd, cmdsize = struct.unpack("<II", data[pos:pos+8])
        if cmd == 0x19:
            vmaddr, vmsize, foff, _ = struct.unpack("<QQQQ", data[pos+24:pos+56])
            segs.append((vmaddr, vmsize, foff))
        pos += cmdsize
    def vm_to_off(a):
        for vmaddr, vmsize, foff in segs:
            if vmaddr <= a < vmaddr + vmsize: return foff + (a - vmaddr)
        return None
    r = subprocess.run(["llvm-nm-19", "-gU", str(p)], text=True, capture_output=True, check=True)
    syms = {l.split()[2]: int(l.split()[0], 16) for l in r.stdout.splitlines() if len(l.split()) >= 3 and len(l.split()[0]) == 16}

    mp_va = syms[mp_sym]
    o = vm_to_off(mp_va)
    flags, par, name_rel, n_sig, n_reqs, assoc_rel = struct.unpack("<IiiIIi", data[o:o+24])
    assert (flags & 0x1f) == 3, f"{mp_sym}: bad kind {flags & 0x1f}"
    assert n_reqs == len(req_syms), f"{mp_sym}: NumRequirements {n_reqs} != {len(req_syms)}"
    req_start = mp_va + 24 + n_sig * 12
    req_end = req_start + n_reqs * 8
    seen_slots = set()
    print(f"  [PASS] {p.name}: {mp_sym} @ 0x{mp_va:x} reqs=[0x{req_start:x}, 0x{req_end:x}) (count={n_reqs})")
    for rsym in req_syms:
        rva = syms[rsym]
        assert req_start <= rva < req_end, f"OUT OF BOUNDS: {rsym} @ 0x{rva:x} not in [0x{req_start:x}, 0x{req_end:x})"
        assert (rva - req_start) % 8 == 0, f"UNALIGNED: {rsym} @ 0x{rva:x}"
        slot = (rva - req_start) // 8
        assert slot not in seen_slots, f"SLOT COLLISION: {rsym} slot {slot}"
        seen_slots.add(slot)
        print(f"    [PASS] slot {slot}/{n_reqs} @ 0x{rva:x}: {rsym}")

print("\n=== ALL PROTOCOL WITNESS REQUIREMENT BOUNDS CHECKS PASSED ===")
