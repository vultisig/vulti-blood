# beside.py <film>: each hand-over: the arc's two ends against macOS's even turn in the first 0.2 s, while Blood's arc lies under it
import sys,math,statistics as st,collections
w=5.5*180/math.pi
for f in sys.argv[1:]:
    S=collections.OrderedDict()
    for l in open(f):
        p=l.split()
        if l[0]=='#' or len(p)<14 or p[2]!='A' or not p[1].endswith('-on') or int(p[3])<900: continue
        t=float(p[0]); S.setdefault(p[1],[]).append((t,int(p[3]),(float(p[9])-w*t)%360,(float(p[11])-w*t)%360))
    B=[];E=[];X=[];BL=[]
    diff=lambda a,b:(a-b+180)%360-180
    for s,v in S.items():
        late=[r for r in v if r[0]-v[0][0]>0.3]
        if len(late)<10: continue
        def cm(k): return math.degrees(math.atan2(sum(math.sin(math.radians(r[k])) for r in late),sum(math.cos(math.radians(r[k])) for r in late)))
        b,e=cm(2),cm(3); m=st.median(r[1] for r in late)
        early=[r for r in v if r[0]-v[0][0]<=0.08][1:]
        if not early: continue
        B.append(st.median(diff(r[2],b) for r in early)); E.append(st.median(diff(r[3],e) for r in early)); X.append(max(r[1] for r in early)/m)
        long=[r[0]-v[0][0] for r in v if r[1]>m*1.02]; BL.append(max(long) if long else 0)
    q=lambda a:'median %.1f, least %.1f, most %.1f'%(st.median(a),min(a),max(a))
    print(f,'hand-overs',len(B),'| tail against macOS arc, deg:',q(B),'| head:',q(E),'| area:',q([x*100 for x in X]),'% | Blood beside until, ms:',q([x*1000 for x in BL]))
