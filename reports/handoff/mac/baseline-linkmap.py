import sys,re,collections
f=open(sys.argv[1],encoding='latin-1')
sec=None;objs={};sections=[];tot=collections.defaultdict(lambda:collections.Counter());crate=collections.defaultdict(collections.Counter);seen=0
def grp(p):
    if 'libvulti_ffi.a' in p: return 'libvulti_ffi (Rust core)'
    if 'libvulti_blood.a' in p: return 'libvulti_blood (Blood core)'
    if 'libvulti_net.a' in p: return 'libvulti_net (iroh)'
    if 'libtailcat' in p: return 'libtailcat (Go)'
    if 'linker synthesized' in p: return 'linker synthesized'
    if p.endswith('vulti_ffi.o'): return 'Swift: UniFFI bindings (vulti_ffi.swift)'
    if '/Objects-normal/' in p: return 'Swift: app code'
    return 'other: '+p.split('/')[-1]
for l in f:
    l=l.rstrip('\n')
    if l.startswith('# Object files'): sec='o';continue
    if l.startswith('# Sections'): sec='s';continue
    if l.startswith('# Symbols'): sec='y';continue
    if l.startswith('# Dead'): break
    if l.startswith('#'): continue
    if sec=='o':
        m=re.match(r'\[\s*(\d+)\] (.*)',l); objs[int(m[1])]=m[2]
    elif sec=='s':
        a,s,seg,n=l.split('\t'); sections.append((int(a,16),int(s,16),seg.strip(),n.strip()))
    elif sec=='y':
        m=re.match(r'0x([0-9A-F]+)\t0x([0-9A-F]+)\t\[\s*(\d+)\]',l)
        if not m: continue
        a,s,o=int(m[1],16),int(m[2],16),int(m[3])
        if not s: continue
        sc=next((x for x in sections if x[0]<=a<x[0]+x[1]),None)
        if not sc: tot['(no section)'][grp(objs[o])]+=s;continue
        z=sc[3] in('__bss','__common','__noptrbss','__thread_bss')
        tot[(sc[2],sc[3],z)][grp(objs[o])]+=s
        g=grp(objs[o])
        if not z and 'Rust core' in g or not z and 'iroh' in g:
            q=objs[o]; q=re.sub(r'.*\.a[\[(]\d*[\])]?\(?','',q); crate[g][re.split(r'-[0-9a-f]{8,}|\.',q)[0]]+=s
G=collections.Counter();Z=collections.Counter();T=collections.Counter();un=0;segs=collections.Counter()
for (a,s,seg,n) in sections:
    z=n in('__bss','__common','__noptrbss','__thread_bss')
    c=tot[(seg,n,z)]; u=s-sum(c.values())
    if z:
        Z.update(c); continue
    G.update(c); segs[seg]+=s; un+=u
    if n=='__text': T.update(c)
    if u>2000 or u<0: print('unattributed',seg,n,s,u)
print('no section',dict(tot.get('(no section)',{})))
t=sum(G.values())
for k,v in G.most_common(): print(f'{k:45}{v:>12}{v/t*100:6.1f}%  text {T[k]:>10}  zerofill {Z[k]}')
print('sum',t,'unattributed/padding',un,'sections total',sum(segs.values()),dict(segs))
for g,c in crate.items():
    print(g); [print('   ',k,v) for k,v in c.most_common(14)]
if len(sys.argv)>2:
    for k,c in tot.items():
        print(k,dict(c))
