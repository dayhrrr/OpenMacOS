#!/usr/bin/env python3
import struct, subprocess, re, json
from pathlib import Path

GHOSTTY = Path("/workspace/openmacos-work/parallel-ghostty/work/dmg-extract/Ghostty.app/Contents/MacOS/ghostty")
data = GHOSTTY.read_bytes()

# Parse FAT header to find x86_64 slice
magic = struct.unpack(">I", data[:4])[0]
slice_off = 0
slice_size = len(data)
if magic == 0xcafebabe:
    nfat = struct.unpack(">I", data[4:8])[0]
    for i in range(nfat):
        cputype, cpusub, off, size, align = struct.unpack(">IIIII", data[8+i*20:28+i*20])
        if cputype == 0x01000007: # CPU_TYPE_X86_64
            slice_off, slice_size = off, size
            break

m = data[slice_off:slice_off+slice_size]
# Parse Mach-O 64 sections
ncmds, sizeofcmds = struct.unpack("<II", m[16:24])
sections = {}
pos = 32
for _ in range(ncmds):
    cmd, cmdsize = struct.unpack("<II", m[pos:pos+8])
    if cmd == 0x19: # LC_SEGMENT_64
        nsects = struct.unpack("<I", m[pos+64:pos+68])[0]
        spos = pos + 72
        for _ in range(nsects):
            sectname = m[spos:spos+16].split(b"\x00", 1)[0].decode()
            segname = m[spos+16:spos+32].split(b"\x00", 1)[0].decode()
            addr, size, offset = struct.unpack("<QQI", m[spos+32:spos+52])
            sections[(segname, sectname)] = (addr, size, offset)
            spos += 80
    pos += cmdsize

# Map __objc_methname addresses -> strings
mn_addr, mn_size, mn_off = sections[("__TEXT", "__objc_methname")]
def read_cstr(vmaddr):
    if mn_addr <= vmaddr < mn_addr + mn_size:
        o = mn_off + (vmaddr - mn_addr)
        end = m.index(b"\x00", o)
        return m[o:end].decode("utf-8", "replace")
    return None

# Map __objc_selrefs vmaddr -> selector string
# Note: in chained fixups, a rebase pointer has target in low 36 bits (dyld_chained_ptr_64_rebase: target = val & 0xFFFFFFFFF, + 0x100000000)
sr_addr, sr_size, sr_off = sections[("__DATA", "__objc_selrefs")]
selref_map = {}
for i in range(0, sr_size, 8):
    raw = struct.unpack("<Q", m[sr_off+i:sr_off+i+8])[0]
    target = raw if (mn_addr <= raw < mn_addr + mn_size) else (0x100000000 + (raw & 0xFFFFFFFFF))
    s = read_cstr(target)
    if s:
        selref_map[sr_addr + i] = s

print(f"Parsed {len(selref_map)} selrefs directly from x86_64 Mach-O in <0.1s!")

# Get symbol table
r_nm = subprocess.run(["llvm-nm-19", "-n", "--arch=x86_64", str(GHOSTTY)], text=True, capture_output=True)
syms = []
for line in r_nm.stdout.splitlines():
    parts = line.split()
    if len(parts) >= 3 and all(c in "0123456789abcdefABCDEF" for c in parts[0]):
        syms.append((int(parts[0], 16), parts[1], parts[2]))

# Find all TerminalController, TerminalWindow, BaseTerminalController, TitlebarTabs*, AppDelegate tab/window funcs
wanted = {}
for i, (addr, typ, name) in enumerate(syms):
    if typ.lower() != "t":
        continue
    if any(k in name for k in [
        "14TerminalWindowC12awakeFromNibyyF",
        "14TerminalWindowC5titleSSvs",
        "14TerminalWindowC04syncC15TitleAppearance",
        "14TerminalWindowC",
        "18TerminalControllerC13windowDidLoadyyF",
        "18TerminalControllerC6newTab",
        "18TerminalControllerC9newWindow",
        "22BaseTerminalControllerC13windowDidLoadyyF",
        "11AppDelegateC13ghosttyNewTab",
        "11AppDelegateC16ghosttyNewWindow",
        "31TitlebarTabsTahoeTerminalWindowC12awakeFromNib",
        "33TitlebarTabsVenturaTerminalWindowC12awakeFromNib",
        "28HiddenTitlebarTerminalWindowC12awakeFromNib",
        "33TransparentTitlebarTerminalWindowC12awakeFromNib",
    ]):
        # keep only non-thunk core methods for TerminalWindow if huge
        if "14TerminalWindowC" in name and not any(x in name for x in ["awakeFromNibyyF", "5titleSSvs", "syncC15TitleAppearance", "tabGroup", "toolbar", "tabBar", "titlebar"]):
            continue
        if name.endswith(("FTo", "TA")) or "U_" in name:
            continue
        end = syms[i+1][0] if i+1 < len(syms) else addr + 0x400
        wanted[name] = (addr, min(end, addr + 0x2500))

# Disassemble each using plain llvm-objdump-19 -d (NO --macho, super fast!)
# Extract x86_64 slice to temp file for instant objdump
x64_path = Path("/workspace/openmacos-work/parallel-ghostty/work/ghostty-x86_64")
if not x64_path.exists():
    x64_path.write_bytes(m)

# Build SDK selector set from earlier audit
missing_sels_data = json.loads(Path("/workspace/openmacos-work/parallel-ghostty/audit/missing-selectors.json").read_text())
missing_set = set(missing_sels_data["all_diff"])

results = {}
for name, (a, e) in sorted(wanted.items(), key=lambda x: x[1][0]):
    r = subprocess.run([
        "llvm-objdump-19", "-d", "--no-show-raw-insn",
        f"--start-address=0x{a:x}", f"--stop-address=0x{e:x}",
        str(x64_path)
    ], text=True, capture_output=True)
    sels = []
    lines = r.stdout.splitlines()
    for idx_l, line in enumerate(lines):
        # Match RIP-relative movq 0x...(%rip), %rsi (or any reg)
        # Format: 1000944f0: movq 0xfca6b9(%rip), %rsi
        mm = re.match(r"^\s*([0-9a-fA-F]+):\s+\S+\s+(-?0x[0-9a-fA-F]+|-?\d+)\(%rip\)", line)
        if mm:
            # next instruction address is RIP!
            pc = int(mm.group(1), 16)
            disp = int(mm.group(2), 0)
            # find next instruction pc
            next_pc = None
            for nl in lines[idx_l+1:idx_l+4]:
                nm = re.match(r"^\s*([0-9a-fA-F]+):", nl)
                if nm:
                    next_pc = int(nm.group(1), 16)
                    break
            if next_pc:
                target = next_pc + disp
                if target in selref_map:
                    sels.append(selref_map[target])
    uniq_sels = list(dict.fromkeys(sels))
    miss = [s for s in uniq_sels if s in missing_set]
    results[name] = {"all_sels": uniq_sels, "missing_from_sdk": miss}
    print(f"\n=== {name} (0x{a:x}..0x{e:x}) ===")
    print(f"  All selectors ({len(uniq_sels)}): {uniq_sels}")
    if miss:
        print(f"  *** MISSING FROM SDK ({len(miss)}): {miss}")

Path("/workspace/openmacos-work/parallel-ghostty/audit/tab-flow-selectors.json").write_text(json.dumps(results, indent=2))
