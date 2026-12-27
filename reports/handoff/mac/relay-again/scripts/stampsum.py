"""(a)-(d) from B's log: ms. a: picture given -> client_new called / code read -> client_new; b: dial; c: hello out -> finish in; d: hold asked for, and dial back -> hello out"""
import re, sys
for n in sys.argv[1:]:
    seg=None; out=[]
    for l in open(f"runs/{n}-B.log"):
        m=re.match(r"\[vulti\] (\d+):(\d+):(\d+\.\d+) (.*)", l)
        if not m: continue
        t=(int(m[1])*3600+int(m[2])*60+float(m[3]))*1000; x=m[4]
        if x=="stamp: picture given": seg={}; out.append(seg)
        if seg is None: continue
        if x.startswith("stamp: hold"): seg["hold"]=int(re.search(r"(\d+)",x)[1])
        if x.startswith("stamp:"): seg.setdefault(x[7:].split(" ")[0] if "hold" in x else x[7:],t if "hold" not in x else seg["hold"])
    for w,s in zip(("pair","unlock"),out):
        g=lambda a,b: f"{s[b]-s[a]:.0f}" if a in s and b in s else "-"
        print(n,w,"picture->code read",g("picture given","code read"),"| a code read->client_new",g("code read","client_new"),"| client_new",g("client_new","client_new back"),"| b dial",g("client_new back","dial back"),"| c hello->finish",g("hello out","finish in"),"| d hold",s.get("hold","-"),"actual",g("dial back","hello out"))
