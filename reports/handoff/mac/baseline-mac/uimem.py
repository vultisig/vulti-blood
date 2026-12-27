import re,statistics as st
names=["locked, at rest","list open, at rest (8 s after)","after four searches","after one save, 5 s","locked, 2 s after"]
for n in (1000,10000):
    rows={k:[] for k in names}; peak=[]
    for r in (1,2,3):
        d=f"uimem/run-{n}-{r}/"; holds=[]
        for l in open(d+"A.log"):
            m=re.match(r"ok   hold (\d+).*@(\d+)",l)
            if m: holds.append((int(m[2])-int(m[1])*1000+200,int(m[2])-100))
        s=[tuple(float(x) for x in l.split()) for l in open(d+"samp.tsv") if len(l.split())==3]
        for k,(a,b) in zip(names,holds): rows[k].append(st.median(x[1] for x in s if a<=x[0]<=b))
        peak.append(max(x[2] for x in s))
    for k in names: print(n,k,rows[k],"median",st.median(rows[k]))
    print(n,"the most ever",peak,"median",st.median(peak))
