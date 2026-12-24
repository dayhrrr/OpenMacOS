#!/usr/bin/env python3
"""Read-only scan of OpenMacOS serial logs for runtime compatibility gaps."""
import re, os, json, glob, collections
roots=['/workspace/openmacos-logs','/workspace/openmacos-work','/workspace/openmacos/compatibility/0.14/evidence']
files=[]
for r in roots:
    for dp,dn,fn in os.walk(r):
        if 'apple-compat-audit' in dp: continue
        for f in fn:
            if f.endswith('.log') or f.endswith('.txt'):
                files.append(os.path.join(dp,f))
pat_pd=re.compile(r'PD-UNRECOGNIZED\s+([-+]\[[^\]]+\])\s+from\s+(.+?)\s+in\s+([^\[\r\n]+)')
pat_unrec=re.compile(r"([-+]\[[^\]]+\]): unrecognized selector sent to (instance|class)")
pat_sym=re.compile(r'Symbol not found:\s*(\S+)')
pat_exp=re.compile(r'Expected in:\s*(\S+)')
pat_lib=re.compile(r'Library not loaded:\s*(\S+)')
pat_class=re.compile(r"(?:Unable to find class|class) '?([A-Z][A-Za-z0-9_]+)'? (?:is not|not found|could not be found)")
pat_swift=re.compile(r"(could not find|missing|undefined)[^\r\n]{0,40}(\$s\S+)")
res={'files_scanned':len(files),'pd_unrecognized':collections.defaultdict(lambda:{'count':0,'apps':set(),'files':set(),'from':set()}),
 'unrecognized':collections.defaultdict(lambda:{'count':0,'files':set()}),
 'missing_symbols':collections.defaultdict(lambda:{'count':0,'expected_in':set(),'files':set()}),
 'missing_libraries':collections.defaultdict(lambda:{'count':0,'files':set()}),
 'missing_classes':collections.defaultdict(lambda:{'count':0,'files':set()})}
for f in files:
    try: txt=open(f,'rb').read().decode('utf8','replace')
    except Exception: continue
    txt=txt.replace('\r','')
    txt=re.sub(r'\n(?=[A-Za-z0-9_:+\-\]\.])', '', txt) if False else txt
    lines=txt.split('\n')
    for i,l in enumerate(lines):
        for m in pat_pd.finditer(l):
            d=res['pd_unrecognized'][m.group(1)]; d['count']+=1; d['apps'].add(m.group(3).strip()); d['files'].add(f); d['from'].add(m.group(2).split('+')[0])
        for m in pat_unrec.finditer(l):
            d=res['unrecognized'][m.group(1)]; d['count']+=1; d['files'].add(f)
        for m in pat_sym.finditer(l):
            d=res['missing_symbols'][m.group(1)]; d['count']+=1; d['files'].add(f)
            for j in range(i,min(i+4,len(lines))):
                e=pat_exp.search(lines[j])
                if e: d['expected_in'].add(e.group(1)); break
        for m in pat_lib.finditer(l):
            d=res['missing_libraries'][m.group(1)]; d['count']+=1; d['files'].add(f)
        for m in pat_class.finditer(l):
            d=res['missing_classes'][m.group(1)]; d['count']+=1; d['files'].add(f)
def conv(d):
    return {k:{kk:(sorted(vv) if isinstance(vv,set) else vv) for kk,vv in v.items()} for k,v in sorted(d.items(), key=lambda kv:-kv[1]['count'])}
out={k:(conv(v) if isinstance(v,dict) else v) for k,v in res.items()}
json.dump(out,open('inventory/log_gaps.json','w'),indent=1)
for k in ('pd_unrecognized','unrecognized','missing_symbols','missing_libraries','missing_classes'):
    print('==',k,len(out[k]))
    for kk,v in out[k].items():
        print(' ',v['count'],kk, v.get('apps',''), v.get('expected_in',''))
print('files',len(files))
