"""parts.py VULTI_UI VAULT NEW_FOLDER N MODE [strace]: two devices of a TEST vault on one machine, linked: N logins from press to seen, then N codes from ask to shown, by one clock.
strace: every write, fsync, rename and packet of both with its time, in NEW_FOLDER/a.st and b.st. With fsync.c preloaded (FSYNC_US) the disk is slower than it is."""
import os,pathlib,shutil,subprocess,sys,time,statistics as st
ui,vault,new,N,mode=sys.argv[1],pathlib.Path(sys.argv[2]),pathlib.Path(sys.argv[3]),int(sys.argv[4]),sys.argv[5]; tr='strace' in sys.argv; new.mkdir()
t0=int(time.time()*1000)+3000; at=lambda s:f"at\t{t0+int(s*1000)}"
O="wait\tlocked\t8\ndrop\t/x/picture.png\nwait\temergencyopen\t20\ntype\tVault name\tblood test one\npress\tOpen\nwait\tunlocked\t10\n"
A=[O.strip()];B=[O.strip()]
for i in range(N):
    s=12+5*i; A+=[at(s),"nav\tadd","sleep\t0.8",f"type\t#0\ta{i}.example","type\t#1\tzed",f"type\t#2\tTest-a{i}!x","press\tSave"]; B+=[at(s+.5),f"waitentry\ta{i}.example\tTest-a{i}!x\t4"]
L=12+5*N+4; M="ada@mail.example · 2FA"; B+=[at(L-3),"lock","wait\tlocked\t5"]
for i in range(N): s=L+8*i; B+=[at(s),"state","browser\t/x/query.json","browser\t/x/used.json"]; A+=[at(s-.3),f"expect\t{M}\t5","press\tShare","sleep\t4","press\tDone"]
A+=["end"];B+=[at(L+8*N),"end"]; ps=[]
for w,x in(("a",A),("b",B)):
    shutil.copytree(vault/w,new/w); (new/f"{w}.txt").write_text("\n".join(x)+"\n"); c=[ui,"walk",str(new/w),str(new/f"{w}.txt")]
    if tr: c=["strace","-f","-ttt","-s","24","-e","trace=network,write,writev,rename,renameat,renameat2,fsync,fdatasync,unlink,unlinkat,openat","-o",str(new/f"{w}.st")]+c
    ps.append(subprocess.Popen(c,stdout=open(new/f"{w}.log","wb"),stderr=subprocess.STDOUT,env={**os.environ,"VULTI_NET":mode,"VULTI_THREADS":"1","VULTI_STAMPS":"1","VULTI_NAME":f"Mac {w.upper()}","VULTI_XFER":str(new/w/"kit"),"VULTI_LINK":str(new/"no")}))
for p in ps:p.wait()
def rows(w):
    r=[]
    for l in (new/f"{w}.log").read_text(errors="replace").splitlines():
        if l[:5] in("ok   ","FAIL ") and "  @" in l: r.append((l.split("    [")[0],int(l.rsplit("@",1)[1])))
    return r
a,b=rows("a"),rows("b"); press=[a[i-1][1] for i,(l,t) in enumerate(a) if "press Save" in l]; saved=[t for l,t in a if "press Save" in l]; seen=[(l[:2],t) for l,t in b if "waitentry" in l]
d=[(t-p) for p,(k,t) in zip(press,seen) if k=="ok"]; ask=[t for l,t in b if l.startswith("ok   state")]; q=[t for l,t in b if "used.json" in l]; sh=[(l[:2],t) for l,t in a if "expect ada" in l]; e=[t-p for p,(k,t) in zip(ask,sh) if k=="ok"]
f=lambda n,v:print(f"{n}: {len(v)} of {N}, median {st.median(v) if v else '-'} ms, all {v}")
f("saved to seen",d); f("  of it the press itself (Save's line)",[s-p for p,s in zip(press,saved)]); f("asked to shown",e); f("  of it the asking line",[y-x for x,y in zip(ask,q)])
