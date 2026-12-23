#!/usr/bin/env python3
"""Fast, accurate transitive Mach-O x86_64 dependency, export/re-export, bind/fixup,
and ObjC class verifier for OpenMacOS overlays.

Handles:
- Thin x86_64 and Fat/Universal Mach-O binaries (32-bit and 64-bit fat headers)
- @executable_path (per-executable, including nested Helper .apps), @loader_path, and transitive @rpath chains
- LC_LOAD_DYLIB, LC_LOAD_WEAK_DYLIB, LC_REEXPORT_DYLIB, LC_LAZY_LOAD_DYLIB, LC_LOAD_UPWARD_DYLIB
- Export trie (LC_DYLD_EXPORTS_TRIE & LC_DYLD_INFO[_ONLY]) including per-symbol re-exports
- Chained fixups (LC_DYLD_CHAINED_FIXUPS) + classic dyld_info bind/lazy_bind/weak_bind + LC_SYMTAB fallback
- Transitive LC_REEXPORT_DYLIB symbol resolution
- Multiple overlay directories (manifest.json or manifest-fragment.json) on top of an SDK root
- Optional --ext4 root image fallback (via debugfs, read-only) when SDK is a partial extract
- Priority-sorted blocker report (text + optional JSON)
"""

from __future__ import annotations

import argparse
from collections import defaultdict, deque
from dataclasses import dataclass, field
import json
from pathlib import Path, PurePosixPath
import shutil
import struct
import subprocess
import sys
import tempfile
from typing import Dict, List, Optional, Set, Tuple

# Mach-O constants
FAT_MAGIC = 0xCAFEBABE
FAT_MAGIC_64 = 0xCAFEBABF
MH_MAGIC_64 = 0xFEEDFACF
CPU_TYPE_X86_64 = 0x01000007

LC_SYMTAB = 0x02
LC_LOAD_DYLIB = 0x0C
LC_ID_DYLIB = 0x0D
LC_LOAD_WEAK_DYLIB = 0x80000018
LC_RPATH = 0x8000001C
LC_REEXPORT_DYLIB = 0x8000001F
LC_LAZY_LOAD_DYLIB = 0x20
LC_DYLD_INFO = 0x22
LC_DYLD_INFO_ONLY = 0x80000022
LC_LOAD_UPWARD_DYLIB = 0x80000023
LC_DYLD_EXPORTS_TRIE = 0x80000033
LC_DYLD_CHAINED_FIXUPS = 0x80000034

DYLIB_DEP_CMDS = {
    LC_LOAD_DYLIB: "strong",
    LC_LOAD_WEAK_DYLIB: "weak",
    LC_REEXPORT_DYLIB: "reexport",
    LC_LAZY_LOAD_DYLIB: "lazy",
    LC_LOAD_UPWARD_DYLIB: "upward",
}

# Export trie flags
EXPORT_SYMBOL_FLAGS_REEXPORT = 0x08

# Classic bind opcodes
BIND_OPCODE_MASK = 0xF0
BIND_IMMEDIATE_MASK = 0x0F
BIND_OPCODE_DONE = 0x00
BIND_OPCODE_SET_DYLIB_ORDINAL_IMM = 0x10
BIND_OPCODE_SET_DYLIB_ORDINAL_ULEB = 0x20
BIND_OPCODE_SET_DYLIB_SPECIAL_IMM = 0x30
BIND_OPCODE_SET_SYMBOL_TRAILING_FLAGS_IMM = 0x40
BIND_OPCODE_SET_TYPE_IMM = 0x50
BIND_OPCODE_SET_ADDEND_SLEB = 0x60
BIND_OPCODE_SET_SEGMENT_AND_OFFSET_ULEB = 0x70
BIND_OPCODE_ADD_ADDR_ULEB = 0x80
BIND_OPCODE_DO_BIND = 0x90
BIND_OPCODE_DO_BIND_ADD_ADDR_ULEB = 0xA0
BIND_OPCODE_DO_BIND_ADD_ADDR_IMM_SCALED = 0xB0
BIND_OPCODE_DO_BIND_ULEB_TIMES_SKIPPING_ULEB = 0xC0
BIND_OPCODE_THREADED = 0xD0
BIND_SUBOPCODE_THREADED_SET_BIND_ORDINAL_TABLE_SIZE_ULEB = 0x00
BIND_SUBOPCODE_THREADED_APPLY = 0x01
BIND_SYMBOL_FLAGS_WEAK_IMPORT = 0x01

# Chained fixups import formats
DYLD_CHAINED_IMPORT = 1
DYLD_CHAINED_IMPORT_ADDEND = 2
DYLD_CHAINED_IMPORT_ADDEND64 = 3

# Symtab flags
N_STAB = 0xE0
N_TYPE = 0x0E
N_UNDF = 0x00
N_EXT = 0x01
N_WEAK_REF = 0x0040


def read_uleb128(data: bytes, pos: int, end: int) -> Tuple[int, int]:
    result = 0
    shift = 0
    while pos < end:
        b = data[pos]
        pos += 1
        result |= (b & 0x7F) << shift
        if (b & 0x80) == 0:
            break
        shift += 7
    return result, pos


