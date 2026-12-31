"""cold.py VULTI_UI NEW_FOLDER N: N times two new devices of a TEST vault, one shows the code and the other scans it: ms from the scan until each is at its next step.
In the place of make.py and together.py in both.sh; VULTI_NET says the way."""
import os,pathlib,subprocess,sys,statistics as st,shutil
ui,new,N=sys.argv[1],pathlib.Path(sys.argv[2]),int(sys.argv[3]); shutil.rmtree(new,ignore_errors=True); new.mkdir(); V="blood test one"; A=[];B=[]
for n in range(N):
    d=new/str(n); x=d/"x"; x.mkdir(parents=True); (d/"link").mkdir(); ps={}
    s={"a":f"wait\tlocked\t8\npress\tAdd vault\npress\tThis computer, a phone\npress\tContinue\ntype\tVault name\t{V}\ntype\tVault name again\t{V}\npress\tCreate vault\nwait\tshowqr\t10\nsavekey\t/x/pic.png\nwait\temergencyformtrue\t60\nend","b":"wait\tlocked\t8\nwaitfile\t/x/pic.png\t30\nhold\t3\ndrop\t/x/pic.png\nwait\temergencyformtrue\t60\nend"}
    for w in "ab":
        (d/w).mkdir(); (d/f"{w}.txt").write_text(s[w]+"\n"); ps[w]=subprocess.Popen(["timeout","90",ui,"walk",str(d/w),str(d/f"{w}.txt")],stdout=open(d/f"{w}.log","wb"),stderr=subprocess.STDOUT,env={**os.environ,"VULTI_THREADS":"1","VULTI_STAMPS":"1","VULTI_NAME":f"Mac {w.upper()}","VULTI_XFER":str(x),"VULTI_LINK":str(d/"link")})
    for p in ps.values(): p.wait()
    L={w:(d/f"{w}.log").read_text(errors="replace").splitlines() for w in "ab"}; t=lambda l:int(l.rsplit("@",1)[1])
    try:
        scan=next(t(l) for l in L["b"] if l.startswith("ok   hold")); b=next(t(l) for l in L["b"] if l.startswith("ok   wait emergencyform")); a=next(t(l) for l in L["a"] if l.startswith("ok   wait emergencyform")); A.append(a-scan);B.append(b-scan)
        if n==0: print([l[:90] for l in L["b"] if "road" in l])
    except StopIteration: print("no", n, L["b"][-3:])
print(f"cold {os.environ['VULTI_NET']}: both ready, ms: {[max(p) for p in zip(A,B)]} scanner's median {st.median(B):.0f}, median {st.median(max(p) for p in zip(A,B)):.0f} worst {max(A+B)}")
