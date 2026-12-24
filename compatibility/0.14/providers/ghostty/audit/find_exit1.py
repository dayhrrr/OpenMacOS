#!/usr/bin/env python3
import subprocess, re
from pathlib import Path

X64 = "/workspace/openmacos-work/parallel-ghostty/work/ghostty-x86_64"

# 1. Check all functions calling _exit, __exit, _abort, _MTLCreateSystemDefaultDevice, or referencing "unknown action"
r_nm = subprocess.run(["llvm-nm-19", "-n", X64], text=True, capture_output=True)
syms = []
for line in r_nm.stdout.splitlines():
    p = line.split()
    if len(p) >= 3 and all(c in "0123456789abcdefABCDEF" for c in p[0]):
        syms.append((int(p[0], 16), p[1], p[2]))

def find_func(addr):
    lo, hi = 0, len(syms) - 1
    while lo <= hi:
        mid = (lo + hi) // 2
        if syms[mid][0] <= addr:
            lo = mid + 1
        else:
            hi = mid - 1
    return syms[hi] if hi >= 0 else (0, "?", "?")

# Find stub addresses for _exit, __exit, _MTLCreateSystemDefaultDevice, _NSApplicationMain
r_stubs = subprocess.run(["llvm-objdump-19", "--macho", "--section=__TEXT,__stubs", "-d", X64], text=True, capture_output=True)
stubs = {}
for line in r_stubs.stdout.splitlines():
    m = re.match(r"^([0-9a-fA-F]+):.*symbol stub for:\s*(\S+)", line)
    if m:
        stubs[int(m.group(1), 16)] = m.group(2)

target_stubs = {addr: name for addr, name in stubs.items() if name in ("_exit", "__exit", "_MTLCreateSystemDefaultDevice", "_NSApplicationMain")}
print("Target stubs:", {hex(k): v for k, v in target_stubs.items()})

# Scan __TEXT,__text for callq to _exit or __exit or _MTLCreateSystemDefaultDevice
# Fast scan: disassemble only functions in Swift/ObjC startup range (first 1.5MB of __text: 0x100000000..0x100180000) + main
r_dis = subprocess.run(["llvm-objdump-19", "-d", "--no-show-raw-insn", "--start-address=0x100000000", "--stop-address=0x1001a0000", X64], text=True, capture_output=True)
for line in r_dis.stdout.splitlines():
    if "callq" in line:
        m = re.search(r"([0-9a-fA-F]+):\s+callq\s+0x([0-9a-fA-F]+)", line)
        if m:
            pc = int(m.group(1), 16)
            dst = int(m.group(2), 16)
            if dst in target_stubs:
                faddr, _, fname = find_func(pc)
                print(f"  0x{pc:x} ({fname}+0x{pc-faddr:x}) -> {target_stubs[dst]}")

# Also check what Swift symbols mention "action" or "Action" or "MTLCreateSystemDefaultDevice" or "newDefaultLibrary" or "metal"
print("\n=== Ghostty Swift symbols mentioning action/metal/exit/terminate ===")
for addr, typ, name in syms:
    if any(k in name for k in ("6action", "16ghostty_app_new", "11AppDelegateC", "14TerminalWindowC")) and any(x in name.lower() for x in ("action", "terminat", "exit", "metal", "launch", "init")):
        if not name.endswith(("TA", "Tw", "Tm", "Mn", "Mf")) and "U_" not in name:
            print(f"  0x{addr:x} {name}")