def read_sleb128(data: bytes, pos: int, end: int) -> Tuple[int, int]:
    result = 0
    shift = 0
    b = 0
    while pos < end:
        b = data[pos]
        pos += 1
        result |= (b & 0x7F) << shift
        shift += 7
        if (b & 0x80) == 0:
            break
    if (b & 0x40) != 0:
        result |= -(1 << shift)
    return result, pos


def read_cstring(data: bytes, pos: int, end: int) -> Tuple[str, int]:
    nul = data.find(b"\x00", pos, end)
    if nul == -1:
        return data[pos:end].decode("utf-8", errors="replace"), end
    return data[pos:nul].decode("utf-8", errors="replace"), nul + 1


def extract_x86_64_slice(data: bytes) -> Optional[Tuple[int, int]]:
    if len(data) < 32:
        return None
    magic_be = struct.unpack_from(">I", data, 0)[0]
    magic_le = struct.unpack_from("<I", data, 0)[0]
    if magic_le == MH_MAGIC_64:
        cputype = struct.unpack_from("<I", data, 4)[0]
        if cputype == CPU_TYPE_X86_64:
            return (0, len(data))
        return None
    if magic_be == FAT_MAGIC:
        nfat = struct.unpack_from(">I", data, 4)[0]
        off = 8
        for _ in range(nfat):
            if off + 20 > len(data):
                break
            cputype, _cpusub, foff, fsize, _align = struct.unpack_from(">IIIII", data, off)
            off += 20
            if cputype == CPU_TYPE_X86_64:
                return (foff, fsize)
        return None
    if magic_be == FAT_MAGIC_64:
        nfat = struct.unpack_from(">I", data, 4)[0]
        off = 8
        for _ in range(nfat):
            if off + 32 > len(data):
                break
            cputype, _cpusub, foff, fsize, _align, _res = struct.unpack_from(">IIQQII", data, off)
            off += 32
            if cputype == CPU_TYPE_X86_64:
                return (foff, fsize)
        return None
    return None


@dataclass
class DylibDep:
    path: str
    kind: str  # strong | weak | reexport | lazy | upward
    ordinal: int  # 1-based


@dataclass
class SymbolImport:
    symbol: str
    ordinal: int  # 1-based, 0=self, -1=main, -2=flat, -3=weak_lookup
    weak: bool


@dataclass
class MachOInfo:
    file_path: Path
    install_name: Optional[str] = None
    deps: List[DylibDep] = field(default_factory=list)
    rpaths: List[str] = field(default_factory=list)
    exports: Set[str] = field(default_factory=set)
    reexported_symbols: Dict[str, Tuple[int, str]] = field(default_factory=dict)
    imports: List[SymbolImport] = field(default_factory=list)
    has_x86_64: bool = True
    error: Optional[str] = None


def parse_export_trie(
    data: bytes, base: int, trie_off: int, trie_size: int
) -> Tuple[Set[str], Dict[str, Tuple[int, str]]]:
    exports: Set[str] = set()
    reexports: Dict[str, Tuple[int, str]] = {}
    if trie_off == 0 or trie_size == 0 or base + trie_off + trie_size > len(data):
        return exports, reexports
    start = base + trie_off
    end = start + trie_size

    stack: List[Tuple[int, str]] = [(start, "")]
    visited: Set[int] = set()
    while stack:
        node_pos, prefix = stack.pop()
        if node_pos < start or node_pos >= end or node_pos in visited:
            continue
        visited.add(node_pos)
        term_size, pos = read_uleb128(data, node_pos, end)
        children_pos = pos + term_size
        if term_size > 0 and children_pos <= end:
            flags, fpos = read_uleb128(data, pos, children_pos)
            if flags & EXPORT_SYMBOL_FLAGS_REEXPORT:
                ordinal, fpos = read_uleb128(data, fpos, children_pos)
                imp_name, _ = read_cstring(data, fpos, children_pos)
                reexports[prefix] = (ordinal, imp_name if imp_name else prefix)
            else:
                exports.add(prefix)
        if children_pos >= end:
            continue
        child_count = data[children_pos]
        cpos = children_pos + 1
        for _ in range(child_count):
            if cpos >= end:
                break
            edge, cpos = read_cstring(data, cpos, end)
            child_off, cpos = read_uleb128(data, cpos, end)
            stack.append((start + child_off, prefix + edge))
    return exports, reexports


