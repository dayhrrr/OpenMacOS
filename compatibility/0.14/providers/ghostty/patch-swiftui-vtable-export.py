#!/usr/bin/env python3
"""
Patch overlay-014/payload/SwiftUI's LC_DYLD_INFO_ONLY export trie to export
_$s7SwiftUI13NSHostingViewC5coder04rootD0ACyxGSgSo7NSCoderC_xtcfCTq
at 0x123f68 (slot 53 of NSHostingViewCMn's vtable [0x123dc0, 0x123f88),
aliasing PureDarwin's internal _snapshotPNG debug slot).

Why:
  Ghostty's NonDraggableHostingView & ClickThroughHostingView subclass
  SwiftUI.NSHostingView<Content> and weak-import
  NSHostingView.init(coder:rootView:)Tq. Because PureDarwin's SwiftUI did not
  export that Tq, dyld fell through LC_REEXPORT_DYLIB to libOMW_SwiftUI.dylib
  at 0x0000e368 (outside NSHostingViewCMn's vtable), causing Swift's
  initClassVTable to SIGTRAP (exit 5):
    resilient vtable at 0x110a23fe0 contains out-of-bounds method descriptor 0x114f20368

  Exporting the Tq directly from SwiftUI's own export trie (which dyld checks
  before LC_REEXPORT_DYLIB) resolves both Ghostty and Word to an in-bounds
  NSHostingViewCMn vtable slot with zero risk to Word or SwiftUI layout.
"""
import struct, sys, hashlib
from pathlib import Path

SRC = Path(sys.argv[1]) if len(sys.argv) > 1 else Path("/workspace/openmacos-work/overlay-014/payload/SwiftUI")
DST = Path(sys.argv[2]) if len(sys.argv) > 2 else Path("/workspace/openmacos-work/parallel-ghostty/out/SwiftUI")

TARGET_SYM = "_$s7SwiftUI13NSHostingViewC5coder04rootD0ACyxGSgSo7NSCoderC_xtcfCTq"
TARGET_ADDR = 0x123F68  # slot 53 of NSHostingViewCMn vtable [0x123dc0, 0x123f88)

def read_uleb(buf: bytes, pos: int):
    val = 0
    shift = 0
    while True:
        b = buf[pos]
        pos += 1
        val |= (b & 0x7F) << shift
        if (b & 0x80) == 0:
            break
        shift += 7
    return val, pos

def write_uleb(val: int) -> bytes:
    out = bytearray()
    while True:
        b = val & 0x7F
        val >>= 7
        if val:
            out.append(b | 0x80)
        else:
            out.append(b)
            break
    return bytes(out)

def parse_trie(buf: bytes):
    """Parse Mach-O export trie into dict[name -> raw_terminal_bytes]."""
    exports = {}
    def walk(off: int, prefix: str):
        term_len, p = read_uleb(buf, off)
        if term_len > 0:
            exports[prefix] = buf[p:p + term_len]
            p += term_len
        nchildren = buf[p]
        p += 1
        for _ in range(nchildren):
            end = buf.index(0, p)
            edge = buf[p:end].decode("utf-8")
            p = end + 1
            child_off, p = read_uleb(buf, p)
            walk(child_off, prefix + edge)
    if len(buf) > 0:
        walk(0, "")
    return exports

class Node:
    __slots__ = ("term", "children", "offset")
    def __init__(self):
        self.term = b""
        self.children = {}  # edge_str -> Node
        self.offset = 0

def build_trie(exports: dict) -> bytes:
    root = Node()
    for name, term in exports.items():
        cur = root
        rem = name
        while rem:
            matched = None
            for edge, child in cur.children.items():
                # longest common prefix
                l = 0
                m = min(len(edge), len(rem))
                while l < m and edge[l] == rem[l]:
                    l += 1
                if l > 0:
                    matched = (edge, child, l)
                    break
            if matched is None:
                n = Node()
                n.term = term
                cur.children[rem] = n
                rem = ""
            else:
                edge, child, l = matched
                if l == len(edge):
                    cur = child
                    rem = rem[l:]
                    if not rem:
                        cur.term = term
                else:
                    # split edge
                    mid = Node()
                    del cur.children[edge]
                    cur.children[edge[:l]] = mid
                    mid.children[edge[l:]] = child
                    rem = rem[l:]
                    if not rem:
                        mid.term = term
                    else:
                        n = Node()
                        n.term = term
                        mid.children[rem] = n
                        rem = ""

    # Flatten nodes in BFS/DFS order (root first)
    nodes = []
    def collect(n: Node):
        nodes.append(n)
        for edge in sorted(n.children.keys()):
            collect(n.children[edge])
    collect(root)

    # Iteratively compute exact offsets until convergence
    for n in nodes:
        n.offset = 0
    for _ in range(32):
        changed = False
        cur_off = 0
        for n in nodes:
            if n.offset != cur_off:
                n.offset = cur_off
                changed = True
            size = len(write_uleb(len(n.term))) + len(n.term) + 1
            for edge in sorted(n.children.keys()):
                size += len(edge.encode("utf-8")) + 1 + len(write_uleb(n.children[edge].offset))
            cur_off += size
        if not changed:
            break
    else:
        raise RuntimeError("Trie offset layout did not converge")

    out = bytearray()
    for n in nodes:
        assert len(out) == n.offset
        out += write_uleb(len(n.term))
        out += n.term
        edges = sorted(n.children.keys())
        out.append(len(edges))
        for edge in edges:
            out += edge.encode("utf-8") + b"\x00"
            out += write_uleb(n.children[edge].offset)
    # 8-byte align
    while len(out) % 8 != 0:
        out.append(0)
    return bytes(out)

