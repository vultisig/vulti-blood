# glyphcheck.py <film.txt> <folder>: every different picture of a step against the step's last one and the last one of the step before:
# pixels that are neither. Then the time from the change to the last picture.
import sys,re,os,subprocess
from collections import OrderedDict
import zlib,struct
f,d=sys.argv[1:3]
S=OrderedDict();t0={};cur=None;pic=None
for l in open(f):
    p=l.split()
    if re.match(r'# \d+\.\d+ \d+-',l): cur=p[2]; t0[cur]=float(p[1]); S[cur]=[]
    elif l[0]=='P' and p[2]!='0': S.setdefault(p[2],[]).append((float(p[1]),int(p[3])))
prev=None;tot=0;odd=[];late=[]
jobs=[]
for s,v in S.items():
    if not v: continue
    last=v[-1][1]
    if s in t0: late.append((v[-1][0]-t0[s],s,len(v)))
    for t,i in v[:-1]:
        if prev is not None: jobs.append((s,round((t-t0[s])*1000),i,prev,last))
    prev=last
open(d+'/jobs.txt','w').write('\n'.join('%s %d %d %d %d'%j for j in jobs))
late.sort(reverse=True); print(f,'steps',len(S),'pictures between two states',len(jobs),'| longest until the last picture of a step',['%.0f ms %s (%d)'%(a*1000,s,n) for a,s,n in late[:6]])