def parse_bind_opcodes(
    data: bytes, base: int, off: int, size: int, force_weak: bool = False
) -> List[SymbolImport]:
    if off == 0 or size == 0 or base + off + size > len(data):
        return []
    pos = base + off
    end = pos + size
    ordinal = 0
    sym = ""
    sym_flags = 0
    seen: Dict[Tuple[int, str], bool] = {}

    def record():
        if not sym:
            return
        is_weak = force_weak or bool(sym_flags & BIND_SYMBOL_FLAGS_WEAK_IMPORT)
        key = (ordinal, sym)
        if key not in seen:
            seen[key] = is_weak
        else:
            seen[key] = seen[key] and is_weak

    while pos < end:
        byte = data[pos]
        pos += 1
        op = byte & BIND_OPCODE_MASK
        imm = byte & BIND_IMMEDIATE_MASK
        if op == BIND_OPCODE_DONE:
            continue
        elif op == BIND_OPCODE_SET_DYLIB_ORDINAL_IMM:
            ordinal = imm
        elif op == BIND_OPCODE_SET_DYLIB_ORDINAL_ULEB:
            ordinal, pos = read_uleb128(data, pos, end)
        elif op == BIND_OPCODE_SET_DYLIB_SPECIAL_IMM:
            ordinal = 0 if imm == 0 else (imm | -16)
        elif op == BIND_OPCODE_SET_SYMBOL_TRAILING_FLAGS_IMM:
            sym_flags = imm
            sym, pos = read_cstring(data, pos, end)
        elif op == BIND_OPCODE_SET_TYPE_IMM:
            pass
        elif op == BIND_OPCODE_SET_ADDEND_SLEB:
            _, pos = read_sleb128(data, pos, end)
        elif op == BIND_OPCODE_SET_SEGMENT_AND_OFFSET_ULEB:
            _, pos = read_uleb128(data, pos, end)
        elif op == BIND_OPCODE_ADD_ADDR_ULEB:
            _, pos = read_uleb128(data, pos, end)
        elif op == BIND_OPCODE_DO_BIND:
            record()
        elif op == BIND_OPCODE_DO_BIND_ADD_ADDR_ULEB:
            record()
            _, pos = read_uleb128(data, pos, end)
        elif op == BIND_OPCODE_DO_BIND_ADD_ADDR_IMM_SCALED:
            record()
        elif op == BIND_OPCODE_DO_BIND_ULEB_TIMES_SKIPPING_ULEB:
            record()
            _, pos = read_uleb128(data, pos, end)
            _, pos = read_uleb128(data, pos, end)
        elif op == BIND_OPCODE_THREADED:
            if imm == BIND_SUBOPCODE_THREADED_SET_BIND_ORDINAL_TABLE_SIZE_ULEB:
                _, pos = read_uleb128(data, pos, end)
            elif imm == BIND_SUBOPCODE_THREADED_APPLY:
                pass

    return [SymbolImport(symbol=s, ordinal=o, weak=w) for (o, s), w in seen.items()]


def parse_chained_fixups(data: bytes, base: int, off: int, size: int) -> List[SymbolImport]:
    if off == 0 or size < 28 or base + off + size > len(data):
        return []
    start = base + off
    end = start + size
    (
        _fixups_ver,
        _starts_off,
        imports_off,
        symbols_off,
        imports_count,
        imports_format,
        symbols_format,
    ) = struct.unpack_from("<7I", data, start)
    if symbols_format != 0:
        return []
    imp_pos = start + imports_off
    sym_base = start + symbols_off
    seen: Dict[Tuple[int, str], bool] = {}

    for _ in range(imports_count):
        if imports_format == DYLD_CHAINED_IMPORT:
            if imp_pos + 4 > end:
                break
            val = struct.unpack_from("<I", data, imp_pos)[0]
            imp_pos += 4
            lib_ord = val & 0xFF
            if lib_ord >= 0xF0:
                lib_ord -= 256
            weak = bool((val >> 8) & 1)
            name_off = (val >> 9) & 0x7FFFFF
        elif imports_format == DYLD_CHAINED_IMPORT_ADDEND:
            if imp_pos + 8 > end:
                break
            val, _addend = struct.unpack_from("<Ii", data, imp_pos)
            imp_pos += 8
            lib_ord = val & 0xFF
            if lib_ord >= 0xF0:
                lib_ord -= 256
            weak = bool((val >> 8) & 1)
            name_off = (val >> 9) & 0x7FFFFF
        elif imports_format == DYLD_CHAINED_IMPORT_ADDEND64:
            if imp_pos + 16 > end:
                break
            val, _addend = struct.unpack_from("<Qq", data, imp_pos)
            imp_pos += 16
            lib_ord = val & 0xFFFF
            if lib_ord >= 0xFFF0:
                lib_ord -= 65536
            weak = bool((val >> 16) & 1)
            name_off = (val >> 17) & 0xFFFFFFFF
        else:
            break

        if sym_base + name_off < end:
            sym, _ = read_cstring(data, sym_base + name_off, end)
            key = (lib_ord, sym)
            seen[key] = weak if key not in seen else (seen[key] and weak)

    return [SymbolImport(symbol=s, ordinal=o, weak=w) for (o, s), w in seen.items()]


