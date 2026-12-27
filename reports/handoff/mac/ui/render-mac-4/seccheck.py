# seccheck.py <film>...: for each step, how long after the program said so a picture with another text than the step's was still shown.
import re,sys
def code(n):
    d=n%10; e=n//10%10
    return {'%d%d%d'%(d,(d+3)%10,(d+6)%10),'%d%d%d'%(e,(d+1)%10,(d+5)%10)}
def want(steps):
    pw='alpha-FIRST'; c=1; rev=False; show=True; lock=False; out={}
    for s in steps:
        n=re.sub(r'^\d+-','',s)
        if n in('code-2','code-back-to-2'): c=2
        elif n=='code-3': c=3
        elif n in('code-twice-4-5','same-again-5'): c=5
        elif n=='pw-set-same-length': pw='gamma-SECND'
        elif n=='field-revealed': rev=True
        elif n=='edit-type-X': pw='gamma-SECNDX'
        elif n=='edit-type-YZ': pw='gamma-SECNDXYZ'
        elif n=='field-hidden': rev=False
        elif n=='shown-hidden': show=False
        elif n=='both-shown': show=rev=True
        elif n in('locked','locked-again'): lock=True
        elif n=='opened-other-text': lock=False; pw='delta-THIRD'; c=6
        elif n=='wiped-in-place': pw=''; c=None
        elif n=='set-again': pw='kappa-FORTH'; c=7
        elif n=='code-8-while-spinning': c=8
        elif n=='pw-while-spinning': pw='omega-FIFTH'
        elif n=='dark-and-code-9': c=9
        elif n=='wide-and-code-10': c=10
        elif n=='zoom-125-code-11': c=11
        elif n=='changed-while-hidden': pw='sigma-SIXTH'; c=12
        elif n=='burst': c=-1
        elif n=='burst-ends': c=13
        elif n=='hidden-again': rev=show=False
        elif n=='locked-while-spinner': show=True
        out[s]=(pw if (show or rev) and not lock and pw else None, None if lock else c, (int(rev)+int(show)) if not lock and pw else 0)
    return out
for f in sys.argv[1:]:
    L=open(f).read().splitlines(); T={}; ev=[]
    for l in L:
        if l.startswith('T '): i,t=l[2:].split(' | ',1) if ' | ' in l else (l[2:].strip(' |'),''); T[int(i)]=t
        elif l.startswith('P '): p=l.split(); ev.append((float(p[1]),'P',int(p[3])))
        elif re.match(r'# \d+\.\d+ \d+-',l): p=l.split(); ev.append((float(p[1]),'S',p[2]))
    steps=[e[2] for e in ev if e[1]=='S']; W=want(steps)
    def bad(i,s):
        pw,c,k=W[s]; t=T.get(i,''); r=[]
        words=[w for w in re.findall(r'[A-Za-z]+-[A-Za-z]+',t)]
        if any(w.lower()!=(pw or '').lower() for w in words): r.append('password '+'/'.join(words))
        if c!=-1:
            digs=[x.replace('Ø','0').replace('O','0') for x in re.findall(r'\b[0-9ØO]{3}\b',t)]
            ok=code(c) if c is not None else set()
            if any(x not in ok for x in digs): r.append('code '+' '.join(digs))
        return r
    ev.sort(key=lambda e:(e[0],e[1]=='P')); cur=None; pic=None; t0=None; shown={}
    seq=[]
    for t,k,x in ev:
        if k=='S': cur=x; t0=t; seq.append((t,cur,pic))
        else: pic=x; seq.append((t,cur,pic))
    end=ev[-1][0]+0.5
    res={}
    for n,(t,s,i) in enumerate(seq):
        if s is None or i is None: continue
        till=seq[n+1][0] if n+1<len(seq) else end
        b=bad(i,s); st=[e[0] for e in ev if e[1]=='S' and e[2]==s][0]
        if b: res.setdefault(s,[0,'']); res[s]=[max(res[s][0],till-st),'; '.join(b)]
    print('==',f,'steps',len(steps),[l for l in L if l.startswith('# pictures')])
    worst=sorted(((v[0],k,v[1]) for k,v in res.items()),reverse=True)
    print('   other text than the step\'s shown for at most',['%.0f ms %s (%s)'%(a*1000,k,b) for a,k,b in worst[:6]])
