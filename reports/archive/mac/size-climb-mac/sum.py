"""sum.py <base> <other> ...: medians over speed/<tag>-<round>/results.tsv, and the change against the first"""
import sys,glob,statistics as s,collections
E='SCRATCH/e100/speed/'
tags=sys.argv[1:]; d={t:collections.defaultdict(list) for t in tags}
for t in tags:
    for f in glob.glob(E+t+'-[0-9]*/results.tsv'):
        for l in open(f):
            _,r,ld,n,name,ms=l.rstrip('\n').split('\t'); d[t][(int(n),name)].append(float(ms))
print('runs',{t:len(next(iter(d[t].values()))) for t in tags})
for k in d[tags[0]]:
    if k[1].endswith((', window',', longest')): continue
    b=s.median(d[tags[0]][k]); o=[s.median(d[t][k]) for t in tags[1:]]
    print(k[0],k[1][:52].ljust(52),'%9.3f'%b,*('%9.3f %+6.1f%%'%(x,100*(x-b)/b if b else 0) for x in o),'  min',*('%.3f'%min(d[t][k]) for t in tags))
