"""flag.py <tag>...: per operation the instructions whose next instruction, address or division differs between two secrets"""
import sys,os,glob,collections; sys.path.insert(0,'SCRATCH/mac3/e102'); D='SCRATCH/mac3/e102'; os.chdir(D)
from fd import *
def load(f):
    d={}
    for l in open(f):
        a,c,n,e,v=l.split(); d[int(a,16)]=(c,n,e,v)
    return d
def flags(tag,op):
    fs=sorted(glob.glob(f'tr/o/{tag}.{op}.[0-9][0-9][0-9]')); R=[load(f) for f in fs]; out={}
    p=get(tag); pcs=set().union(*R)
    for a in pcs:
        v=[r.get(a) for r in R]
        k=set()
        if any(x is None for x in v) or len({x[0] for x in v if x})>1: k.add('count')
        w=[x for x in v if x]
        t=p.ins.get(a,''); br=t.startswith(('b.','cb','tb','br','blr'))
        if len({x[1] for x in w})>1 and br: k.add('branch')
        if len({x[2] for x in w})>1: k.add('address')
        if len({x[3] for x in w})>1: k.add('division')
        if k: out[a]=k
    return len(R),len(pcs),out
if __name__=='__main__':
    ops=open('tr/ops.txt').read().split()
    for op in ops:
        for tag in sys.argv[1:]:
            n,m,o=flags(tag,op); p=get(tag); c=collections.OrderedDict()
            for a in sorted(o):
                if o[a]&{'branch','address','division'}:
                    x,_=p.at(a)
                    if 'std.rt.pool_env' in x[2] or (short(x[2])=='_malloc.stub' and not o[a]&{'branch','division'}): continue  # reads the process's own arguments, whose length the system varies
                    c.setdefault(re.sub(r'_[0-9a-f]{20,}$','',short(x[2])),collections.Counter()).update(o[a]&{'branch','address','division'})
            print(f'{op} | {tag} | secrets {n} | instructions run {m} | places {sum(sum(v.values()) for v in c.values())} |','; '.join(f"{f}: {', '.join(f'{k} {i}' for k,i in v.items())}" for f,v in sorted(c.items())) or 'none')
