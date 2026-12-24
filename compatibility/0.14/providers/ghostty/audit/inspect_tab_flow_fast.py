#!/usr/bin/env python3
import subprocess, re
from pathlib import Path

GHOSTTY = "/workspace/openmacos-work/parallel-ghostty/work/dmg-extract/Ghostty.app/Contents/MacOS/ghostty"
r_nm = subprocess.run(["llvm-nm-19", "-n", "--arch=x86_64", GHOSTTY], text=True, capture_output=True)
syms = []
for line in r_nm.stdout.splitlines():
    parts = line.split()
    if len(parts) >= 3 and all(c in "0123456789abcdefABCDEF" for c in parts[0]):
        syms.append((int(parts[0], 16), parts[1], parts[2]))

# Find ranges for TerminalController, BaseTerminalController, TerminalWindow, TitlebarTabs
wanted = {}
for i, (addr, typ, name) in enumerate(syms):
    if typ.lower() != "t":
        continue
    if any(k in name for k in [
        "14TerminalWindowC12awakeFromNibyyF",
        "14TerminalWindowC5titleSSvs",
        "14TerminalWindowC04syncC15TitleAppearance",
        "18TerminalControllerC13windowDidLoadyyF",
        "18TerminalControllerC6newTab",
        "18TerminalControllerC9newWindow",
        "22BaseTerminalControllerC13windowDidLoadyyF",
        "11AppDelegateC13ghosttyNewTab",
        "11AppDelegateC16ghosttyNewWindow",
        "31TitlebarTabsTahoeTerminalWindowC12awakeFromNib",
        "33TitlebarTabsVenturaTerminalWindowC12awakeFromNib",
        "28HiddenTitlebarTerminalWindowC12awakeFromNib",
    ]) and not name.endswith(("FTo", "TA")) and "U_" not in name:
        end = syms[i+1][0] if i+1 < len(syms) else addr + 0x400
        wanted[name] = (addr, min(end, addr + 0x2000))

print(f"Matched {len(wanted)} functions:")
for name, (a, e) in sorted(wanted.items(), key=lambda x: x[1][0]):
    print(f"  0x{a:x}..0x{e:x} ({e-a}B) {name}")

# Single fast objdump over just the two clusters: AppDelegate (0x10000e900..0x100011100) and TerminalWindow/Controller
# Find min..max of TerminalWindow/Controller cluster
addrs = sorted(wanted.values())
clusters = []
for a, e in addrs:
    if not clusters or a - clusters[-1][1] > 0x20000:
        clusters.append([a, e])
    else:
        clusters[-1][1] = max(clusters[-1][1], e)

print("Clusters:", [(hex(a), hex(e), e-a) for a, e in clusters])

func_sels = {n: [] for n in wanted}
func_calls = {n: [] for n in wanted}

for ca, ce in clusters:
    r = subprocess.run([
        "llvm-objdump-19", "--macho", "-d", "--arch=x86_64",
        f"--start-address=0x{ca:x}", f"--stop-address=0x{ce:x}",
        GHOSTTY
    ], text=True, capture_output=True)
    cur_func = None
    for line in r.stdout.splitlines():
        m_addr = re.match(r"^([0-9a-fA-F]+):", line)
        if m_addr:
            pc = int(m_addr.group(1), 16)
            cur_func = None
            for n, (fa, fe) in wanted.items():
                if fa <= pc < fe:
                    cur_func = n
                    break
        if cur_func:
            ms = re.search(r"Objc selector ref:\s*(.+)$", line)
            if ms:
                func_sels[cur_func].append(ms.group(1).strip())
            mc = re.search(r"symbol stub for:\s*(.+)$", line)
            if mc:
                func_calls[cur_func].append(mc.group(1).strip())

for name in sorted(wanted, key=lambda n: wanted[n][0]):
    print(f"\n=== {name} ===")
    print("  Selectors:", list(dict.fromkeys(func_sels[name])))
    fc = [c for c in dict.fromkeys(func_calls[name]) if not c.startswith(("_swift_", "_objc_"))]
    if fc:
        print("  Calls:", fc[:15])
