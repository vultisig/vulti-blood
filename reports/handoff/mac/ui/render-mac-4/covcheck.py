# covcheck.py <film> ...: with <film minus .txt>.cov: how long another text than the step's was shown while the window was NOT covered (from the later of change and uncovering)
import sys,re
src=open('SCRATCH/mac3/e50/seccheck.py').read().split('for f in sys.argv')[0]; exec(src)
for f in sys.argv[1:]:
    cov=[tuple(map(float,l.split())) for l in open(f[:-4]+'.cov')]
    T={};ev=[]
    for l in open(f):
        l=l.rstrip('\n')
        if l.startswith('T '): i,t=l[2:].split(' | ',1) if ' | ' in l else (l[2:].strip(' |'),''); T[int(i)]=t
        elif l.startswith('P '): p=l.split(); ev.append((float(p[1]),'P',int(p[3])))
        elif re.match(r'# \d+\.\d+ \d+-',l): p=l.split(); ev.append((float(p[1]),'S',p[2]))
    ev.sort(key=lambda e:(e[0],e[1]=='P')); W=want([e[2] for e in ev if e[1]=='S'])
    def bad(i,s):
        pw,c,k=W[s]; t=T.get(i,'')
        if any(w.lower()!=(pw or '').lower() for w in re.findall(r'[A-Za-z]+-[A-Za-z]+',t)): return True
        if c==-1: return False
        ok=code(c) if c is not None else set()
        return any(x not in ok for x in [x.replace('Ø','0').replace('O','0') for x in re.findall(r'\b[0-9ØO]{3}\b',t)])
    cur=pic=None;t0=0;res=[]
    for n,(t,k,x) in enumerate(ev):
        if k=='S': cur=x;t0=t
        else: pic=x
        if cur is None or pic is None or not bad(pic,cur): continue
        a,b=t,(ev[n+1][0] if n+1<len(ev) else t)
        # parts of a..b outside every covered time (front needs some 0.15 s to come: covered from start+0.3 on)
        for (c0,c1),nx in zip(cov,cov[1:]+[(1e18,0)]):
            lo=max(a,c1);hi=min(b,nx[0]+.3)
            if hi>lo: res.append((hi-max(t0,c1),cur,'uncovered %.0f ms after the change'%((c1-t0)*1000) if c1>t0 else 'in sight when it changed'))
    res.sort(reverse=True); print(f,'uncoverings',len(cov),'| old text in sight for at most',['%.0f ms %s (%s)'%(a*1000,s,w) for a,s,w in res[:5]])
