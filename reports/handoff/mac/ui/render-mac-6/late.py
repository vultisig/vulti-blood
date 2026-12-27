import csv,sys
for f in sys.argv[1:]:
    r=[(int(q['submit_ns']),int(q['shown_ns'])) for q in csv.DictReader(open(f))]
    r=[x for x in r if x[1]<2**63 and x[1]>0]
    print(f,'shown',len(r)); t0=r[0][0]; rest=0; k=0; out=[]
    for i in range(1,len(r)):
        d=(r[i][1]-r[i-1][1])/1e6
        if d>60: k=0; rest=d; first=i
        else: k+=1
        if 9<d<60: out.append((round((r[i][0]-t0)/1e9,2),'gap %.1f'%d,'picture %d after a rest of %.0f'%(k+1,rest),'first lat %.1f this lat %.1f'%((r[first][1]-r[first][0])/1e6 if rest else 0,(r[i][1]-r[i][0])/1e6),'submits apart %.1f'%((r[i][0]-r[i-1][0])/1e6)))
    for o in out: print('  ',*o)
