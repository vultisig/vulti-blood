#!/usr/bin/env python3
"""profcall.py EXPORT.xml NAME...: whole trace: ms with NAME in the stack; and for Vec.insert its callers."""
import sys,collections,xml.etree.ElementTree as ET
ids={}; rows=[]
for ev,e in ET.iterparse(sys.argv[1],events=('start','end')):
    if ev=='start':
        if e.get('id'): ids[e.get('id')]=e
    elif e.tag=='row': rows.append(e)
res=lambda e: None if e is None else ids.get(e.get('ref')) if e.get('ref') else e
T=collections.Counter(); C=collections.Counter(); sp={}
for r in rows:
    ms=int(res(r.find('sample-time')).text)/1e6
    b=res(r.find('tagged-backtrace')); n=[res(x).get('name') for x in b.findall('frame')] if b is not None else []
    for k in sys.argv[2:]:
        if any(k in x for x in n): T[k]+=1; s=sp.setdefault(k,[ms,ms]); s[1]=ms
    if n and 'Vec.insert' in n[0]: C[' < '.join(x.split('$')[1] if x.startswith('blood$') else x[:50] for x in n[1:5])]+=1
print(' ',', '.join(f'{k} {T[k]} ms of samples from {sp[k][0]:.0f} to {sp[k][1]:.0f}' for k in sp)); [print('   Vec.insert',v,k[:230]) for k,v in C.most_common(3)]
