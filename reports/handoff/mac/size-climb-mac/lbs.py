import statistics as s,collections
d=collections.defaultdict(list)
for l in open('SCRATCH/e100/lb.tsv'):
    z,t,n,a,b=l.rstrip('\n').split('\t'); d[z,n,t].append(float(b))
for (z,n,t) in list(d):
    if t!='base': continue
    b=d[z,n,t]; print(z,n[:40].ljust(40),len(b),'%.3f'%s.median(b),*('%s %.3f %+.1f%% (low tenth %+.1f%%)'%(k,s.median(d[z,n,k]),100*(s.median(d[z,n,k])/s.median(b)-1),100*(s.quantiles(d[z,n,k],n=10)[0]/s.quantiles(b,n=10)[0]-1)) for k in('p','q','fsmall') if d[z,n,k]))