def parse_symtab(
    data: bytes, base: int, symoff: int, nsyms: int, stroff: int, strsize: int
) -> Tuple[Set[str], List[SymbolImport]]:
    exports: Set[str] = set()
    imports: List[SymbolImport] = []
    if symoff == 0 or nsyms == 0:
        return exports, imports
    s_start = base + symoff
    str_start = base + stroff
    str_end = min(len(data), str_start + strsize)
    if s_start + nsyms * 16 > len(data):
        return exports, imports

    for i in range(nsyms):
        n_strx, n_type, _n_sect, n_desc, _n_value = struct.unpack_from("<IBBHQ", data, s_start + i * 16)
        if n_type & N_STAB:
            continue
        if not (n_type & N_EXT):
            continue
        if n_strx >= strsize:
            continue
        name, _ = read_cstring(data, str_start + n_strx, str_end)
        if not name:
            continue
        sym_type = n_type & N_TYPE
        if sym_type == N_UNDF:
            lib_ord = (n_desc >> 8) & 0xFF
            if lib_ord == 0xFE:
                lib_ord = -2
            elif lib_ord == 0xFF:
                lib_ord = -1
            elif lib_ord == 0xFD:
                lib_ord = -3
            weak = bool(n_desc & N_WEAK_REF)
            imports.append(SymbolImport(symbol=name, ordinal=lib_ord, weak=weak))
        else:
            exports.add(name)
    return exports, imports


def parse_macho(path: Path) -> MachOInfo:
    info = MachOInfo(file_path=path)
    try:
        data = path.read_bytes()
    except OSError as e:
        info.has_x86_64 = False
        info.error = str(e)
        return info

    sl = extract_x86_64_slice(data)
    if sl is None:
        info.has_x86_64 = False
        info.error = "not an x86_64 Mach-O"
        return info
    base, _size = sl
    if base + 32 > len(data):
        info.has_x86_64 = False
        info.error = "truncated Mach-O header"
        return info

    magic, _cputype, _cpusub, _filetype, ncmds, sizeofcmds, _flags, _res = struct.unpack_from(
        "<8I", data, base
    )
    if magic != MH_MAGIC_64:
        info.has_x86_64 = False
        info.error = "bad magic"
        return info

    cursor = base + 32
    end_cmds = min(len(data), cursor + sizeofcmds)
    ordinal = 0

    export_trie_loc: Optional[Tuple[int, int]] = None
    chained_fixups_loc: Optional[Tuple[int, int]] = None
    dyld_info_locs: Optional[Tuple[int, int, int, int, int, int, int, int]] = None
    symtab_loc: Optional[Tuple[int, int, int, int]] = None

    for _ in range(ncmds):
        if cursor + 8 > end_cmds:
            break
        cmd, cmdsize = struct.unpack_from("<2I", data, cursor)
        if cmdsize < 8 or cursor + cmdsize > end_cmds:
            break

        if cmd == LC_ID_DYLIB and cmdsize >= 24:
            str_off = struct.unpack_from("<I", data, cursor + 8)[0]
            name, _ = read_cstring(data, cursor + str_off, cursor + cmdsize)
            info.install_name = name
        elif cmd in DYLIB_DEP_CMDS and cmdsize >= 24:
            ordinal += 1
            str_off = struct.unpack_from("<I", data, cursor + 8)[0]
            name, _ = read_cstring(data, cursor + str_off, cursor + cmdsize)
            info.deps.append(DylibDep(path=name, kind=DYLIB_DEP_CMDS[cmd], ordinal=ordinal))
        elif cmd == LC_RPATH and cmdsize >= 12:
            str_off = struct.unpack_from("<I", data, cursor + 8)[0]
            rp, _ = read_cstring(data, cursor + str_off, cursor + cmdsize)
            info.rpaths.append(rp)
        elif cmd == LC_DYLD_EXPORTS_TRIE and cmdsize >= 16:
            dataoff, datasize = struct.unpack_from("<2I", data, cursor + 8)
            export_trie_loc = (dataoff, datasize)
        elif cmd == LC_DYLD_CHAINED_FIXUPS and cmdsize >= 16:
            dataoff, datasize = struct.unpack_from("<2I", data, cursor + 8)
            chained_fixups_loc = (dataoff, datasize)
        elif cmd in (LC_DYLD_INFO, LC_DYLD_INFO_ONLY) and cmdsize >= 48:
            (
                _rebase_off,
                _rebase_sz,
                bind_off,
                bind_sz,
                weak_off,
                weak_sz,
                lazy_off,
                lazy_sz,
                exp_off,
                exp_sz,
            ) = struct.unpack_from("<10I", data, cursor + 8)
            dyld_info_locs = (bind_off, bind_sz, weak_off, weak_sz, lazy_off, lazy_sz, exp_off, exp_sz)
        elif cmd == LC_SYMTAB and cmdsize >= 24:
            symoff, nsyms, stroff, strsize = struct.unpack_from("<4I", data, cursor + 8)
            symtab_loc = (symoff, nsyms, stroff, strsize)

        cursor += cmdsize

    if export_trie_loc is not None:
        info.exports, info.reexported_symbols = parse_export_trie(
            data, base, export_trie_loc[0], export_trie_loc[1]
        )
    elif dyld_info_locs is not None and dyld_info_locs[7] > 0:
        info.exports, info.reexported_symbols = parse_export_trie(
            data, base, dyld_info_locs[6], dyld_info_locs[7]
        )

    if chained_fixups_loc is not None:
        info.imports = parse_chained_fixups(
            data, base, chained_fixups_loc[0], chained_fixups_loc[1]
        )
    elif dyld_info_locs is not None:
        b_off, b_sz, w_off, w_sz, l_off, l_sz, _, _ = dyld_info_locs
        merged: Dict[Tuple[int, str], bool] = {}
        for imps in (
            parse_bind_opcodes(data, base, b_off, b_sz, force_weak=False),
            parse_bind_opcodes(data, base, l_off, l_sz, force_weak=False),
            parse_bind_opcodes(data, base, w_off, w_sz, force_weak=True),
        ):
            for imp in imps:
                k = (imp.ordinal, imp.symbol)
                merged[k] = imp.weak if k not in merged else (merged[k] and imp.weak)
        info.imports = [SymbolImport(symbol=s, ordinal=o, weak=w) for (o, s), w in merged.items()]

    if symtab_loc is not None and ((not info.exports and not info.reexported_symbols) or not info.imports):
        st_exp, st_imp = parse_symtab(data, base, *symtab_loc)
        if not info.exports and not info.reexported_symbols:
            info.exports = st_exp
        if not info.imports and st_imp:
            info.imports = st_imp

    return info


