import collections,re
R=[l.rstrip('\n').split('\t') for l in open('SCRATCH/mac3/e85/differences.tsv')][1:]
g=collections.defaultdict(list)
for s,t,e,p,a,b,d in R:
    if t=='light' and not s.endswith('-small'): g[(e,p,a,b)].append(s)
import sys
f=sys.argv[1] if len(sys.argv)>1 else ''
for (e,p,a,b),s in sorted(g.items(),key=lambda k:(-len(k[1]),k[0])):
    if re.search(f,e+' '+p): print(len(s),e[:52],'|',p[:34],'|',a[:70],'->',b[:70],'|',','.join(s[:3]))
