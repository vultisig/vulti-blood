"""sum.py RUN...: median of the runs' ratios and times, a row each"""
import sys,re,statistics as st
R=[]
for f in sys.argv[1:]:
    d={}
    for l in open(f):
        p=[x.strip() for x in l.strip().strip('|').split(' | ')]
        try: d.setdefault(' | '.join(p[:-3]),tuple(float(x) for x in p[-3:]))
        except ValueError: pass
    R.append(d)
ks=list(R[0]); print(len(ks),[len(d) for d in R],[set(d)==set(ks) for d in R])
rows=[(st.median(d[k][2] for d in R),k,st.median(d[k][0] for d in R),st.median(d[k][1] for d in R),[d[k][2] for d in R]) for k in ks]
print('median <=1.00:',sum(r[0]<=1 for r in rows),' 1.00-1.05:',sum(1<r[0]<=1.05 for r in rows),' >1.05:',sum(r[0]>1.05 for r in rows),'| <=1.00 in all three:',sum(max(r[4])<=1 for r in rows),'| any run >1.05:',sum(max(r[4])>1.05 for r in rows), '| per run <=1.00:',[sum(d[k][2]<=1 for k in ks) for d in R])
for r in sorted(rows,reverse=True): print('| %s | %.2f | %.2f | %.2f | %s |'%(r[1],r[2],r[3],r[0],', '.join('%.2f'%x for x in r[4])))
