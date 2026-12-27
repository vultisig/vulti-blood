import sys,math,re,statistics as st
w=5.5*180/math.pi
for f in sys.argv[1:]:
    R=[]
    for l in open(f):
        p=l.split()
        if l[0]=='#' or len(p)<8 or p[2]!='A' or int(p[3])<1030 or int(p[3])>1130: continue
        if not re.match(r'(23|25|27|29)-|\d+-on',p[1]): continue
        R.append((p[1],float(p[0]),int(p[3]),float(p[4]),float(p[5]),float(p[6]),float(p[7])))
    ph=[(r[6]-w*r[1])%360 for r in R]
    c=math.atan2(sum(math.sin(math.radians(a)) for a in ph),sum(math.cos(math.radians(a)) for a in ph))
    res=[(a-math.degrees(c)+180)%360-180 for a in ph]
    sel=[(R[i][0],R[i][1],res[i]) for i in range(len(R))]
    first={}
    for s,t,d in sel: first.setdefault(s,t)
    e=[abs(d) for s,t,d in sel if t-first[s]<0.15]; o=[abs(d) for s,t,d in sel if t-first[s]>=0.15]
    print(f,'n',len(R),'phase %.1f'%(math.degrees(c)%360),'centre %.2f %.2f radius %.2f px %d'%tuple(st.median(r[k] for r in R) for k in (3,4,5,2)),'| off the even turn, deg: first 0.15 s median %.1f max %.1f; later median %.1f max %.1f'%(st.median(e),max(e),st.median(o),max(o)))
