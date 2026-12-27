"""flights.py TRACE: bytes each connection sent toward the relay, grouped where 60 ms pass without any (times and sizes only)"""
import sys, collections
g=collections.OrderedDict()
for l in open(sys.argv[1]):
    t,k,n=l.split("\t"); t=int(t); n=int(n)
    if not k.endswith(">"): continue
    r=g.setdefault(k,[])
    if r and t-r[-1][1]<60: r[-1][1]=t; r[-1][2]+=n; r[-1][3]+=1
    else: r.append([t,t,n,1])
t0=min(r[0][0] for r in g.values())
for k,r in g.items():
    big=[x for x in r if x[2]>2500]
    if big: print(k, "; ".join(f"{x[0]-t0}+{x[1]-x[0]} ms {x[2]} B" for x in big))
