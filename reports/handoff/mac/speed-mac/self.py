import re,sys,collections
# self time inside timed_part, from sample's call graph
for f in sys.argv[1:]:
    st=[];self=collections.Counter();tot=0
    L=open(f,errors='replace').read().split('Call graph:')[1].split('Total number')[0].splitlines()
    N=[]
    for l in L:
        m=re.match(r'^([ +!:|]*)(\d+) (.+)$',l)
        if m: N.append((len(m[1]),int(m[2]),re.split(r'  \(in ',m[3])[0]))
    kids=[0]*len(N);par=[-1]*len(N)
    for i,(d,n,s) in enumerate(N):
        while st and N[st[-1]][0]>=d: st.pop()
        if st: par[i]=st[-1];kids[st[-1]]+=n
        st.append(i)
    for i,(d,n,s) in enumerate(N):
        p=i;inside=False
        while p>=0:
            if 'timed_part' in N[p][2]: inside=True;break
            p=par[p]
        if inside:
            self[s]+=n-kids[i]
            if 'timed_part' in s: tot+=n
    print('##',f.split('/')[-1],'samples in the timed part',tot)
    for s,n in self.most_common(10):
        if n: print(f'{100*n/tot:5.1f}%  {n:5d}  {s}')
