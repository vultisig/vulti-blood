import zlib,struct,subprocess,os
E='SCRATCH/e101'; R='DEV/Vulti/vulti-blood/reports/handoff/mac/ui/reference/'
def png(f):
    d=open(f,'rb').read(); p=8; z=b''
    while p<len(d):
        n,t=struct.unpack('>I4s',d[p:p+8]); b=d[p+8:p+8+n]; p+=12+n
        if t==b'IHDR': w,h,bits,ct,_,_,il=struct.unpack('>IIBBBBB',b)
        if t==b'IDAT': z+=b
    assert bits in(8,16) and ct in (2,6) and not il; by=bits//8; ch={2:3,6:4}[ct]*by; raw=zlib.decompress(z); s=w*ch; prev=bytearray(s); rows=[]
    for y in range(h):
        o=y*(s+1); ft=raw[o]; l=bytearray(raw[o+1:o+1+s])
        for i in range(s):
            a=l[i-ch] if i>=ch else 0; b_=prev[i]; c=prev[i-ch] if i>=ch else 0
            if ft==1: l[i]=l[i]+a&255
            elif ft==2: l[i]=l[i]+b_&255
            elif ft==3: l[i]=l[i]+(a+b_)//2&255
            elif ft==4:
                q=a+b_-c; pa,pb,pc=abs(q-a),abs(q-b_),abs(q-c); l[i]=l[i]+(a if pa<=pb and pa<=pc else b_ if pb<=pc else c)&255
        rows.append(l); prev=l
    return w,h,lambda x,y:tuple(rows[y][x*ch+k*by] for k in range(3))
def hx(c): return '#%02X%02X%02X'%c
def far(a,b,t=2): return max(abs(p-q) for p,q in zip(a,b))>t
def measure(f):
    w,h,at=png(f); mid=w//2; g=at(6,h-300); out=['ground '+hx(g)]
    # boxes: runs down a column right of the words, where only boxes and rules are
    x=int(w*(0.75 if w>1000 else 0.8)); y=130; run=[]
    while y<h-10:
        if far(at(x,y),g):
            s=y
            while y<h-10 and far(at(x,y),g): y+=1
            if y-s>60: run.append((s,y))
        y+=1
    for s,e in run:
        c=at(x,s+10); m=(s+e)//2
        l=next(i for i in range(8,w) if far(at(i,s+30),g)); r=next(i for i in range(w-8,0,-1) if far(at(i,s+30),g))+1
        rules=[y for y in range(s+4,e-4) if far(at(x,y),c,1)]; 
        # corner: on the top row, where the box begins; for a round corner of radius r the first full pixel is about r in
        k=next(i for i in range(l,w) if not far(at(i,s),c,1))-l; d=next(j for j in range(0,60) if not far(at(l+j,s+j),c,1))
        ends=[]; ys=[s]+rules+[e]; tops=[q for q in ys if q==s or q-1 not in rules]
        ar=[]
        for a_,b_ in zip(tops,tops[1:]):
            pts=[(i,j) for j in range(a_+6,b_-6) for i in range(r-60,r-6) if far(at(i,j),c,24)]
            if pts:
                xs=[p[0] for p in pts]; yy=[p[1] for p in pts]; dark=max((max(abs(p-q) for p,q in zip(at(*p_),c)),at(*p_)) for p_ in pts)[1]
                ar.append(f'x {min(xs)/2:g}-{(max(xs)+1)/2:g} y {min(yy)/2:g}-{(max(yy)+1)/2:g} (middle {(min(yy)+max(yy)+1)/4:g}) {hx(dark)}')
        out.append(f'box x {l/2:g}-{r/2:g} y {s/2:g}-{e/2:g} ({(e-s)/2:g} high) {hx(c)}; diagonal to full {d/2:g}, top edge full from {k/2:g}; rules at {[q/2 for q in rules]} {[hx(at(x,q)) for q in rules[:2]]}; arrows {ar}')
    return out
if __name__=='__main__':
    for look in ('light','dark'):
        for sfx,W in (('',900),('-small',460)):
            for n,f in (('Swift',f'{R}site-accounts-{look}{sfx}.png'),('Blood 2',f'{E}/pics/site-ref-{W}-{look}.png'),('Blood 4',f'{E}/pics/site-many-{W}-{look}.png')):
                print(f'== {n} {look} {W}'); print('\n'.join('  '+l for l in measure(f)))
