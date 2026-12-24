#!/usr/bin/env python3
"""Read-only: list ObjC classes and their implemented instance/class methods from a Mach-O binary's
ObjC class metadata (llvm-objdump-19 --macho --objc-meta-data). Usage: objc_methods.py BIN..."""
import subprocess, sys, re, json
def parse(path):
    out = subprocess.run(['llvm-objdump-19','--macho','--objc-meta-data',path],capture_output=True,text=True).stdout
    classes = {}; cur = None; meta = False; inmethods = False
    for line in out.splitlines():
        s = line.strip()
        if s.startswith('Contents of'):
            meta = False; cur = None; inmethods = False; continue
        if s == 'Meta Class':
            meta = True; continue
        m = re.match(r'^ {16,}name 0x[0-9a-f]+ (\S+)$', line)
        if m and not line.startswith('\t'):
            cur = m.group(1) + (' (class methods)' if meta else '')
            classes.setdefault(cur, []); inmethods = False; continue
        if s.startswith('baseMethods'):
            inmethods = True; continue
        if s.startswith('baseProtocols') or s.startswith('ivars') or s.startswith('baseProperties'):
            inmethods = False; continue
        if inmethods and cur:
            mm = re.search(r' ([-+]\[.+\])$', s)
            if mm and s.startswith('imp '):
                classes[cur].append(mm.group(1))
    return classes
if __name__ == '__main__':
    res = {p: parse(p) for p in sys.argv[1:]}
    print(json.dumps(res, indent=1))
