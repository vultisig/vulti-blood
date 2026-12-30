import re
E='SCRATCH/mac3/e104/b/e/'
def f(p):
    on=0; o={}
    for l in open(E+p,errors='replace'):
        if l.startswith('# Symbols'): on=1
        elif l.startswith('# Dead'): break
        elif on and (m:=re.match(r'0x(\w+)\t0x(\w+)\t\[\s*(\d+)\] (_blood\$.*)',l)): o[m[4]]=int(m[2],16)
    return o
A,B=f('map'),f('map.driver')
short=lambda n: re.sub(r'(_+[0-9a-f]{8,}|_poly\w*)*([$][0-9a-f]{32})?$','',n)
names={}
for n in A: names.setdefault(short(n),[]).append(n)
gone=[n for n in B if n not in A]; tw=[n for n in gone if short(n) in names]
print('blood functions with the driver alone',len(gone),sum(B[n] for n in gone),'bytes; a function of the same source name ships too for',len(tw),sum(B[n] for n in tw),'bytes')
own={short(n) for n in gone if short(n) not in names}; print('source names that do not ship at all',len(own))
import collections
c=collections.Counter()
for n in gone:
    if short(n) not in names: c['.'.join(short(n)[7:].split('.')[:2])]+=B[n]
print(c.most_common(16)); print([short(n) for n in tw[:12]])
