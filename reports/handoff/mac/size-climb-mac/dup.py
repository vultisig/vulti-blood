"""dup.py <map> [n]: functions of one name with several bodies, and bytes by package, from a link map"""
import re,sys,collections
rows=[];sec=False
secs=[]
for l in open(sys.argv[1],errors='replace'):
    if l.startswith('# Symbols'): sec=True; continue
    if l.startswith('# Dead'): break
    if l.startswith('# Sections'): secs=[]; continue
    if not sec:
        m=re.match(r'0x(\w+)\s+0x(\w+)\s+(\S+)\s+(\S+)',l)
        if m: secs.append((int(m[1],16),int(m[1],16)+int(m[2],16),m[4]))
        continue
    p=l.rstrip('\n').split('\t')
    if len(p)==3 and p[0].startswith('0x'):
        a=int(p[0],16); s=int(p[1],16); n=p[2].split('] ',1)[-1]
        k=next((x[2] for x in secs if x[0]<=a<x[1]),'?')
        rows.append((s,k,n))
tot=collections.Counter(); by=collections.defaultdict(list); pk=collections.Counter()
for s,k,n in rows:
    tot[k]+=s
    if k!='__text': continue
    m=re.match(r'_?"?_?blood\$(?:priv\.\w+\.)?([^$]*)\$',n)
    nm=re.sub(r'_[0-9a-f]{20,}$','',m[1]) if m else n
    by[nm].append(s); pk[nm.split('.')[0]]+=s
print(dict(tot))
N=int(sys.argv[2]) if len(sys.argv)>2 else 40
print('packages',pk.most_common(30))
d=sorted(((sum(v)-max(v),len(v),sum(v),k) for k,v in by.items() if len(v)>1),reverse=True)
print('dup names',len(d),'beyond largest',sum(x[0] for x in d))
for x in d[:N]: print(*x)
