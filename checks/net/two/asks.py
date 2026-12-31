"""asks.py VULTI_UI VAULT NEW_FOLDER N GAP MODE [noshare] [MOST]: two devices of a TEST vault (make.py), linked; b locks and asks for a code N times, GAP s apart; a shows and shares it.
Every connection that either opens stands between the asks, by one clock: a session that is made anew for no reason is seen. The first ask after the lock is not judged.
FIRST=4: seconds from the lock to the first ask. Exit 1 when a later one took more than MOST ms (500). By relays of its own: ../iroh/app/pair.sh, as together.py."""
import os,pathlib,shutil,subprocess,sys,time,threading
ui,vault,new,N,G,mode=sys.argv[1],pathlib.Path(sys.argv[2]),pathlib.Path(sys.argv[3]),int(sys.argv[4]),float(sys.argv[5]),sys.argv[6]; new.mkdir(); share="noshare" not in sys.argv; FIRST=float(os.environ.get("FIRST","4"))
t0=int(time.time()*1000)+2500; at=lambda s:f"at\t{t0+int(s*1000)}"; M="ada@mail.example · 2FA"
O=["wait\tlocked\t8\ndrop\t/x/picture.png\nwait\temergencyopen\t20\ntype\tVault name\tblood test one\npress\tOpen\nwait\tunlocked\t10"]; A=O+[];B=O+[at(8),"lock","wait\tlocked\t5"]; F=8+FIRST
for i in range(N): s=F+G*i; B+=[at(s),"state","browser\t/x/query.json","browser\t/x/used.json"]; A+=[at(s-.3),f"expect\t{M}\t5"]+(["press\tShare","sleep\t4","press\tDone"] if share else [])
A+=[at(F+G*N),"end"];B+=[at(F+G*N),"end"]; out=[]; L=threading.Lock()
def rd(p,w):
    for l in p.stdout:
        with L: out.append((time.time()*1000-t0,w,l.decode(errors="replace").rstrip()))
T=[];ps=[]
for w,x in(("a",A),("b",B)):
    shutil.copytree(vault/w,new/w); (new/f"{w}.txt").write_text("\n".join(x)+"\n")
    p=subprocess.Popen([ui,"walk",str(new/w),str(new/f"{w}.txt")],stdout=subprocess.PIPE,stderr=subprocess.STDOUT,env={**os.environ,"VULTI_NET":mode,"VULTI_THREADS":"1","VULTI_STAMPS":"1","VULTI_NAME":f"Mac {w.upper()}","VULTI_XFER":str(new/w/"kit"),"VULTI_LINK":str(new/"no")}); ps.append(p); t=threading.Thread(target=rd,args=(p,w)); t.start(); T.append(t)
for t in T:t.join()
d=[];q=None
for t,w,l in sorted(out):
    s=l.rsplit("@",1); ms=int(s[1])-t0 if len(s)>1 and s[1].isdigit() else t
    if "road:" in l or "relay:" in l or "session" in l: print(f"{t/1000:7.2f} {w}   {l[:110]}")
    elif l.startswith("ok   state"): q=ms; print(f"{ms/1000:7.2f} {w} ASK")
    elif f"expect {M}" in l: d.append(ms-(q or 0)); print(f"{ms/1000:7.2f} {w} SHOWN, {ms-(q or 0)} ms {l[:4]}")
most=next((int(a) for a in sys.argv[7:] if a.isdigit()),500); bad=[x for x in d[1:] if x>most] if len(d)==N else ["not all were shown"]
print(f"asks: {'FAILED' if bad else 'ok'}: {len(d)} of {N} shown, ms: {d}; over {most} after the first: {len(bad)}"); sys.exit(bool(bad))
