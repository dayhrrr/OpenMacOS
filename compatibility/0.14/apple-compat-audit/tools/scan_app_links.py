#!/usr/bin/env python3
"""Read-only scan of local app Mach-O binaries (x86_64 slices) for linked dylib install names
and imported symbols. Writes only inventory/app_link_scan.json inside the audit directory.
Never copies or modifies the scanned binaries."""
import os, struct, sys, json, subprocess, collections
ROOTS = sys.argv[1:] or ['/workspace/openmacos-work/word-app', '/workspace/openmacos-work/chrome-158', '/workspace/openmacos-work/parallel-ghostty']
MH_MAGIC_64 = 0xfeedfacf
FAT_MAGIC = 0xcafebabe
FAT_MAGIC_64 = 0xcafebabf
CPU_X86_64 = 0x01000007

def slices(d):
    if len(d) < 8: return []
    m = struct.unpack('>I', d[:4])[0]
    if m in (FAT_MAGIC, FAT_MAGIC_64):
        n = struct.unpack('>I', d[4:8])[0]; out = []
        for i in range(n):
            if m == FAT_MAGIC:
                cpu, sub, off, size, al = struct.unpack('>5I', d[8+20*i:28+20*i])
            else:
                cpu, sub, off, size, al, res = struct.unpack('>IIQQII', d[8+32*i:40+32*i])
            out.append((cpu, off, size))
        return out
    m2 = struct.unpack('<I', d[:4])[0]
    if m2 == MH_MAGIC_64:
        cpu = struct.unpack('<I', d[4:8])[0]
        return [(cpu, 0, len(d))]
    return []

def dylibs(d, off):
    magic, cpu, sub, ftype, ncmds, sz, flags, res = struct.unpack('<8I', d[off:off+32])
    if magic != MH_MAGIC_64: return None
    p = off + 32; links = []; weak = []
    for i in range(ncmds):
        cmd, cs = struct.unpack('<II', d[p:p+8])
        if cmd in (0xc, 0x80000018, 0x8000001f, 0x20):
            no = struct.unpack('<I', d[p+8:p+12])[0]
            name = d[p+no:p+cs].split(b'\0')[0].decode('utf-8', 'replace')
            links.append(name)
            if cmd == 0x80000018: weak.append(name)
        p += cs
    return ftype, links, weak

files = []
for r in ROOTS:
    for dp, dn, fn in os.walk(r):
        for f in fn:
            p = os.path.join(dp, f)
            if os.path.islink(p): continue
            try:
                with open(p, 'rb') as fh: head = fh.read(8)
            except Exception: continue
            if len(head) < 4: continue
            m = struct.unpack('>I', head[:4])[0]
            if m in (FAT_MAGIC, FAT_MAGIC_64) or struct.unpack('<I', head[:4])[0] == MH_MAGIC_64:
                files.append(p)

fw_links = collections.defaultdict(lambda: collections.defaultdict(set))
weak_links = collections.defaultdict(set)
scanned = 0
macho_paths = []
for p in files:
    d = open(p, 'rb').read()
    for cpu, off, size in slices(d):
        if cpu != CPU_X86_64: continue
        r = dylibs(d, off)
        if not r: continue
        ftype, links, weak = r
        scanned += 1; macho_paths.append(p)
        app = p.split('/')[3]
        for l in links:
            fw_links[l][app].add(os.path.relpath(p, '/workspace/openmacos-work'))
        for l in weak: weak_links[l].add(app)
        break

out = {'roots': ROOTS, 'x86_64_macho_scanned': scanned, 'links': {}}
for l, apps in sorted(fw_links.items()):
    out['links'][l] = {a: len(v) for a, v in apps.items()}
    out['links'][l]['weak_in'] = sorted(weak_links.get(l, []))
json.dump(out, open(os.path.join(os.path.dirname(__file__), '..', 'inventory', 'app_link_scan.json'), 'w'), indent=1)
open(os.path.join(os.path.dirname(__file__), '..', 'inventory', 'app_macho_list.txt'), 'w').write('\n'.join(macho_paths) + '\n')
print('scanned', scanned, 'distinct linked libs', len(fw_links))
