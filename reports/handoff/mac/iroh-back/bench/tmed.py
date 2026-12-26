import sys,collections
d=collections.defaultdict(list)
for l in open(sys.argv[1]):
    k,r,load,n,w,ms=l.rstrip('\n').split('\t'); d[(int(n),w,k)].append((float(ms),float(load)))
for q in sorted(d): v=sorted(x[0] for x in d[q]); print(*q,'| median',round(v[len(v)//2]) if len(v)%2 else round((v[len(v)//2-1]+v[len(v)//2])/2),'|',[round(x) for x in v],'loads',[x[1] for x in d[q]])
