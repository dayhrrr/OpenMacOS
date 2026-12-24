#!/usr/bin/env python3
import subprocess, re, json
from pathlib import Path

GHOSTTY = "/workspace/openmacos-work/parallel-ghostty/work/dmg-extract/Ghostty.app/Contents/MacOS/ghostty"
SDK = Path("/workspace/openmacos-work/sdk")

r_nm = subprocess.run(["llvm-nm-19", "-n", "--arch=x86_64", GHOSTTY], text=True, capture_output=True)
syms = []
for line in r_nm.stdout.splitlines():
    parts = line.split()
    if len(parts) >= 3 and all(c in "0123456789abcdefABCDEF" for c in parts[0]):
        syms.append((int(parts[0], 16), parts[1], parts[2]))

# Search for TerminalController / BaseTerminalController / TerminalWindow / TitlebarTabs / AppDelegate tab functions
patterns = [
    "14TerminalWindowC12awakeFromNib",
    "14TerminalWindowC5titleSSvs",
    "14TerminalWindowC04syncC15TitleAppearance",
    "18TerminalControllerC13windowDidLoad",
    "18TerminalControllerC6newTab",
    "18TerminalControllerC9newWindow",
    "18TerminalControllerC",
    "22BaseTerminalControllerC13windowDidLoad",
    "22BaseTerminalControllerC",
    "11AppDelegateC13ghosttyNewTab",
    "11AppDelegateC16ghosttyNewWindow",
    "31TitlebarTabsTahoeTerminalWindowC12awakeFromNib",
    "33TitlebarTabsVenturaTerminalWindowC12awakeFromNib",
    "28HiddenTitlebarTerminalWindowC12awakeFromNib",
]

# First list all TerminalController and BaseTerminalController methods
tc_funcs = []
for i, (addr, typ, name) in enumerate(syms):
    if typ.lower() != "t":
        continue
    if any(k in name for k in [
        "18TerminalControllerC6newTab",
        "18TerminalControllerC9newWindow",
        "18TerminalControllerC13windowDidLoad",
        "18TerminalControllerC10showWindow",
        "18TerminalControllerC8closeTab",
        "18TerminalControllerC14addTabbedWindow",
        "14TerminalWindowC12awakeFromNibyyF",
        "14TerminalWindowC5titleSSvs",
        "14TerminalWindowC04syncC15TitleAppearance",
        "22BaseTerminalControllerC13windowDidLoad",
        "11AppDelegateC13ghosttyNewTab",
        "11AppDelegateC16ghosttyNewWindow",
        "31TitlebarTabsTahoeTerminalWindowC12awakeFromNib",
        "33TitlebarTabsVenturaTerminalWindowC12awakeFromNib",
        "28HiddenTitlebarTerminalWindowC12awakeFromNib",
    ]):
        if name.endswith("FTo") or name.endswith("TA") or "U_" in name:
            continue
        end = syms[i+1][0] if i+1 < len(syms) else addr + 0x400
        tc_funcs.append((addr, min(end, addr + 0x2500), name))

print(f"Total symbols: {len(syms)}, matched key functions: {len(tc_funcs)}")
for addr, end, name in tc_funcs:
    r = subprocess.run([
        "llvm-objdump-19", "--macho", "-d", "--arch=x86_64",
        f"--start-address=0x{addr:x}", f"--stop-address=0x{end:x}",
        GHOSTTY
    ], text=True, capture_output=True)
    sels = []
    calls = []
    for line in r.stdout.splitlines():
        m = re.search(r"Objc selector ref:\s*(.+)$", line)
        if m:
            sels.append(m.group(1).strip())
        m2 = re.search(r"symbol stub for:\s*(.+)$", line)
        if m2:
            calls.append(m2.group(1).strip())
    print(f"\n=== {name} (0x{addr:x}, {end-addr}B) ===")
    print("  Selectors:", list(dict.fromkeys(sels)))
    filt_calls = [c for c in dict.fromkeys(calls) if not c.startswith(("_swift_", "_objc_r", "_objc_a", "_objc_m", "_objc_o", "_objc_l", "_objc_d", "_objc_s"))]
    if filt_calls:
        print("  Calls:", filt_calls[:20])
