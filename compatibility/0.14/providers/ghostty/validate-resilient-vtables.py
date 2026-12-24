#!/usr/bin/env python3
"""
Host-side validator for Ghostty resilient vtables & method descriptors across
patched SwiftUI + all Ghostty shim dylibs under parallel-ghostty/out/.
"""
import subprocess, struct, re, sys
from pathlib import Path

OUT = Path("/workspace/openmacos-work/parallel-ghostty/out")
ORIG_SW = Path("/workspace/openmacos-work/overlay-014/payload/SwiftUI")
PATCHED_SW = OUT / "SwiftUI"
GHOSTTY = Path("/workspace/openmacos-work/parallel-ghostty/work/ghostty-x86_64")

def get_exports(path: Path):
    r = subprocess.run(["llvm-objdump-19", "--macho", "--exports-trie", str(path)],
                       text=True, capture_output=True, check=True)
    ex = {}
    for line in r.stdout.splitlines():
        m = re.match(r"^\s*(0x[0-9a-fA-F]+)\s+(\S+)", line)
        if m:
            ex[m.group(2)] = int(m.group(1), 16)
    return ex

def main():
    print("=== 1. Comparing SwiftUI export tries (original vs patched) ===")
    orig_ex = get_exports(ORIG_SW)
    new_ex = get_exports(PATCHED_SW)
    missing = set(orig_ex.keys()) - set(new_ex.keys())
    added = set(new_ex.keys()) - set(orig_ex.keys())
    changed = {k for k in orig_ex if k in new_ex and orig_ex[k] != new_ex[k]}
    print(f"  orig={len(orig_ex)}, patched={len(new_ex)}, missing={len(missing)}, added={len(added)}, changed={len(changed)}")
    assert len(missing) == 0, f"Lost exports: {missing}"
    assert len(changed) == 0, f"Changed exports: {changed}"
    assert added == {"_$s7SwiftUI13NSHostingViewC5coder04rootD0ACyxGSgSo7NSCoderC_xtcfCTq"}, f"Unexpected added: {added}"

    print("\n=== 2. Verifying NSHostingViewCMn vtable bounds in patched SwiftUI ===")
    data = PATCHED_SW.read_bytes()
    ncmds = struct.unpack("<I", data[16:20])[0]
    pos = 32
    segs = []
    for _ in range(ncmds):
        cmd, cmdsize = struct.unpack("<II", data[pos:pos+8])
        if cmd == 0x19:
            vmaddr, vmsize, foff, _ = struct.unpack("<QQQQ", data[pos+24:pos+56])
            segs.append((vmaddr, vmsize, foff))
        pos += cmdsize
    def vm_to_off(va):
        for vmaddr, vmsize, foff in segs:
            if vmaddr <= va < vmaddr + vmsize: return foff + (va - vmaddr)
        return None

    mn_va = new_ex["_$s7SwiftUI13NSHostingViewCMn"]
    mn_off = vm_to_off(mn_va)
    # VTableDescriptorHeader at +0x4c (VTableOffset) and +0x50 (VTableSize); methods start at +0x54
    vtable_off, vtable_size = struct.unpack("<II", data[mn_off+0x4c:mn_off+0x54])
    vtable_start = mn_va + 0x54
    vtable_end = vtable_start + vtable_size * 8
    print(f"  NSHostingViewCMn @ 0x{mn_va:x}: VTableOffset={vtable_off}, VTableSize={vtable_size}, range=[0x{vtable_start:x}, 0x{vtable_end:x})")

    for sym in [
        "_$s7SwiftUI13NSHostingViewC04rootD0ACyxGx_tcfCTq",
        "_$s7SwiftUI13NSHostingViewC5coder04rootD0ACyxGSgSo7NSCoderC_xtcfCTq",
    ]:
        va = new_ex[sym]
        assert vtable_start <= va < vtable_end, f"OUT OF BOUNDS: {sym} @ 0x{va:x}"
        assert (va - vtable_start) % 8 == 0, f"UNALIGNED: {sym} @ 0x{va:x}"
        slot = (va - vtable_start) // 8
        print(f"  [PASS] {sym} -> 0x{va:x} (vtable slot {slot}/{vtable_size}, IN-BOUNDS)")

    assert new_ex["_$s7SwiftUI13NSHostingViewC04rootD0ACyxGx_tcfCTq"] != new_ex["_$s7SwiftUI13NSHostingViewC5coder04rootD0ACyxGSgSo7NSCoderC_xtcfCTq"], "Slot collision!"

    print("\n=== 3. Checking all Ghostty shim dylibs in parallel-ghostty/out/ for stray class Tq exports ===")
    for p in sorted(OUT.iterdir()):
        if not p.is_file() or p.name in ("SwiftUI", "login", "ghostty-tab-window-fixture"):
            continue
        r = subprocess.run(["llvm-nm-19", "-gU", str(p)], text=True, capture_output=True)
        if r.returncode != 0:
            continue
        tqs = [l for l in r.stdout.splitlines() if l.endswith("Tq")]
        class_tqs = [l for l in tqs if re.search(r"C[0-9]+[a-zA-Z_]", l) and not re.search(r"P[0-9A-Za-z_]+Tq$", l)]
        assert len(class_tqs) == 0, f"Stray class Tq in {p.name}: {class_tqs}"
        print(f"  [PASS] {p.name}: 0 stray class Tq exports (protocol Tq={len(tqs)})")

    print("\n=== ALL RESILIENT VTABLE CHECKS PASSED ===")

if __name__ == "__main__":
    main()
