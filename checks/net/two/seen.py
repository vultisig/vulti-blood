"""seen.py UI VAULT NEW N MODE: two linked apps; each saves N logins in turn; ms from the press of Save to the login being on the other, by one clock. Run as asks.py. Needs the walk that knows `at` (vulti-wip/two-machines). UI_B: another version on device b."""
import os,pathlib,shutil,subprocess,sys,time,statistics
ui,vault,new,N,mode=sys.argv[1],pathlib.Path(sys.argv[2]),pathlib.Path(sys.argv[3]),int(sys.argv[4]),sys.argv[5]; new.mkdir()
t0=int(time.time()*1000)+2500; at=lambda s:f"at\t{t0+int(s*1000)}"
O=["wait\tlocked\t8\ndrop\t/x/picture.png\nwait\temergencyopen\t20\ntype\tVault name\tblood test one\npress\tOpen\nwait\tunlocked\t10"]; L={"a":O[:],"b":O[:]}
for i in range(N):
    s,o=("ab","ba")[i%2]; t=14+5*i
    L[s]+=[at(t),"nav\tadd",f"type\t#0\ts{i}.example","type\t#1\tzed",f"type\t#2\tSeen pass {i} x","press\tSave"]; L[o]+=[at(t-.5),f"waitentry\ts{i}.example\tSeen pass {i} x\t4.9"]
ps={}
for w in "ab":
    L[w]+=[at(14+5*N),"end"]; shutil.copytree(vault/w,new/w); (new/f"{w}.txt").write_text("\n".join(L[w])+"\n")
    ps[w]=subprocess.Popen([os.environ.get("UI_B",ui) if w=="b" else ui,"walk",str(new/w),str(new/f"{w}.txt")],stdout=open(new/f"{w}.log","wb"),stderr=subprocess.STDOUT,env={**os.environ,"VULTI_NET":mode,"VULTI_THREADS":"1","VULTI_STAMPS":"1","VULTI_NAME":f"Mac {w.upper()}","VULTI_XFER":str(new/w/"kit")})
for p in ps.values(): p.wait()
st=lambda l:int(l.rsplit("@",1)[1]); r={w:(new/f"{w}.log").read_text().splitlines() for w in "ab"}
saved={w:[st(l) for l in r[w] if " press Save" in l] for w in "ab"}; seen={w:[(st(l),l.startswith("ok")) for l in r[w] if " waitentry " in l] for w in "ab"}
d=[]
for i in range(N):
    s,o=("ab","ba")[i%2]; x=seen[o][i//2]; d.append(x[0]-saved[s][i//2] if x[1] else None)
print("seen:",d,"median",statistics.median([x for x in d if x is not None] or [0]))
