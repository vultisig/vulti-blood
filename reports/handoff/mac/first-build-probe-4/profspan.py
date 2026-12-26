#!/usr/bin/env python3
"""profspan.py EXPORT.xml T0 T1 NAME...: when a frame was on a stack, as spans (gaps under 60 ms joined), ms from T0; per thread kind."""
import sys,xml.etree.ElementTree as ET
f,t0,t1=sys.argv[1],float(sys.argv[2]),float(sys.argv[3]); ids={}; rows=[]
for ev,e in ET.iterparse(f,events=('start','end')):
    if ev=='start':
        if e.get('id'): ids[e.get('id')]=e
    elif e.tag=='row': rows.append(e)
res=lambda e: None if e is None else ids.get(e.get('ref')) if e.get('ref') else e
H={n:[] for n in sys.argv[4:]}
for r in rows:
    ms=int(res(r.find('sample-time')).text)/1e6
    if not t0<=ms<=t1: continue
    m='main' if 'Main Thread' in res(r.find('thread')).get('fmt') else 'bg'
    b=res(r.find('tagged-backtrace')); names=[res(x).get('name') for x in b.findall('frame')] if b is not None else []
    for n in H:
        if any(n in x for x in names): H[n].append((ms-t0,m))
for n,v in H.items():
    out=[]
    for k in('main','bg'):
        s=None
        for t in sorted(a for a,m in v if m==k):
            if s and t-s[1]<60: s[1]=t; s[2]+=1
            else:
                if s: out.append((k,s))
                s=[t,t,1]
        if s: out.append((k,s))
    print('  ',n,':',' '.join(f'{k} {s[0]:.0f}-{s[1]:.0f} ({s[2]} ms)' for k,s in out if s[2]>4))