class OverlayResolver:
    def __init__(
        self,
        sdk_root: Path,
        overlays: List[Path],
        ext4_image: Optional[Path] = None,
        debugfs_bin: str = "/usr/sbin/debugfs",
    ):
        self.sdk_root = sdk_root.resolve()
        self.overlay_map: Dict[str, Path] = {}
        self.macho_cache: Dict[Path, MachOInfo] = {}
        self.export_closure_cache: Dict[Path, Set[str]] = {}
        self.ext4_image = ext4_image.resolve() if ext4_image else None
        self.debugfs_bin = debugfs_bin if Path(debugfs_bin).is_file() else (shutil.which("debugfs") or "")
        self._ext4_cache_dir: Optional[tempfile.TemporaryDirectory] = None
        self._ext4_miss: Set[str] = set()
        self._ext4_hit: Dict[str, Path] = {}

        for ov in overlays:
            ov = ov.resolve()
            if ov.is_file() and ov.suffix == ".json":
                self._load_manifest(ov)
            elif ov.is_dir():
                for name in ("manifest.json", "manifest-fragment.json"):
                    mf = ov / name
                    if mf.is_file():
                        self._load_manifest(mf)
                        break
                else:
                    mf = ov / "overlay" / "manifest.json"
                    if mf.is_file():
                        self._load_manifest(mf)

    def close(self):
        if self._ext4_cache_dir is not None:
            self._ext4_cache_dir.cleanup()
            self._ext4_cache_dir = None

    def _load_manifest(self, mf: Path):
        data = json.loads(mf.read_text())
        base_dir = mf.parent
        payload_dir = base_dir / "payload"
        for entry in data.get("files", []):
            target = entry["target"]
            fname = entry["file"]
            cand = payload_dir / fname
            if not cand.is_file():
                cand = base_dir / fname
            if cand.is_file():
                self.overlay_map[target] = cand.resolve()

    def _dump_from_ext4(self, guest_path: str) -> Optional[Path]:
        if not self.ext4_image or not self.debugfs_bin:
            return None
        if guest_path in self._ext4_hit:
            return self._ext4_hit[guest_path]
        if guest_path in self._ext4_miss:
            return None
        if self._ext4_cache_dir is None:
            self._ext4_cache_dir = tempfile.TemporaryDirectory(prefix="verify-ext4-")

        # Resolve symlinks inside ext4
        cur = PurePosixPath(guest_path)
        for _ in range(16):
            r = subprocess.run(
                [self.debugfs_bin, "-R", f"stat {cur}", str(self.ext4_image)],
                capture_output=True,
                text=True,
            )
            out = r.stdout
            if "Inode:" not in out:
                self._ext4_miss.add(guest_path)
                return None
            if "Type: symlink" in out:
                # Read symlink target via cat or Fast link dest
                m_target = None
                for line in out.splitlines():
                    if "Fast link dest:" in line:
                        m_target = line.split("Fast link dest:", 1)[1].strip().strip('"')
                        break
                if not m_target:
                    r2 = subprocess.run(
                        [self.debugfs_bin, "-R", f"cat {cur}", str(self.ext4_image)],
                        capture_output=True,
                        text=True,
                    )
                    m_target = r2.stdout.strip()
                if not m_target:
                    self._ext4_miss.add(guest_path)
                    return None
                if m_target.startswith("/"):
                    cur = PurePosixPath(m_target)
                else:
                    parts = list(cur.parent.parts) + list(PurePosixPath(m_target).parts)
                    norm: List[str] = []
                    for p in parts:
                        if p in ("", "."):
                            continue
                        if p == "..":
                            if norm and norm[-1] != "/":
                                norm.pop()
                        else:
                            norm.append(p)
                    cur = PurePosixPath("/" + "/".join(p for p in norm if p != "/"))
                if str(cur) in self.overlay_map:
                    self._ext4_hit[guest_path] = self.overlay_map[str(cur)]
                    return self._ext4_hit[guest_path]
                continue
            if "Type: regular" in out:
                dest = Path(self._ext4_cache_dir.name) / str(cur).lstrip("/")
                dest.parent.mkdir(parents=True, exist_ok=True)
                subprocess.run(
                    [self.debugfs_bin, "-R", f'dump {cur} "{dest}"', str(self.ext4_image)],
                    capture_output=True,
                    text=True,
                )
                if dest.is_file():
                    self._ext4_hit[guest_path] = dest
                    return dest
            break
        self._ext4_miss.add(guest_path)
        return None

    def _resolve_in_sdk(self, guest_path: str) -> Optional[Path]:
        cur = PurePosixPath(guest_path)
        for _ in range(16):
            rel = str(cur).lstrip("/")
            host = self.sdk_root / rel
            if host.is_symlink():
                link_target = Path(host).readlink()
                if link_target.is_absolute():
                    cur = PurePosixPath(str(link_target))
                else:
                    parts = list(cur.parent.parts) + list(PurePosixPath(str(link_target)).parts)
                    norm: List[str] = []
                    for p in parts:
                        if p in ("", "."):
                            continue
                        if p == "..":
                            if norm and norm[-1] != "/":
                                norm.pop()
                        else:
                            norm.append(p)
                    cur = PurePosixPath("/" + "/".join(p for p in norm if p != "/"))
                if str(cur) in self.overlay_map:
                    return self.overlay_map[str(cur)]
                continue
            if host.is_file():
                return host
            # Fallback to ext4 if configured
            return self._dump_from_ext4(str(cur))
        return None

    def resolve_dep(
        self,
        dep_path: str,
        loader: Path,
        exec_dir: Path,
        rpath_chain: List[str],
    ) -> Optional[Path]:
        if dep_path.startswith("@executable_path/"):
            cand = (exec_dir / dep_path[len("@executable_path/") :]).resolve()
            if cand.is_file():
                return cand
        elif dep_path.startswith("@loader_path/"):
            cand = (loader.parent / dep_path[len("@loader_path/") :]).resolve()
            if cand.is_file():
                return cand
        elif dep_path.startswith("@rpath/"):
            rel = dep_path[len("@rpath/") :]
            for rp in rpath_chain:
                if rp.startswith("@executable_path"):
                    sub = rp[len("@executable_path") :].lstrip("/")
                    base = exec_dir / sub if sub else exec_dir
                elif rp.startswith("@loader_path"):
                    sub = rp[len("@loader_path") :].lstrip("/")
                    base = loader.parent / sub if sub else loader.parent
                elif rp.startswith("/"):
                    gp = str(PurePosixPath(rp) / rel)
                    if gp in self.overlay_map:
                        return self.overlay_map[gp]
                    cand = self._resolve_in_sdk(gp)
                    if cand:
                        return cand
                    continue
                else:
                    base = loader.parent / rp
                cand = (base / rel).resolve()
                if cand.is_file():
                    return cand
            # Fallback: check /usr/lib and /usr/lib/swift for standard @rpath dylibs
            for fallback_dir in ("/usr/lib", "/usr/lib/swift"):
                gp = f"{fallback_dir}/{rel}"
                if gp in self.overlay_map:
                    return self.overlay_map[gp]
                cand = self._resolve_in_sdk(gp)
                if cand:
                    return cand
        elif dep_path.startswith("/"):
            if dep_path in self.overlay_map:
                return self.overlay_map[dep_path]
            return self._resolve_in_sdk(dep_path)
        return None

    def get_macho(self, path: Path) -> MachOInfo:
        if path not in self.macho_cache:
            self.macho_cache[path] = parse_macho(path)
        return self.macho_cache[path]

    def get_all_exports(
        self,
        path: Path,
        exec_dir: Path,
        rpath_chain: List[str],
        visiting: Optional[Set[Path]] = None,
    ) -> Set[str]:
        if path in self.export_closure_cache:
            return self.export_closure_cache[path]
        if visiting is None:
            visiting = set()
        if path in visiting:
            return set()
        visiting.add(path)

        info = self.get_macho(path)
        syms: Set[str] = set(info.exports)
        child_rpaths = info.rpaths + rpath_chain

        for dep in info.deps:
            if dep.kind == "reexport":
                resolved = self.resolve_dep(dep.path, path, exec_dir, child_rpaths)
                if resolved:
                    syms |= self.get_all_exports(resolved, exec_dir, child_rpaths, visiting)

        for exp_name, (ord_idx, imp_name) in info.reexported_symbols.items():
            if 1 <= ord_idx <= len(info.deps):
                dep = info.deps[ord_idx - 1]
                resolved = self.resolve_dep(dep.path, path, exec_dir, child_rpaths)
                if resolved:
                    target_syms = self.get_all_exports(resolved, exec_dir, child_rpaths, visiting)
                    if imp_name in target_syms:
                        syms.add(exp_name)
            else:
                syms.add(exp_name)

        visiting.remove(path)
        self.export_closure_cache[path] = syms
        return syms


