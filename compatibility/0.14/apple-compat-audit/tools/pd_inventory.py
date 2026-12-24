#!/usr/bin/env python3
"""Read-only inventory of frameworks/dylibs in a PureDarwin ext4 root image via debugfs."""
import subprocess, sys, struct, json, hashlib
IMG = sys.argv[1]
def ls(path):
    out = subprocess.run(['/sbin/debugfs','-R',f'ls -p {path}',IMG],capture_output=True,text=True).stdout
    res=[]
    for line in out.splitlines():
        p=line.split('/')
        if len(p)>=6 and p[5] not in ('.','..',''):
            res.append({'name':p[5],'mode':p[2],'size':int(p[4]) if p[4].isdigit() else 0})
    return res
def stat(path):
    return subprocess.run(['/sbin/debugfs','-R',f'stat {path}',IMG],capture_output=True,text=True).stdout
def resolve(path, depth=0):
    st=stat(path)
    if 'Type: symlink' in st and depth<8:
        tgt=[l.split('Fast link dest:',1)[1].strip().strip('"') for l in st.splitlines() if 'Fast link dest:' in l][0]
        import posixpath
        np = tgt if tgt.startswith('/') else posixpath.normpath(posixpath.join(posixpath.dirname(path), tgt))
        return resolve(np, depth+1)
    return path
def dump(path):
    return subprocess.run(['/sbin/debugfs','-R',f'cat {resolve(path)}',IMG],capture_output=True).stdout
def magic(b):
    if len(b)<4: return 'empty'
    m=b[:4]
    if m in (b'\xcf\xfa\xed\xfe',): return 'macho64'
    if m in (b'\xca\xfe\xba\xbe',b'\xbe\xba\xfe\xca',b'\xca\xfe\xba\xbf'): return 'fat'
    if b.startswith(b'#!'): return 'script'
    return 'other:'+m.hex()
def install_name_and_exports(b):
    # minimal Mach-O 64 parser: LC_ID_DYLIB, LC_REEXPORT_DYLIB, symtab external defined count
    try:
        magic_,cputype,cpusub,filetype,ncmds,sizeofcmds,flags,res=struct.unpack_from('<IiiIIIII',b,0)
    except Exception: return None
    off=32; idn=None; reexp=[]; nexports=None; deps=[]
    LC_ID_DYLIB=0xD; LC_LOAD_DYLIB=0xC; LC_REEXPORT_DYLIB=0x1f|0x80000000; LC_LOAD_WEAK=0x18|0x80000000; LC_SYMTAB=2
    symoff=nsyms=stroff=None; exports=[]
    for i in range(ncmds):
        cmd,sz=struct.unpack_from('<II',b,off)
        if cmd in (LC_ID_DYLIB,LC_LOAD_DYLIB,LC_REEXPORT_DYLIB,LC_LOAD_WEAK):
            noff=struct.unpack_from('<I',b,off+8)[0]
            name=b[off+noff:off+sz].split(b'\0')[0].decode('utf8','replace')
            if cmd==LC_ID_DYLIB: idn=name
            elif cmd==LC_REEXPORT_DYLIB: reexp.append(name)
            else: deps.append(name)
        if cmd==LC_SYMTAB:
            symoff,nsyms,stroff,strsize=struct.unpack_from('<IIII',b,off+8)
        off+=sz
    if symoff is not None:
        nexports=0
        for i in range(nsyms):
            n_strx,n_type,n_sect,n_desc,n_value=struct.unpack_from('<IBBHQ',b,symoff+16*i)
            if (n_type & 0x0e) and (n_type & 0x01) and not (n_type & 0xe0):
                # N_EXT and not N_STAB; defined (not N_UNDF=0) ; count reexport (N_INDR=0xa) too
                if (n_type & 0x0e)!=0x0:
                    nexports+=1
                    e=b.index(b'\0',stroff+n_strx)
                    exports.append(b[stroff+n_strx:e].decode('utf8','replace'))
    return {'install_name':idn,'reexports':reexp,'defined_external_symbols':nexports,'exports':sorted(exports),'filetype':filetype}
inv={'image':IMG,'frameworks':{},'private_frameworks':{},'usr_lib':[],'swift':[]}
for key,base in (('frameworks','/System/Library/Frameworks'),('private_frameworks','/System/Library/PrivateFrameworks')):
    for e in ls(base):
        if not e['name'].endswith('.framework'): continue
        fw=e['name'][:-10]
        contents=ls(f'{base}/{e["name"]}')
        # find binary
        names=[c['name'] for c in contents]
        binpath=None
        if 'Versions' in names:
            vers=ls(f'{base}/{e["name"]}/Versions')
            vnames=[v['name'] for v in vers if v['name'] not in ('Current',)]
            for v in vnames:
                inner=[c['name'] for c in ls(f'{base}/{e["name"]}/Versions/{v}')]
                if fw in inner: binpath=f'{base}/{e["name"]}/Versions/{v}/{fw}'; break
        elif fw in names:
            binpath=f'{base}/{e["name"]}/{fw}'
        rec={'path':f'{base}/{e["name"]}','entries':names,'binary':binpath}
        if binpath:
            # follow? debugfs cat on symlink returns target? check mode
            b=dump(binpath)
            rec['size']=len(b); rec['magic']=magic(b)
            if rec['magic'] in ('macho64',):
                rec.update(install_name_and_exports(b) or {})
            rec['sha256']=hashlib.sha256(b).hexdigest()[:16]
        inv[key][fw]=rec
for e in ls('/usr/lib'):
    if e['name'].endswith('.dylib') or '.dylib' in e['name']:
        inv['usr_lib'].append(e)
for e in ls('/usr/lib/swift'):
    if '.dylib' in e['name']:
        inv['swift'].append(e)
json.dump(inv,open(sys.argv[2],'w'),indent=1)
