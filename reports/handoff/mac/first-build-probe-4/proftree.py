#!/usr/bin/env python3
"""proftree.py EXPORT.xml T0 T1: main thread in slices of 50 ms: what the app or SwiftUI was in (outermost telling frame), so passes can be counted."""
import sys,collections,xml.etree.ElementTree as ET
f,t0,t1=sys.argv[1],float(sys.argv[2]),float(sys.argv[3]); ids={}; rows=[]
for ev,e in ET.iterparse(f,events=('start','end')):
    if ev=='start':
        if e.get('id'): ids[e.get('id')]=e
    elif e.tag=='row': rows.append(e)
res=lambda e: None if e is None else ids.get(e.get('ref')) if e.get('ref') else e
tell=['ForEachState','ListCoreDataSource','UpdateCollectionViewListContent','OutlineListCoordinator','applyNodes','updateCells','makeNSView','NSTableView','NSCollectionView','LazyStack','AppModel.refresh','AppModel.lock','CA::Transaction::commit','GraphHost.flushTransactions','NSHostingView.layout','NSView layoutSubtreeIfNeeded','swift_deallocClassInstance','AG::Graph::invalidate_subgraphs','destroy']
sl=collections.defaultdict(collections.Counter); inc=collections.Counter()
for r in rows:
    ms=int(res(r.find('sample-time')).text)/1e6
    if not t0<=ms<=t1 or 'Main Thread' not in res(r.find('thread')).get('fmt'): continue
    b=res(r.find('tagged-backtrace')); fr=[res(x) for x in b.findall('frame')] if b is not None else []
    names=[x.get('name') for x in fr]; b=int((ms-t0)//50)*50
    for t in tell:
        if any(t in n for n in names): sl[b][t]+=1; inc[t]+=1
print('ms with the frame in the stack:',', '.join(f'{k} {v}' for k,v in inc.most_common()))
for b in sorted(sl): print(f'+{b:4d}',' '.join(f'{k}={v}' for k,v in sl[b].most_common(7)))
