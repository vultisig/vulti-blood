#!/usr/bin/env python3
# tmed.py FILE...: medians (min to max, runs, loads) of results.tsv files, side by side by size and name
import sys,statistics as st,collections
cols=[]
for f in sys.argv[1:]:
    d=collections.OrderedDict()
    for r in open(f):
        p=r.rstrip('\n').split('\t')
        if len(p)>=6: d.setdefault((p[0],p[3],p[4]),[]).append((float(p[5]),p[2]))
    cols.append(d)
g=lambda x:f'{x:.2f}' if x<10 else f'{x:.0f}'
for k in cols[0]:
    print('|'.join(k),end='')
    for d in cols:
        v=d.get(k); print(' || '+(f"{g(st.median([x[0] for x in v]))} ({g(min(v)[0])}..{g(max(v)[0])}, n{len(v)}, load {min(x[1] for x in v)}..{max(x[1] for x in v)})" if v else '-'),end='')
    print()
