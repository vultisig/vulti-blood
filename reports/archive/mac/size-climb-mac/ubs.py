import statistics as s,collections
d=collections.defaultdict(list)
for l in open('SCRATCH/e100/ub.tsv'):
    f=l.split('\t')
    if len(f)==7 and float(f[3])>0 and float(f[5])>1000: d[f[0],f[1]].append([float(x) for x in f[2:]])
b={}
for (z,t),v in sorted(d.items(),key=lambda x:x[0][1]!="base"):
    m=[s.median(c) for c in zip(*v)]; lo=[min(c) for c in zip(*v)]
    if t=='base': b[z]=(m,lo)
    print(z,t.ljust(7),'n',len(v),'load %.1f'%m[0],*('%s %.1f %+.1f%% (min %.1f %+.1f%%)'%(k,m[i],100*(m[i]/b[z][0][i]-1),lo[i],100*(lo[i]/b[z][1][i]-1)) for i,k in((1,'list'),(2,'settled'),(3,'Minstr'),(4,'Mcyc'))))
