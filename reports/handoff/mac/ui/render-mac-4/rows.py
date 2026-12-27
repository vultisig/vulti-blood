# rows.py <ocr output>: every row of a picture of the scrolling list must be account N, person N%97, N%12+1 d, and the numbers must follow each other
import sys,re
for f in sys.argv[1:]:
    pics=rows=0; bad=[]
    for l in open(f):
        n,*c=[x.strip() for x in l.split(' | ')]; pics+=1; last=None
        A=[]; other=[]
        for x in c:
            m=re.match(r'Account number ([\dOl]+)$',x)
            if m: A.append(int(m[1].replace('O','0').replace('l','1'))); rows+=1
        P=[int(m[1]) for x in c for m in [re.match(r'person(\d+)@example\.com$',x)] if m]; D=[int(m[1]) for x in c for m in [re.match(r'(\d+) ?d$',x)] if m]
        if not A: bad.append((n,'no rows',c[:3])); continue
        if any(b!=a+1 for a,b in zip(A,A[1:])): bad.append((n,'numbers',A))
        near=range(min(A)-1,max(A)+2)
        if any(p not in [k%97 for k in near] for p in P): bad.append((n,'person',P))
        if any(d not in [k%12+1 for k in near] for d in D): bad.append((n,'days',D))
        for x in c:
            if not re.match(r'(Account number \d+|person\d+@example\.com|\d+ ?d)$',x): other.append(x)
        if [o for o in other if o!='104729']: bad.append((n,'other',other))
    print('==',f,'pictures',pics,'rows read',rows,'odd',len(bad)); [print('  ',b) for b in bad[:30]]
