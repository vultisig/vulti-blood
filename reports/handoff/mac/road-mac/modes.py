"""modes.py PNG: a Swift code's segment modes and lengths only, never its text"""
import sys,zlib,struct
d=open(sys.argv[1],'rb').read(); i=8; z=b''
while i<len(d):
    n,=struct.unpack('>I',d[i:i+4]); t=d[i+4:i+8]
    if t==b'IHDR': w,h,bd,ct=struct.unpack('>IIBB',d[i+8:i+18])
    if t==b'IDAT': z+=d[i+8:i+8+n]
    i+=12+n
bpp={6:4,2:3,0:1}[ct]; raw=zlib.decompress(z); st=w*bpp; rows=[]; prev=bytearray(st); o=0
for y in range(h):
    f=raw[o]; l=bytearray(raw[o+1:o+1+st]); o+=1+st
    for x in range(st):
        a=l[x-bpp] if x>=bpp else 0; b=prev[x]; c=prev[x-bpp] if x>=bpp else 0
        if f==1:p=a
        elif f==2:p=b
        elif f==3:p=(a+b)//2
        elif f==4:
            q=a+b-c; pa,pb,pc=abs(q-a),abs(q-b),abs(q-c); p=a if pa<=pb and pa<=pc else b if pb<=pc else c
        else:p=0
        l[x]=(l[x]+p)&255
    rows.append(l); prev=l
ink=lambda x,y: rows[y][x*bpp]<128 and (bpp<4 or rows[y][x*bpp+3]>127)
xs=[x for y in range(h) for x in range(w) if ink(x,y)]; ys=[y for y in range(h) if any(ink(x,y) for x in range(w))]
l,r,t,b=min(xs),max(xs)+1,min(ys),max(ys)+1; run=0
while ink(l+run,t): run+=1
u=run//7; n=(r-l)//u; print('w',w,'box',r-l,b-t,'run',run,'n',n,'rem',(r-l)%u)
D=[[ink(l+x*u+u//2,t+y*u+u//2) for x in range(n)] for y in range(n)]
v=(n-17)//4
# format, column 8
bits=0
for i in range(15):
    on=D[i][8] if i<6 else D[i+1][8] if i<8 else D[8][7] if i==8 else D[8][14-i]
    bits|=on<<i
lv=((bits^0x5412)>>13)&3; m=((bits^0x5412)>>10)&7; print('version',v,'level',{1:'L',0:'M',3:'Q',2:'H'}[lv],'mask',m)
nb=v//7+2; step=0 if v==1 else (v*4+nb*2+1)//(nb*2-2)*2; mid=[6]+[n-7-i*step for i in range(nb-1)][::-1] if v>1 else []
R=[[False]*n for _ in range(n)]
def fill(x0,y0,x1,y1):
    for y in range(max(0,y0),min(n,y1)):
        for x in range(max(0,x0),min(n,x1)): R[y][x]=True
fill(0,0,9,9);fill(n-8,0,n,9);fill(0,n-8,9,n);fill(0,6,n,7);fill(6,0,7,n)
for a in mid:
    for c in mid:
        if (a,c) in((6,6),(6,n-7),(n-7,6)):continue
        fill(a-2,c-2,a+3,c+3)
if v>=7: fill(n-11,0,n-8,6);fill(0,n-11,6,n-8)
M=[lambda x,y:(x+y)%2,lambda x,y:y%2,lambda x,y:x%3,lambda x,y:(x+y)%3,lambda x,y:(x//3+y//2)%2,lambda x,y:x*y%2+x*y%3,lambda x,y:(x*y%2+x*y%3)%2,lambda x,y:((x+y)%2+x*y%3)%2][m]
bs=[];up=True;x=n-1
while x>0:
    if x==6:x-=1
    for k in range(n):
        y=n-1-k if up else k
        for xx in(x,x-1):
            if not R[y][xx]: bs.append(D[y][xx]^(M(xx,y)==0))
    up=not up;x-=2
al=[sum(bs[i+j]<<(7-j) for j in range(8)) for i in range(0,len(bs)//8*8,8)]
CH=[13,22,18,26,18,24,18,22,20,24,28,26,24,20,30];BL=[1,1,2,2,4,4,6,6,8,8,8,10,12,16,12]
e,bk=CH[v-1],BL[v-1]; tot=len(al); sh=bk-tot%bk; ln=tot//bk-e
da=[[] for _ in range(bk)];p=0
for i in range(ln+1):
    for q in range(bk):
        if i<ln or q>=sh: da[q].append(al[p]);p+=1
f=[c for q in da for c in q]; s=''.join(f'{c:08b}' for c in f); p=0
while p+4<=len(s):
    md=int(s[p:p+4],2);p+=4
    if md==0:print('end');break
    if md==7: print('ECI',int(s[p:p+8],2));p+=8;continue
    w2={1:(10,12),2:(9,11),4:(8,16)}.get(md)
    if not w2: print('mode?',md);break
    k=w2[v>9]; c=int(s[p:p+k],2);p+=k
    p+={1:c//3*10+[0,4,7][c%3],2:c//2*11+c%2*6,4:c*8}[md]; print({1:'numeric',2:'alphanumeric',4:'byte'}[md],c)
