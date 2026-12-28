# ink.py : ink of each word on the text probes, Blood before (b) and after (a) over Swift's
import subprocess,statistics as st
P='SCRATCH/mac3/e106/probe'
px=subprocess.Popen([P+'/sum'],stdin=subprocess.PIPE,stdout=subprocess.PIPE,text=True)
def ask(f,x,y,w,h): px.stdin.write(f'{P}/pics/{f}.png\t{x}\t{y}\t{w}\t{h}\n'); px.stdin.flush(); return px.stdout.readline().split()
W=['Password','Settings','Unlock','Emergency','fernmail','oakshop 42']; R=[f'{p} {w}' for p in (11,13,17) for w in ('regular','medium','semibold','bold')]+['13 regular red','13 semibold red']
print('look\trow\t'+'\t'.join(f'{w} b/s\t{w} a/s' for w in W)+'\tmean b/s\tmean a/s')
tot={}
for l in('light','dark'):
    for i,r in enumerate(R):
        o=[];B=[];A=[]
        for j in range(6):
            s,b,a=[float(ask(f'{w}-{l}',20+140*j,40+30*i,138,30)[1]) for w in('sw','tp-b','tp-a')]; B.append(b/s);A.append(a/s); o+=[f'{b/s:.3f}',f'{a/s:.3f}']
        print(l,r,*o,f'{st.mean(B):.3f}',f'{st.mean(A):.3f}',sep='\t'); k=(l,'red' if 'red' in r else 'word'); tot.setdefault(k,([],[])); tot[k][0].extend(B); tot[k][1].extend(A)
for k,(b,a) in tot.items(): print(*k,'mean before %.3f after %.3f; after least %.3f most %.3f'%(st.mean(b),st.mean(a),min(a),max(a)),sep='\t')
for l in('light','dark'):
    for w in('sw','tp-b','tp-a'): print(l,w,'tops of the four lines',ask(f'{w}-{l}',20,462,260,90)[3:])
