# ends.py <film.txt> <folder of its pictures> <out>: links the last picture of each step
import sys,os,re
f,d,o=sys.argv[1:]; os.makedirs(o,exist_ok=True); last={}; pic=None; cur=None
for l in open(f):
    p=l.split()
    if l[0]=='P': pic=p[3]; last[p[2]]=pic
    elif re.match(r'# \d+\.\d+ \d+-',l): last.setdefault(p[2],pic)
for s,i in last.items():
    if s!='0' and i is not None: 
        t=o+'/'+s+'.png'
        if os.path.exists(t): os.remove(t)
        os.link(d+'/'+i+'.png',t)
