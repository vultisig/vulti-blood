import re,sys,os
R='/private/tmp/claude-501/s/599319929471/scratchpad/mac3/a4/runs/'
rows=[x.split() for x in open(sys.argv[1]) if x.strip()]
def base(l): return int(re.search(r'at (\d+) started',l[0]).group(1))
def at(l,pat,nth=0,start=False):
    h=[x for x in l if pat in x and re.match(r' *\d+  ',x)]
    if len(h)<=nth: return None
    t=base(l)+int(h[nth].split()[0])
    if start: t-=int(re.search(r'  (\d+) ms ',h[nth]).group(1))
    return t
def seen(l,after,pat):   # first "-> delta"/"<- delta" lines carry clock time, not uptime; the probe's own wait is what is used
    pass
out={}
for r in rows:
    k,m,n=r[:3]; load=r[4]
    a,b=[open(f'{R}is-{k}-{m}-{n}-{x}.log').read().split('\n') for x in 'AB']
    d=lambda x,y:'-' if None in(x,y) else y-x
    c=[int(x) for x in re.findall(r'connected over tailcat, (\d+) ms','\n'.join(b))]
    p=re.findall(r'tailcat path: (\w+)','\n'.join(b))+['|']+re.findall(r'linked Test Mac \w \((\w+)\)','\n'.join(b))+['|']+re.findall(r'linked Test Mac \w \((\w+)\)','\n'.join(a))
    f=sum('  FAIL' in x or 'STOPPED BY' in x for x in a+b)
    v=[c[0] if c else '-',d(at(b,'drop unlockm',0,True),at(b,'wait unlocked')),d(at(a,'press Save',0,True),at(b,'waitentries 3')),d(at(b,'press Save',0,True),at(a,'waitentries 4')),d(at(b,'press Save',1,True),at(a,'waitentry copper'))]
    out.setdefault((k,m),[]).append((v,load,f)); print(k,m,n,'load',load,v,'fails',f,'paths',*p)
print('\nmedians: connected | code read→B open | A saves→B has it | B saves→A has it | B edits→A has it')
for q,v in out.items():
    print(*q,[sorted(x[0][i] for x in v if x[0][i]!='-')[len(v)//2] for i in range(5)],'loads',[x[1] for x in v])
