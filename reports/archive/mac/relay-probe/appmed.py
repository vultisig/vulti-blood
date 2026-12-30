import collections, statistics as st, sys
d=collections.defaultdict(list)
for l in open(sys.argv[1]):
    c=l.rstrip("\n").split("\t"); d[c[0].rsplit("-",1)[0]].append([float(x) if x.replace(".","").isdigit() else None for x in c[2:12]])
for k,v in d.items():
    z=list(zip(*v)); print(k,len(v),"load %.0f-%.0f"%(min(z[0]),max(z[0]))," | ".join(f"{n} {st.median(z[i]):.0f} ({min(z[i]):.0f}-{max(z[i]):.0f})" for n,i in (("dial",1),("connected",2),("paired",3),("u.dial",6),("u.conn",7),("u.open",8))))
