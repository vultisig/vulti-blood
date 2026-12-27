import sys,re
exec(open('SCRATCH/mac3/e50/seccheck.py').read().split('for f in sys.argv')[0])
for f in sys.argv[1:]:
    L=open(f).read().splitlines(); steps=[l.split()[2] for l in L if re.match(r'# \d+\.\d+ \d+-',l)]; W=want(steps); T={l.split()[2]:float(l.split()[1]) for l in L if re.match(r'# \d+\.\d+ \d+-',l)}; U=[(float(l.split()[1])) for l in L if l[0]=='U']
    n=b=0; out=[]
    for l in L:
        if not l.startswith('I '): continue
        m=re.match(r'I (\S+)@([\d.]+) \| (.*)',l) or re.match(r'I (\S+)@([\d.]+)()',l); s,d,t=m[1],m[2],m[3]
        if s not in W: continue
        pw,c,k=W[s]; bad=[]
        if any(w.lower()!=(pw or '').lower() for w in re.findall(r'[A-Za-z]+-[A-Za-z]+',t)): bad.append('password')
        if c!=-1 and any(x not in (code(c) if c else set()) for x in [x.replace('Ø','0').replace('O','0') for x in re.findall(r'\b[0-9ØO]{3}\b',t)]): bad.append('code')
        n+=1
        u=min(U,key=lambda u:abs(u-T[s])) if U else 0
        if bad: b+=1; out.append('%s@%s (%s; uncovered %+.0f ms from the change): %s'%(s,d,'+'.join(bad),(u-T[s])*1000,t[:70]))
    print('==',f,'stills',n,'with an old text',b); [print('   ',o) for o in out]
