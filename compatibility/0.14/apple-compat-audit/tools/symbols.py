#!/usr/bin/env python3
"""Read exported symbols / ObjC class names / reexports from Mach-O via llvm tools (read-only)."""
import subprocess, json, os, re
def exports(path):
    out=subprocess.run(['llvm-nm-19','-gU',path],capture_output=True,text=True).stdout
    s=set()
    for l in out.splitlines():
        p=l.split()
        if len(p)>=3: s.add(p[-1])
        elif len(p)==2 and p[0] in ('U',): pass
    return s
def loadcmds(path):
    out=subprocess.run(['llvm-objdump-19','--macho','--private-headers',path],capture_output=True,text=True).stdout
    reexp=[];deps=[];idn=None;cur=None
    for l in out.splitlines():
        l=l.strip()
        if l.startswith('cmd '):
            cur=l.split()[1]
        elif l.startswith('name ') and cur:
            n=l[5:].split(' (offset')[0]
            if cur=='LC_REEXPORT_DYLIB': reexp.append(n)
            elif cur=='LC_ID_DYLIB': idn=n
            elif cur in ('LC_LOAD_DYLIB','LC_LOAD_WEAK_DYLIB','LC_LOAD_UPWARD_DYLIB'): deps.append(n)
    return idn,reexp,deps
def classes(syms):
    return sorted(s[len('_OBJC_CLASS_$_'):] for s in syms if s.startswith('_OBJC_CLASS_$_'))
