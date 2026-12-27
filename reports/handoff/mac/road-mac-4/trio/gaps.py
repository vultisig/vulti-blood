import re,sys
from pathlib import Path
def read(p):
    out=[]
    for l in open(p):
        m=re.match(r'(ok|FAIL)\s+(.*?)\s+\[(\w+)\]\s+@(\d+)',l)
        if m: out.append((m[1],m[2],m[3],int(m[4])))
    return out
print("run vault    lock->drop  code up->drop  drop->C open  C open->B open   (ms)")
allg=[]
for run in sys.argv[1:]:
    for v in ("name-renamed","three-made","two-added"):
        C=read(f"{run}/log/{v}C.txt"); B=read(f"{run}/log/{v}B.txt")
        i=next(k for k,x in enumerate(C) if x[1].startswith("drop open.png"))
        lock=max(x[3] for x in C[:i] if x[1]=="press Lock")
        drop=C[i][3]
        o=next((x for x in C[i:] if x[1]=="wait unlocked"),None)
        j=next(k for k,x in enumerate(B) if x[1].startswith("savekey open.png"))
        bo=next((x for x in B[j:] if x[1]=="wait unlocked"),None)
        f=sum(x[0]=="FAIL" for x in B+C)
        allg.append(drop-lock)
        print(f"{Path(run).name[-1]}   {v:13}{drop-lock:6}{drop-B[j][3]:12}{o[3]-drop:14}{bo[3]-o[3]:14}   FAIL {f}")
print("at or under 66 ms:",sum(g<=66 for g in allg),"of",len(allg), sorted(allg))