def main():
    data = bytearray(SRC.read_bytes())
    magic, _, _, _, ncmds, sizeofcmds, _, _ = struct.unpack("<IIIIIIII", data[:32])
    assert magic == 0xFEEDFACF, f"Not 64-bit Mach-O: 0x{magic:x}"

    pos = 32
    linkedit_pos = None
    dyld_info_pos = None
    dylib_ord = 0
    ghostty_sw_ord = None
    for _ in range(ncmds):
        cmd, cmdsize = struct.unpack("<II", data[pos:pos+8])
        if cmd in (0x0C, 0x80000018, 0x8000001F, 0x80000023):  # dylib load cmds
            dylib_ord += 1
            noff = struct.unpack("<I", data[pos+8:pos+12])[0]
            dname = data[pos+noff:data.index(0, pos+noff)].decode("utf-8")
            if "libOpenMacGhosttySwiftUI.dylib" in dname:
                ghostty_sw_ord = dylib_ord
        elif cmd == 0x19:  # LC_SEGMENT_64
            segname = data[pos+8:pos+24].rstrip(b"\x00").decode("latin1")
            if segname == "__LINKEDIT":
                linkedit_pos = pos
        elif cmd in (0x22, 0x80000022):  # LC_DYLD_INFO / LC_DYLD_INFO_ONLY
            dyld_info_pos = pos
        elif cmd == 0x1D:  # LC_CODE_SIGNATURE
            raise RuntimeError("Unexpected LC_CODE_SIGNATURE; handle re-signing")
        pos += cmdsize
    assert ghostty_sw_ord is not None, "libOpenMacGhosttySwiftUI.dylib LC_REEXPORT_DYLIB not found in SwiftUI"

    assert linkedit_pos is not None and dyld_info_pos is not None

    # Read LC_DYLD_INFO_ONLY: export_off @ +40, export_size @ +44
    export_off, export_size = struct.unpack("<II", data[dyld_info_pos+40:dyld_info_pos+48])
    orig_trie = bytes(data[export_off:export_off+export_size])
    exports = parse_trie(orig_trie)
    orig_count = len(exports)
    print(f"Parsed {orig_count} original exports from {SRC} (trie {export_size} bytes @ {export_off})")

    # 1. Ensure NSHostingView.init(coder:rootView:)Tq points in-bounds at 0x123f68
    exports[TARGET_SYM] = write_uleb(0) + write_uleb(TARGET_ADDR)
    # 2. Re-export EnvironmentObject.init() and @frozen-ABI Gradient/LinearGradient inits -> libOpenMacGhosttySwiftUI.dylib
    REEXPORTS = [
        "_$s7SwiftUI17EnvironmentObjectVACyxGycfC",
        "_$s7SwiftUI8GradientV6colorsACSayAA5ColorVG_tcfC",
        "_$s7SwiftUI14LinearGradientV8gradient10startPoint03endG0AcA0D0V_AA04UnitG0VAJtcfC",
        "_$s7SwiftUI14EventModifiersV8rawValueACSi_tcfC",
        "_$s7SwiftUI14EventModifiersV8rawValueSivg",
        "_$s7SwiftUI14EventModifiersV5shiftACvgZ",
        "_$s7SwiftUI14EventModifiersV7controlACvgZ",
        "_$s7SwiftUI14EventModifiersV6optionACvgZ",
        "_$s7SwiftUI14EventModifiersV7commandACvgZ",
        "_$s7SwiftUI16KeyboardShortcutV9modifiersAA14EventModifiersVvg",
        "_$s7SwiftUI16KeyboardShortcutV_9modifiersAcA13KeyEquivalentV_AA14EventModifiersVtcfC",
    ]
    for rsym in REEXPORTS:
        assert rsym in exports, f"{rsym} not found in SwiftUI!"
        exports[rsym] = write_uleb(0x08) + write_uleb(ghostty_sw_ord) + b"\x00"

    new_trie = build_trie(exports)
    # Round-trip sanity check
    check = parse_trie(new_trie)
    assert check[TARGET_SYM] == write_uleb(0) + write_uleb(TARGET_ADDR)
    for rsym in REEXPORTS:
        assert check[rsym] == write_uleb(0x08) + write_uleb(ghostty_sw_ord) + b"\x00"

    # Append new_trie at end of file (8-byte aligned)
    while len(data) % 8 != 0:
        data.append(0)
    new_export_off = len(data)
    data += new_trie
    new_export_size = len(new_trie)

    # Update LC_DYLD_INFO_ONLY export_off & export_size
    struct.pack_into("<II", data, dyld_info_pos+40, new_export_off, new_export_size)

    # Update __LINKEDIT filesize and page-aligned vmsize
    le_vmaddr, le_vmsize, le_fileoff, le_filesize = struct.unpack("<QQQQ", data[linkedit_pos+24:linkedit_pos+56])
    new_le_filesize = len(data) - le_fileoff
    new_le_vmsize = ((new_le_filesize + 0xFFF) // 0x1000) * 0x1000
    struct.pack_into("<QQQQ", data, linkedit_pos+24, le_vmaddr, new_le_vmsize, le_fileoff, new_le_filesize)

    DST.parent.mkdir(parents=True, exist_ok=True)
    DST.write_bytes(bytes(data))
    sha = hashlib.sha256(bytes(data)).hexdigest()
    print(f"Wrote patched SwiftUI -> {DST} ({len(data)} bytes, sha256={sha})")
    print(f"  Added export: {TARGET_SYM} -> 0x{TARGET_ADDR:x}")
    print(f"  New export trie: {new_export_size} bytes @ {new_export_off} (exports={len(check)})")
    print(f"  __LINKEDIT: filesize {le_filesize} -> {new_le_filesize}, vmsize 0x{le_vmsize:x} -> 0x{new_le_vmsize:x}")

if __name__ == "__main__":
    main()
