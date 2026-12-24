#!/usr/bin/env python3
"""Verify generated stub dylibs: Mach-O type, LC_ID_DYLIB, re-exports, expected exports present."""
import os, sys, json, subprocess, shutil
sys.path.insert(0, os.path.dirname(__file__))
from symbols import exports, loadcmds
root = sys.argv[1] if len(sys.argv) > 1 else 'generated'
out_dir = 'build-test'
os.makedirs(out_dir, exist_ok=True)
report = []
for fw in sorted(os.listdir(root)):
    d = os.path.join(root, fw)
    b = os.path.join(d, fw)
    if not os.path.isfile(os.path.join('specs', fw + '.json')):
        continue  # not a stub framework dir (e.g. generated/thin-companions/)
    if not os.path.isfile(b): 
        report.append({'framework': fw, 'built': False}); continue
    spec = json.load(open(os.path.join('specs', fw + '.json')))
    ft = subprocess.run(['llvm-objdump-19','--macho','--private-headers',b],capture_output=True,text=True).stdout
    ls_ = ft.splitlines(); filetype = []
    for i, l in enumerate(ls_):
        if 'filetype' in l and 'magic' in l and i + 1 < len(ls_):
            hdr = l.split(); vals = ls_[i+1].split()
            filetype.append(vals[hdr.index('filetype')]); filetype.append(vals[hdr.index('cputype')])
    idn, reexp, deps = loadcmds(b)
    ex = exports(b)
    exp = [l.strip() for l in open(os.path.join(d,'expected_exports.txt')) if l.strip()]
    missing = [e for e in exp if e not in ex]
    classes = sorted(s for s in ex if s.startswith('_OBJC_CLASS_$_'))
    shutil.copy2(b, os.path.join(out_dir, fw))
    report.append({'framework': fw, 'built': True, 'filetype': filetype[0] if filetype else None, 'cputype': filetype[1] if len(filetype)>1 else None,
        'install_name': idn, 'install_name_ok': idn == spec['install_name'],
        'reexports': reexp, 'reexports_ok': sorted(reexp) == sorted(spec.get('reexport', [])),
        'deps': deps, 'n_exports': len(ex), 'expected_exports': len(exp), 'missing_expected': missing,
        'objc_classes': [c[len('_OBJC_CLASS_$_'):] for c in classes], 'bytes': os.path.getsize(b)})
json.dump(report, open(os.path.join(out_dir,'verification.json'),'w'), indent=1)
ok = 0
for r in report:
    good = r.get('built') and r['filetype']=='DYLIB' and r.get('cputype')=='X86_64' and r['install_name_ok'] and r['reexports_ok'] and not r['missing_expected']
    ok += bool(good)
    print(('PASS' if good else 'FAIL'), r['framework'], r.get('filetype'), r.get('install_name'), 'exports=%s/%s'%(r.get('n_exports'), r.get('expected_exports')), 'classes=%d'%len(r.get('objc_classes',[])), 'reexp=' + ','.join(x.split('/')[-1] for x in r.get('reexports',[])), ('missing:'+','.join(r['missing_expected'])) if r.get('missing_expected') else '')
print(f'{ok}/{len(report)} passed')
