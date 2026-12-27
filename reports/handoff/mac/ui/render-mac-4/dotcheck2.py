# dotcheck.py <kind> <film>...: place of each dot along the stroke against an even run (1.4 s a round), before and after the hand-over
import sys,math,re,statistics as st
kind=sys.argv[1]
OX,OY=40,60
def bez():
    P=[];n=2000
    for i in range(n+1):
        t=i/n; x=(1-t)**2*12+2*t*(1-t)*120+t*t*228; y=(1-t)**2*80+t*t*80; P.append((x,y))
    s=[0]
    for a,b in zip(P,P[1:]): s.append(s[-1]+math.dist(a,b))
    return P,[v/s[-1] for v in s],s[-1]
P,S,LEN=bez()
def place(x,y,oy):
    x-=OX; y-=oy
    if kind=='line': return (x-12)/216
    if kind=='arc':
        a=math.atan2(y-80,x-120)+math.pi
        return (a%(2*math.pi))/(1.5*math.pi)
    i=min(range(0,len(P),4),key=lambda i:(P[i][0]-x)**2+(P[i][1]-y)**2); return S[i]
length={'line':216,'curve':LEN,'arc':60*1.5*math.pi}[kind]
for f in sys.argv[2:]:
    fr=[];on=None
    for l in open(f):
        p=l.split()
        if l[0]=='#': 
            if p[-1].endswith('-on'): on=float(p[1])
            continue
        if on and not p[1].endswith('off') and not p[1].endswith('gone'): fr.append((float(p[0]),[tuple(map(float,q.split(','))) for q in p[2:]]))
    ys=[q[1] for t,d in fr for q in d]
    oy=OY if kind!='line' else st.median(ys)-80
    # the vertical offset of the canvas: for the arc and curve take the lowest residual
    if kind!='line':
        def res(o):
            r=0;n=0
            for t,d in fr[::25]:
                for x,y,k in d:
                    X=x-OX;Y=y-o
                    if kind=='arc': r+=abs(math.hypot(X-120,Y-80)-60)
                    else: r+=min(math.dist((X,Y),q) for q in P[::20])
                    n+=1
            return r/max(n,1)
        oy=min([60+i*.5 for i in range(-10,90)],key=res); off=res(oy)
    else: off=0
    t0=next(t for t,d in fr if d); full=[k for t,d in fr for _,_,k in d]; big=st.median(full)
    ph=[];cnt={}
    for t,d in fr:
        cnt[len(d)]=cnt.get(len(d),0)+1
        u=[place(x,y,oy) for x,y,k in d if k>big*.95]
        ph.append((t,[(v-(t-t0)/1.4) %1 for v in u],u))
    late=[v for t,q,u in ph if t-t0>1 for v in q]
    # all three lie on one phase modulo 1/3 if they are a third apart
    m3=lambda v:cmath(v)
    def cm(vs): 
        z=sum(complex(math.cos(2*math.pi*3*v),math.sin(2*math.pi*3*v)) for v in vs); return math.atan2(z.imag,z.real)/(2*math.pi)/3
    c=cm(late); dev=lambda v:((v-c+1/6)%(1/3))-1/6
    L=[abs(dev(v))*length for v in late]
    gaps=[b-a for t,q,u in ph if len(u)==3 for a,b in zip(sorted(u),sorted(u)[1:])]
    early=[(t-t0,dev(v)*length) for t,q,u in ph if t-t0<=0.5 for v in q]
    print(f,'pictures',len(fr),'dots seen',cnt,'| off the wire %.2f pt'%off)
    if not gaps: print('   never three at once'); continue
    print('   gap between neighbours: median %.3f, least %.3f, most %.3f of the wire'%(st.median(gaps),min(gaps),max(gaps)),'| after 1 s: off an even run median %.2f, most %.2f pt'%(st.median(L),max(L)))
    for a,b in ((0,.03),(.03,.06),(.06,.1),(.1,.15),(.15,.2),(.2,.3),(.3,.5)):
        e=[d for t,d in early if a<=t<b]
        if e: print('   %.2f-%.2f s: %+.2f pt (least %+.2f, most %+.2f)'%(a,b,st.median(e),min(e),max(e)),end=';')
    print()
    for a,b in ((0,.05),(.05,.1),(.1,.2),(1,9)):
        g=[y-x for t,q,u in ph if a<=t-t0<b and len(u)==3 for x,y in zip(sorted(u),sorted(u)[1:])]
        print('   neighbours %.2f-%.2f s: %.3f-%.3f'%(a,b,min(g),max(g)))
