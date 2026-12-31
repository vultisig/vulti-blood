"""faults.py VULTI_UI VAULT NEW_FOLDER MODE [CASE,CASE ...]: two linked apps, and a way between them that goes wrong while a login is saved, and while a code is asked for.
For each case: the way changes; half a second later one device saves (or asks); the way is good again after its seconds. Said: from the press to seen (shown), and from
the moment the way was good again. NEVER: not within 40 s of that. Run by both.sh ... faults, whose relays look at the file $WAY. Test vaults alone."""
import json,os,pathlib,shutil,subprocess,sys,threading,time
ui,vault,new,mode=sys.argv[1],pathlib.Path(sys.argv[2]),pathlib.Path(sys.argv[3]),sys.argv[4]; new.mkdir(); W=os.environ["WAY"]; D=float(os.environ.get("DELAY",0) or 0)
CASES={"good":({},1),"cut3":({"gone":"cut"},3),"cut30":({"gone":"cut"},30),"silent3":({"gone":"silent"},3),"silent30":({"gone":"silent"},30),"slow":({"ms":D+400},20),"lossy":({"lost":.2},20),"narrow":({"kbit":64},20)}
names=sys.argv[5].split(",") if sys.argv[5:] and sys.argv[5]!="all" else list(CASES); AFTER=40
def way(d): open(W+".new","w").write(json.dumps({"ms":D,**d})); os.replace(W+".new",W)
way({}); t0=time.time()+3; at=lambda s:f"at\t{int((t0+s)*1000)}"
O="wait\tlocked\t8\ndrop\t/x/picture.png\nwait\temergencyopen\t20\ntype\tVault name\tblood test one\npress\tOpen\nwait\tunlocked\t10"; A,B=[O],[O]; plan=[]; t=14.0
for i,n in enumerate(names):
    d,long=CASES[n]; plan+=[("save",n,t,long,d)]; s,o=((A,B),(B,A))[i%2]
    s+=[at(t+.5),"nav\tadd",f"type\t#0\tf{i}.example","type\t#1\tzed",f"type\t#2\tFault pass {i} x","press\tSave"]; o+=[at(t+.4),f"waitentry\tf{i}.example\tFault pass {i} x\t{long+AFTER}"]; t+=long+AFTER+8
B+=[at(t),"lock","wait\tlocked\t5"]; t+=5; M="ada@mail.example · 2FA"
for i,n in enumerate(names):
    d,long=CASES[n]; plan+=[("ask",n,t,long,d)]
    A+=[at(t+.4),f"expect\t{M}\t{long+AFTER}","press\tShare","sleep\t2","press\tDone"]; B+=[at(t+.5),"state","browser\t/x/query.json","browser\t/x/used.json"]; t+=long+AFTER+8
A+=[at(t),"end"]; B+=[at(t),"end"]; ps=[]
for w,x in (("a",A),("b",B)):
    shutil.copytree(vault/w,new/w); (new/f"{w}.txt").write_text("\n".join(x)+"\n")
    ps.append(subprocess.Popen([os.environ.get("UI_B",ui) if w=="b" else ui,"walk",str(new/w),str(new/f"{w}.txt")],stdout=open(new/f"{w}.log","wb"),stderr=subprocess.STDOUT,env={**os.environ,"VULTI_NET":mode,"VULTI_THREADS":"1","VULTI_STAMPS":"1","VULTI_NAME":f"Mac {w.upper()}","VULTI_XFER":str(new/w/"kit"),"VULTI_LINK":str(new/"no")}))
back={}
for kind,n,when,long,d in plan:
    time.sleep(max(0,t0+when-time.time())); way(d); time.sleep(max(0,t0+when+long-time.time())); way({}); back[kind,n]=time.time()*1000
for p in ps: p.wait()
r={w:[(l,int(l.rsplit("@",1)[1])) for l in (new/f"{w}.log").read_text(errors="replace").splitlines() if l[:5] in ("ok   ","FAIL ") and "  @" in l] for w in "ab"}; nth=lambda w,x:[(l.startswith("ok"),t) for l,t in r[w] if x in l]
saves={w:[r[w][i-1][1] for i,(l,_) in enumerate(r[w]) if " press Save" in l] for w in "ab"}; seen={w:nth(w,"waitentry") for w in "ab"}; asked=[t for ok,t in nth("b"," state")]; shown=nth("a","expect ada"); bad=0
for i,(kind,n,when,long,d) in enumerate(plan):
    j=i%len(names); s,o=("ab","ba")[j%2]
    try: press,(ok,t)=(saves[s][j//2],seen[o][j//2]) if kind=="save" else (asked[j],shown[j])
    except IndexError: print(f"{mode} {kind} {n}: NOT RUN"); bad+=1; continue
    bad+=not ok; print(f"{mode} {kind} {n}: "+(f"{t-press} ms after the press, {t-back[kind,n]:.0f} after the way was good" if ok else f"NEVER ({t-press} ms)"),flush=True)
sys.exit(1 if bad else 0)
