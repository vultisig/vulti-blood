"""big.py RUN...: one way, ms: when the side that sent it says so -> when the other has it, for messages of 1 kB and up (both logs are of one clock)"""
import re, sys
W="SCRATCH/mac3/e43/runs/" if len(sys.argv)<2 or not sys.argv[1].startswith("/") else sys.argv.pop(1)
def msgs(f, d):
    out=[]
    for l in open(f):
        m=re.match(r"\[vulti\] (\d+):(\d+):(\d+\.\d+) "+d+r" (\w+), (\d+) bytes", l)
        if m: out.append((m[4], int(m[5]), (int(m[1])*3600+int(m[2])*60+float(m[3]))*1000))
    return out
for n in sys.argv[1:]:
    row=[]
    for x,y in (("A","B"),("B","A")):
        got=msgs(f"{W}{n}-{y}.log","<-")
        for k,s,t in msgs(f"{W}{n}-{x}.log","->"):
            i=next((i for i,g in enumerate(got) if g[0]==k and g[1]==s and g[2]>=t), None)
            if i is None: continue
            g=got.pop(i)
            if s>=1000: row.append(f"{x}>{y} {k} {s}: {g[2]-t:.0f}")
    q=sum("fingerprints differ when quiet" in l for k in "AB" for l in open(f"{W}{n}-{k}.log"))
    print(n, "|", "; ".join(row), "| fingerprints differ when quiet:", q)
