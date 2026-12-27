# alignrow.py <film>: per change: when the other window went (ms from the change), whether the film shows anything new in that step, whether the still 0.2 s after it is right
import sys,re
exec(open('SCRATCH/mac3/e50/seccheck.py').read().split('for f in sys.argv')[0])
for f in sys.argv[1:]:
    L=open(f).read().splitlines(); S=[(float(l.split()[1]),l.split()[2]) for l in L if re.match(r'# \d+\.\d+ \d+-',l)]; W=want([s for t,s in S]); U=[float(l.split()[1]) for l in L if l[0]=='U']; P=[float(l.split()[1]) for l in L if l[0]=='P']; I={re.match(r'I (\S+)@',l)[1]:l for l in L if l.startswith('I ')}
    r=[]
    for n,(t,s) in enumerate(S):
        e=S[n+1][0] if n+1<len(S) else t+1; new=any(t-.003<=p<e for p in P); u=min(U,key=lambda u:abs(u-t))-t if U else 9
        pw,c,k=W[s]; x=I.get(s,''); bad=any(w.lower()!=(pw or '').lower() for w in re.findall(r'[a-z]+-[A-Z]+[A-Za-z]*',x.split('|',1)[-1])) or (c!=-1 and any(q not in (code(c) if c else set()) for q in [q.replace('Ø','0').replace('O','0') for q in re.findall(r'\b[0-9ØO]{3}\b',x.split('|',1)[-1])]))
        r.append((s,round(u*1000),new,'STILL OLD' if bad else 'ok' if '|' in x else 'no still'))
    q=[z for z in r if z[0].split('-',1)[1] not in ('same-again-5','changed-while-hidden','start','end','hidden','spinner-off','spinner-on')]
    print('==',f,'changes',len(q),'| film shows nothing new in',[z for z in q if not z[2]],'| still old in',[z for z in q if z[3]=='STILL OLD'],'| went between',min(z[1] for z in q),'and',max(z[1] for z in q))
