import sys,collections,subprocess,re
import xml.etree.ElementTree as E
xml,bin,start=sys.argv[1:4]
r=E.parse(xml).getroot(); ids={e.get('id'):e for e in r.iter() if e.get('id')}
d=lambda e: ids[e.get('ref')] if e.get('ref') else e
c=collections.Counter(); tot=0; img=None
for row in r.iter('row'):
    b=[d(x) for x in row if x.tag in('tagged-backtrace','backtrace')]
    if not b: continue
    fr=[d(f) for f in b[0].iter('frame')]
    if not fr or not any('timed_part' in (f.get('name')or'') for f in fr): continue
    f=fr[0]; tot+=1
    bi=[d(x) for x in f if x.tag=='binary']; base=int(bi[0].get('load-addr'),16) if bi else 0
    c[(f.get('name'),int(f.get('addr'),16)-base+0x100000000)]+=1
print('timed samples',tot)
fn=collections.Counter()
for (n,a),k in c.items(): fn[n]+=k
for n,k in fn.most_common(7): print(f'{100*k/tot:5.1f}% {n}')
print('-- hottest addresses')
for (n,a),k in c.most_common(26): print(f'{100*k/tot:5.1f}% {hex(a)} {n[:60]}')
lane={int(x,16) for x in open('SCRATCH/e27/sample/lane.txt')}
k=sum(v for (n,a),v in c.items() if n and 'std.bytes.find' in n and (a-1 in lane or a in lane))
print(f'std.bytes.find, on the lane-by-lane moves (umov.b/mov.b): {100*k/tot:.1f}% of the timed part')
