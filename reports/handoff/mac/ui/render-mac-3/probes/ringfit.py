# ringfit.py <film>: the ring against an even run: how far its moving end is off 360 degrees in 30 s, by step
import sys,statistics as st,collections
for f in sys.argv[1:]:
    d=collections.OrderedDict(); allp=[]
    for l in open(f):
        p=l.split()
        if l[0]=='#' or len(p)<14 or p[2]!='A': continue
        n=int(p[1].split('-')[0]); t=float(p[0]); fr=(t%30)/30
        if fr<0.08 or fr>0.93: continue
        e=(float(p[11])-(-90+360*fr)+180)%360-180
        # pixels of the round ends and of the arc, linear in the fraction
        d.setdefault((n//4 if p[1].endswith('run') else p[1]),[]).append((e,int(p[3])-0*fr,float(p[4]),float(p[5]),float(p[6]),fr))
        allp.append((fr,int(p[3]),float(p[4]),float(p[5]),float(p[6]),e))
    e=[a[5] for a in allp]; x=[a[0] for a in allp]; y=[a[1] for a in allp]; mx=st.mean(x); my=st.mean(y); b=sum((u-mx)*(v-my) for u,v in zip(x,y))/sum((u-mx)**2 for u in x)
    print(f,'pictures',len(allp),'end off the even run, deg: median %.1f, p1 %.1f, p99 %.1f'%(st.median(e),sorted(e)[len(e)//100],sorted(e)[-len(e)//100]),'| centre %.2f %.2f radius %.2f | pixels = %.0f + %.0f x fraction'%(st.median(a[2] for a in allp if a[0]>.5),st.median(a[3] for a in allp if a[0]>.5),st.median(a[4] for a in allp if a[0]>.5),my-b*mx,b))