def is_macho_file(p: Path) -> bool:
    try:
        with p.open("rb") as f:
            hdr = f.read(4)
        if len(hdr) != 4:
            return False
        m_be = struct.unpack(">I", hdr)[0]
        m_le = struct.unpack("<I", hdr)[0]
        return m_le == MH_MAGIC_64 or m_be in (FAT_MAGIC, FAT_MAGIC_64)
    except OSError:
        return False


def discover_bundle_roots(target: Path, scan_all: bool = False) -> List[Tuple[Path, Path]]:
    """Return list of (binary_path, exec_dir) roots."""
    target = target.resolve()
    if target.is_file():
        return [(target, target.parent)]

    main_macos = target / "Contents" / "MacOS"
    main_exec_dir = main_macos if main_macos.is_dir() else target
    roots: List[Tuple[Path, Path]] = []
    seen: Set[Path] = set()

    if main_macos.is_dir():
        for p in sorted(main_macos.iterdir()):
            if p.is_file() and not p.is_symlink() and is_macho_file(p):
                roots.append((p, main_exec_dir))
                seen.add(p)

    fw_dir = target / "Contents" / "Frameworks"
    if fw_dir.is_dir():
        for p in sorted(fw_dir.rglob("*")):
            if p in seen or not p.is_file() or p.is_symlink():
                continue
            if not is_macho_file(p):
                continue
            # If this binary is inside a nested Helper.app/Contents/MacOS/, its exec_dir is its own MacOS dir!
            if p.parent.name == "MacOS" and p.parent.parent.name == "Contents":
                roots.append((p, p.parent))
                seen.add(p)
            elif scan_all or "Framework" in p.name or "Helper" in p.name:
                roots.append((p, main_exec_dir))
                seen.add(p)

    return roots


