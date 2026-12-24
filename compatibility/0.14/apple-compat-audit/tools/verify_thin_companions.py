#!/usr/bin/env python3
"""Verify thin-framework companion dylibs: x86_64 MH_DYLIB, install_name under /usr/lib (never a framework path),
expected exports present, links the native target framework, and exports no ObjC class / symbol that the native
framework (or its overlay-014 companion) already exports (no shadowing/duplicates)."""
import os, sys, json, glob, subprocess, shutil
HERE = os.path.dirname(os.path.abspath(__file__))
B = os.path.dirname(HERE)
sys.path.insert(0, HERE)
from symbols import exports, loadcmds
os.chdir(B)
sdk = os.environ.get('OPENMAC_SDK') or os.environ.get('SDK') or os.path.join(os.environ.get('OPENMAC_WORK', '/workspace/openmacos-work'), 'sdk')
if os.path.isfile('inventory/symbols.json'):
    syms = json.load(open('inventory/symbols.json'))
else:
    # Fresh clones omit the large inventory; read native exports from the local SDK instead.
    syms = {}
    fw_root = os.path.join(sdk, 'System/Library/Frameworks')
    for spec_path in glob.glob('specs/thin-companions/*.json'):
        spec = json.load(open(spec_path))
        t = spec.get('target_framework')
        if not t:
            continue
        cand = os.path.join(fw_root, t + '.framework', t)
        if not os.path.isfile(cand):
            cand = os.path.join(fw_root, t + '.framework', 'Versions/A', t)
        if os.path.isfile(cand):
            try:
                syms[t] = {'exports': list(exports(cand))}
            except Exception:
                syms[t] = {'exports': []}
root = 'generated/thin-companions'
out = 'build-test/thin-companions'
os.makedirs(out, exist_ok=True)
report = []
for spec_path in sorted(glob.glob('specs/thin-companions/*.json')):
    spec = json.load(open(spec_path))
    if 'companion' not in spec:
        continue
    n = spec['companion']; t = spec['target_framework']
    b = os.path.join(root, n, n)
    if not os.path.isfile(b):
        report.append({'companion': n, 'target': t, 'built': False}); continue
    hdr = subprocess.run(['llvm-objdump-19','--macho','--private-headers',b],capture_output=True,text=True).stdout.splitlines()
    filetype = cputype = None
    for i, l in enumerate(hdr):
        if 'magic' in l and 'filetype' in l and i + 1 < len(hdr):
            h = l.split(); v = hdr[i+1].split(); filetype = v[h.index('filetype')]; cputype = v[h.index('cputype')]
    idn, reexp, deps = loadcmds(b)
    ex = exports(b)
    exp = [l.strip() for l in open(os.path.join(root, n, 'expected_exports.txt')) if l.strip()]
    native = set()
    if t in syms and isinstance(syms[t], dict):
        native |= set(syms[t].get('exports', []))
    for g, k in (('pd-bins', 'fra_' + t), ('overlay-bins', t), ('overlay-bins', 'libOMW_' + t + '.dylib')):
        native |= set(syms.get(g, {}).get(k, {}).get('exports', []))
    overlap = sorted(ex & native)
    target_linked = any(d.endswith('/' + t) for d in deps)
    adds = sum(len(a.get('methods', [])) for a in spec.get('runtime_additions', []))
    src = glob.glob(os.path.join(root, n, n + '.*'))
    installed = 0
    for s in src:
        if s.endswith(('.m', '.c')):
            installed = open(s).read().count('class_addMethod(')
    shutil.copy2(b, os.path.join(out, n))
    report.append({'companion': n, 'target_framework': t, 'built': True, 'filetype': filetype, 'cputype': cputype,
        'install_name': idn, 'install_name_ok': idn == spec['install_name'] and idn.startswith('/usr/lib/'),
        'deps': deps, 'links_target_framework': target_linked, 'n_exports': len(ex), 'expected_exports': len(exp),
        'missing_expected': [e for e in exp if e not in ex], 'overlap_with_native_exports': overlap,
        'objc_classes_defined': sorted(s[len('_OBJC_CLASS_$_'):] for s in ex if s.startswith('_OBJC_CLASS_$_')),
        'runtime_method_additions_in_spec': adds, 'class_addMethod_calls_in_source': installed, 'bytes': os.path.getsize(b)})
json.dump(report, open(os.path.join(out, 'verification.json'), 'w'), indent=1)
ok = 0
lines = []
for r in report:
    good = (r.get('built') and r['filetype'] == 'DYLIB' and r['cputype'] == 'X86_64' and r['install_name_ok']
            and r['links_target_framework'] and not r['missing_expected'] and not r['overlap_with_native_exports'])
    ok += bool(good)
    lines.append(('PASS' if good else 'FAIL') + f" {r['companion']} -> native {r.get('target_framework', r.get('target'))} {r.get('filetype')} id={r.get('install_name')} exports={r.get('n_exports')} classes={len(r.get('objc_classes_defined', []))} runtime_additions={r.get('runtime_method_additions_in_spec')} overlap_with_native={len(r.get('overlap_with_native_exports', []))}")
lines.append(f'{ok}/{len(report)} passed')
open(os.path.join(out, 'verification.txt'), 'w').write('\n'.join(lines) + '\n')
print('\n'.join(lines))
