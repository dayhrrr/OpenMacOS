#!/usr/bin/env python3
"""Read-only: collect undefined (imported) symbols of the local app Mach-O binaries listed in
inventory/app_macho_list.txt and attribute Swift symbols to their module. Writes
inventory/app_imports_summary.json (counts + Swift-module breakdown + class refs)."""
import os, subprocess, json, re, collections
base = os.path.join(os.path.dirname(__file__), '..', 'inventory')
paths = [l.strip() for l in open(os.path.join(base, 'app_macho_list.txt')) if l.strip()]
imports = collections.defaultdict(set)   # symbol -> set(apps)
classes = collections.defaultdict(set)
for p in paths:
    app = p.split('/')[3]
    r = subprocess.run(['llvm-nm-19', '-arch', 'x86_64', '-u', p], capture_output=True, text=True)
    for line in r.stdout.splitlines():
        s = line.strip().split()
        if not s: continue
        sym = s[-1]
        if sym.endswith(':'): continue
        imports[sym].add(app)
        if sym.startswith('_OBJC_CLASS_$_'):
            classes[sym[len('_OBJC_CLASS_$_'):]].add(app)

def swift_module(sym):
    # Swift mangling: _$s<len><module>...; also old _$S
    m = re.match(r'^_\$[sS](\d+)', sym)
    if not m: return None
    n = int(m.group(1)); start = m.end()
    return sym[start:start+n]

mods = collections.Counter(); modsyms = collections.defaultdict(list)
for s in imports:
    mod = swift_module(s)
    if mod:
        mods[mod] += 1; modsyms[mod].append(s)
out = {
  'binaries': len(paths),
  'distinct_imported_symbols': len(imports),
  'swift_imports_by_module': dict(mods.most_common()),
  'swift_modules_of_interest': {m: sorted(modsyms.get(m, [])) for m in ['SwiftUICore', 'SwiftUI', 'SwiftData', 'Symbols', 'MapKit', 'PhotosUI']},
  'objc_class_refs': {c: sorted(a) for c, a in sorted(classes.items())},
}
json.dump(out, open(os.path.join(base, 'app_imports_summary.json'), 'w'), indent=1)
json.dump({s: sorted(a) for s, a in imports.items()}, open(os.path.join(base, 'app_imports_all.json'), 'w'))
print('binaries', len(paths), 'imports', len(imports))
print(dict(mods.most_common(40)))