def verify_target(
    resolver: OverlayResolver,
    target: Path,
    scan_all_bundle_binaries: bool = False,
) -> dict:
    roots = discover_bundle_roots(target, scan_all=scan_all_bundle_binaries)
    main_rpaths: List[str] = []
    if target.is_dir() and (target / "Contents" / "MacOS").is_dir():
        for bin_path, exec_dir in roots:
            if bin_path.parent == (target / "Contents" / "MacOS"):
                main_rpaths.extend(resolver.get_macho(bin_path).rpaths)
        if "@executable_path/../Frameworks" not in main_rpaths:
            main_rpaths.append("@executable_path/../Frameworks")
    visited: Set[Tuple[Path, Path]] = set()
    queue: deque[Tuple[Path, Path, List[str]]] = deque()
    for bin_path, exec_dir in roots:
        key = (bin_path, exec_dir)
        if key not in visited:
            visited.add(key)
            queue.append((bin_path, exec_dir, list(main_rpaths)))

    missing_strong_libs: Dict[str, Set[str]] = defaultdict(set)
    missing_weak_libs: Dict[str, Set[str]] = defaultdict(set)
    missing_strong_syms: Dict[str, Dict[str, Set[str]]] = defaultdict(lambda: defaultdict(set))
    missing_weak_syms: Dict[str, Dict[str, Set[str]]] = defaultdict(lambda: defaultdict(set))
    missing_objc_classes: Dict[str, Dict[str, Set[str]]] = defaultdict(lambda: defaultdict(set))
    analyzed_paths: Set[Path] = set()

    while queue:
        cur_path, exec_dir, inherited_rpaths = queue.popleft()
        info = resolver.get_macho(cur_path)
        if not info.has_x86_64:
            continue
        analyzed_paths.add(cur_path)
        rpath_chain = info.rpaths + inherited_rpaths
        cur_label = str(cur_path)

        ord_to_resolved: Dict[int, Optional[Path]] = {}
        ord_to_dep: Dict[int, DylibDep] = {}

        for dep in info.deps:
            ord_to_dep[dep.ordinal] = dep
            resolved = resolver.resolve_dep(dep.path, cur_path, exec_dir, rpath_chain)
            ord_to_resolved[dep.ordinal] = resolved
            if resolved is None:
                if dep.kind == "weak":
                    missing_weak_libs[dep.path].add(cur_label)
                else:
                    missing_strong_libs[dep.path].add(cur_label)
            else:
                key = (resolved, exec_dir)
                if key not in visited:
                    visited.add(key)
                    queue.append((resolved, exec_dir, rpath_chain))

        for imp in info.imports:
            if imp.ordinal <= 0:
                continue
            dep = ord_to_dep.get(imp.ordinal)
            if dep is None:
                continue
            resolved = ord_to_resolved.get(imp.ordinal)
            if resolved is None:
                continue
            target_exports = resolver.get_all_exports(resolved, exec_dir, rpath_chain)
            if imp.symbol not in target_exports:
                is_weak = imp.weak or (dep.kind == "weak")
                if is_weak:
                    missing_weak_syms[dep.path][imp.symbol].add(cur_label)
                else:
                    missing_strong_syms[dep.path][imp.symbol].add(cur_label)
                    if imp.symbol.startswith(("_OBJC_CLASS_$_", "_OBJC_METACLASS_$_", "_OBJC_EHTYPE_$_")):
                        missing_objc_classes[dep.path][imp.symbol].add(cur_label)

    def serialize_lib_map(m: Dict[str, Set[str]]) -> List[dict]:
        return sorted(
            [{"library": k, "referrer_count": len(v), "referrers": sorted(v)[:5]} for k, v in m.items()],
            key=lambda x: (-x["referrer_count"], x["library"]),
        )

    def serialize_sym_map(m: Dict[str, Dict[str, Set[str]]]) -> List[dict]:
        out = []
        for lib, syms in m.items():
            sym_list = sorted(
                [{"symbol": s, "referrer_count": len(refs), "referrers": sorted(refs)[:3]} for s, refs in syms.items()],
                key=lambda x: (-x["referrer_count"], x["symbol"]),
            )
            out.append({"library": lib, "missing_count": len(sym_list), "symbols": sym_list})
        return sorted(out, key=lambda x: (-x["missing_count"], x["library"]))

    return {
        "target": str(target),
        "analyzed_machos": len(analyzed_paths),
        "p0_missing_strong_libs": serialize_lib_map(missing_strong_libs),
        "p1_missing_strong_symbols": serialize_sym_map(missing_strong_syms),
        "p1_missing_objc_classes": serialize_sym_map(missing_objc_classes),
        "p2_missing_weak_libs": serialize_lib_map(missing_weak_libs),
        "p3_missing_weak_symbols": serialize_sym_map(missing_weak_syms),
    }


