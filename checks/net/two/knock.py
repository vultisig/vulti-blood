# knock.py RUN...: what a and b of a `people` run sent by UDP to places that never answered (run on the desk, from the kept packets; packets and KB, no content)
import subprocess,collections,sys,ipaddress
for d in sys.argv[1:]:
  for w in "ab":
    o=subprocess.run(["tcpdump","-nr",f"/srv/trav/{d}/people-{w}.pcap","-tt"],capture_output=True,text=True).stdout
    out=collections.defaultdict(lambda:[0,0,0,0]); inn=collections.Counter(); T0=None;T1=0
    for l in o.splitlines():
        p=l.split()
        if len(p)<6 or p[1]!="IP" or "UDP" not in l: continue
        t=float(p[0]); T0=T0 or t; T1=t; n=int(l.rsplit("length ",1)[1].split()[0].strip(":")); s,e=p[2],p[4].rstrip(":")
        if s.startswith("10.78"): v=out[e]; v[0]+=1; v[1]+=n; v[2]=v[2] or t; v[3]=t
        else: inn[s]+=1
    dead={k:v for k,v in out.items() if not inn[k]}
    print(d,w,f"{T1-T0:.0f} s; unanswered places {len(dead)}, {sum(v[1] for v in dead.values())/1000:.0f} KB, {sum(v[0] for v in dead.values())} packets")
    for k,v in sorted(dead.items(),key=lambda x:-x[1][1])[:4]:
        ip=ipaddress.ip_address(k.rsplit(".",1)[0]); print("    ","inner" if ip.is_private else "outer",v[0],"packets",round(v[1]/1000,1),"KB over",round(v[3]-v[2]),"s, from",round(v[2]-T0))
