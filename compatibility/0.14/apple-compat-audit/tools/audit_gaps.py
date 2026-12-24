#!/usr/bin/env python3
"""Aggregate static missing-library/symbol gaps from existing OpenMacOS audit JSONs (read-only)."""
import json
W='/workspace/openmacos-work'
out={}
def add(app,kind,lib,syms):
    out.setdefault(app,{}).setdefault(kind,{})[lib]=sorted(syms)
w=json.load(open(f'{W}/parallel-word/word-audit-report.json'))
add('word','missing_libraries','(all)',w['missing_libraries'].keys())
for lib,s in w['missing_strong_symbols_in_existing_libs'].items(): add('word','missing_strong',lib,s.keys())
for lib,s in w['missing_weak_symbols_in_existing_libs'].items(): add('word','missing_weak',lib,s.keys())
wp=json.load(open(f'{W}/parallel-word/word-audit-post-fix.json'))
for lib,s in wp['missing_weak_symbols_in_existing_libs'].items(): add('word_postfix','missing_weak',lib,s.keys())
c=json.load(open(f'{W}/parallel-chrome/chrome-audit-report.json'))
for lib,s in c['missing_strong_symbols'].items(): add('chrome','missing_strong',lib,s.keys())
for lib,s in c['missing_weak_symbols'].items(): add('chrome','missing_weak',lib,s.keys())
for k,v in c['dynamic_loading_clues'].items():
    if isinstance(v,list): out.setdefault('chrome',{})['dlopen_hint_'+k]=v
for rep in json.load(open(f'{W}/parallel-runtime/out/puredarwin-2026.12-baseline.json'))['reports']:
    app=rep['target'].split('/')[-1]
    out.setdefault('baseline:'+app,{})['keys']=list(rep.keys())
    for k,v in rep.items():
        if 'missing' in k: out['baseline:'+app][k]=v
g=json.load(open(f'{W}/parallel-ghostty/ghostty-audit-report.json'))
out['ghostty']={'per_library':g['per_library_dyld_verification'],'summary':g['summary_counts'],'root_causes':g['root_causes_tab_and_window_failure']}
json.dump(out,open('inventory/audit_gaps.json','w'),indent=1)
for app,d in out.items():
    print('=====',app)
    for kind,v in d.items():
        if isinstance(v,dict):
            for lib,s in v.items():
                if isinstance(s,dict): s=list(s)
                print(f'  {kind} {lib}: {len(s)}', ' '.join(map(str,s))[:1500] if kind!='keys' else '')
        else:
            print('  ',kind,len(v) if hasattr(v,'__len__') else v, (v if kind.startswith('dlopen') else ''))