def print_report(rep: dict, max_syms_per_lib: int = 25):
    print("=" * 70)
    print(f"TARGET: {rep['target']}")
    print(f"Analyzed x86_64 Mach-O images (transitive): {rep['analyzed_machos']}")
    print("-" * 70)

    p0 = rep["p0_missing_strong_libs"]
    p1 = rep["p1_missing_strong_symbols"]
    p1_objc = rep["p1_missing_objc_classes"]
    p2 = rep["p2_missing_weak_libs"]
    p3 = rep["p3_missing_weak_symbols"]

    total_p1_syms = sum(x["missing_count"] for x in p1)
    total_p1_objc = sum(x["missing_count"] for x in p1_objc)
    total_p3_syms = sum(x["missing_count"] for x in p3)

    print(
        f"SUMMARY: P0 strong missing libs={len(p0)} | P1 strong missing syms={total_p1_syms} "
        f"(ObjC classes/meta={total_p1_objc}) across {len(p1)} libs | "
        f"P2 weak missing libs={len(p2)} | P3 weak missing syms={total_p3_syms} across {len(p3)} libs"
    )

    if p0:
        print(f"\n[P0 CRITICAL] Missing STRONG libraries ({len(p0)}):")
        for item in p0:
            print(f"  - {item['library']}  (refs={item['referrer_count']})")

    if p1:
        print(f"\n[P1 CRITICAL] Missing STRONG symbols ({total_p1_syms} across {len(p1)} libraries):")
        for lib_entry in p1:
            print(f"  * {lib_entry['library']} ({lib_entry['missing_count']} missing):")
            for s in lib_entry["symbols"][:max_syms_per_lib]:
                print(f"      - {s['symbol']} (refs={s['referrer_count']})")
            if len(lib_entry["symbols"]) > max_syms_per_lib:
                print(f"      ... (+{len(lib_entry['symbols']) - max_syms_per_lib} more)")

    if p2:
        print(f"\n[P2 HIGH] Missing WEAK libraries ({len(p2)}):")
        for item in p2:
            print(f"  - {item['library']}  (refs={item['referrer_count']})")

    if p3:
        print(f"\n[P3 MEDIUM] Missing WEAK symbols ({total_p3_syms} across {len(p3)} libraries):")
        for lib_entry in p3[:10]:
            print(f"  * {lib_entry['library']} ({lib_entry['missing_count']} missing):")
            for s in lib_entry["symbols"][:8]:
                print(f"      - {s['symbol']} (refs={s['referrer_count']})")
            if len(lib_entry["symbols"]) > 8:
                print(f"      ... (+{len(lib_entry['symbols']) - 8} more)")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--sdk", type=Path, required=True, help="SDK root directory")
    parser.add_argument("--ext4", type=Path, help="Optional root.ext4 image fallback for partial SDKs (read-only)")
    parser.add_argument(
        "--overlay",
        type=Path,
        action="append",
        default=[],
        help="Overlay directory or manifest(-fragment).json (repeatable; later overrides earlier)",
    )
    parser.add_argument(
        "--scan-all",
        action="store_true",
        help="Scan all Mach-O binaries inside .app/Contents/Frameworks",
    )
    parser.add_argument("--max-syms", type=int, default=25, help="Max missing symbols printed per library")
    parser.add_argument("--json", type=Path, help="Write full JSON report to this path")
    parser.add_argument("targets", type=Path, nargs="+", help="App bundles or Mach-O binaries to verify")
    args = parser.parse_args()

    resolver = OverlayResolver(args.sdk, args.overlay, ext4_image=args.ext4)
    try:
        reports = []
        for t in args.targets:
            rep = verify_target(resolver, t, scan_all_bundle_binaries=args.scan_all)
            reports.append(rep)
            print_report(rep, max_syms_per_lib=args.max_syms)

        if args.json:
            args.json.parent.mkdir(parents=True, exist_ok=True)
            args.json.write_text(
                json.dumps({"overlays": [str(o) for o in args.overlay], "reports": reports}, indent=2) + "\n"
            )
    finally:
        resolver.close()

    has_blockers = any(r["p0_missing_strong_libs"] or r["p1_missing_strong_symbols"] for r in reports)
    return 1 if has_blockers else 0


if __name__ == "__main__":
    sys.exit(main())
