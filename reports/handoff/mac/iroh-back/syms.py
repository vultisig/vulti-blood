"""syms.py NAME=ARCHIVE...: every external symbol DEFINED in each static library (arm64), read from the Mach-O tables of every member
(nm stops at members that also carry LLVM 23 bitcode). Says which names two libraries both define, and which a library defines twice."""
import struct,sys,collections
def members(d):
    assert d[:8]==b'!<arch>\n'; p=8
    while p+60<=len(d):
        name=d[p:p+16].decode().strip(); size=int(d[p+48:p+58]); b=p+60; body=b
        if name.startswith('#1/'): n=int(name[3:]); name=d[b:b+n].rstrip(b'\0').decode(); body=b+n
        yield name,d[body:b+size]; p=b+size+(size&1)
def syms(m):
    """(defined, undefined, common)"""
    if m[:4]!=b'\xcf\xfa\xed\xfe': return None
    n=struct.unpack_from('<I',m,16)[0]; o=32; D=[];U=[]
    for _ in range(n):
        c,s=struct.unpack_from('<II',m,o)
        if c==2:
            so,ns,st,_z=struct.unpack_from('<4I',m,o+8)
            for i in range(ns):
                x,t,sect,desc,v=struct.unpack_from('<IBBHQ',m,so+16*i)
                if t&0xe0 or not t&1: continue          # debug, or local
                e=m.index(b'\0',st+x); nm=m[st+x:e].decode('utf-8','replace')
                k=t&0x0e
                if k==0 and v==0: U.append(nm)
                else: D.append((nm,'private' if t&0x10 else 'weak' if desc&0x80 else 'common' if k==0 else 'strong'))
        o+=s
    return D,U
out={}
for a in sys.argv[1:]:
    n,p=a.split('=',1); defs=collections.defaultdict(list); und=set(); objs=odd=0
    for name,m in members(open(p,'rb').read()):
        r=syms(m)
        if r is None:
            if not name.startswith('__.SYMDEF'): odd+=1; print('   not Mach-O:',name)
            continue
        objs+=1
        for s,k in r[0]: defs[s].append((name,k))
        und|=set(r[1])
    out[n]=(defs,und); twice={s:v for s,v in defs.items() if len(v)>1}
    kinds=collections.Counter(k for v in defs.values() for _,k in v)
    print(f'{n}: {objs} objects, {len(defs)} external names defined {dict(kinds)}, defined twice inside it: {len(twice)}', list(twice.items())[:3])
ns=list(out)
for i,a in enumerate(ns):
    for b in ns[i+1:]:
        c=sorted(set(out[a][0])&set(out[b][0])); print(f'defined in both {a} and {b}: {len(c)}',c[:10])
for a in ns:
    for b in ns:
        if a!=b: c=sorted((out[a][1]-set(out[a][0]))&set(out[b][0])); print(f'{a} takes from {b}: {len(c)}',c[:10])
import re
for n in ns:
    d=out[n][0]; rt=[s for s in d if re.search(r'__rust_(alloc|dealloc|realloc|no_alloc|start_panic|panic)|__rdl_|__rg_|rust_eh_personality|rust_panic$|rust_begin_unwind|^_(malloc|free|calloc|realloc|memcpy|memmove|memset|main)$',s)]
    print(f'{n}: allocator/runtime names {len(rt)}',sorted(rt)[:20], '| vn_', sum(s.startswith('_vn_') for s in d), '| ring_core', sum('ring_core' in s for s in d))
