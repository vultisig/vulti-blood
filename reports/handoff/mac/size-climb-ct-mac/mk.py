import sys; sys.path.insert(0,'SCRATCH/mac3/e102'); import os; os.chdir('SCRATCH/mac3/e102')
from fd import *
for t in sys.argv[1:]:
    p=get(t); o=open(f'tr/{t}.fn','w')
    d={}
    for x in p.syms:
        if x[1] and x[0] in p.ins: d.setdefault(short(x[2]),x[0])
    for l in open('tr/fns.txt'):
        a,b=l.split()
        if b in d: print(a,hex(d[b]),file=o)
        else: print(t,'has no',b)
