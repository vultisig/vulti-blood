#!/usr/bin/env python3
"""profsum.py: a window of a `xctrace export` time-profile table, by self time, grouped by library.
profsum.py EXPORT.xml T0_MS T1_MS [main|all] [TOP]   T0, T1: ms since the trace began. Text only: symbol names and ms."""
import sys,re,collections,xml.etree.ElementTree as ET
f,t0,t1=sys.argv[1],float(sys.argv[2]),float(sys.argv[3]); which=sys.argv[4] if len(sys.argv)>4 else 'main'; top=int(sys.argv[5]) if len(sys.argv)>5 else 25
ids={}
def res(e):
    if e is None: return None
    r=e.get('ref')
    return ids.get(r) if r else e
rows=[]
for ev,e in ET.iterparse(f,events=('start','end')):
    if ev=='start':
        if e.get('id'): ids[e.get('id')]=e
        continue
    if e.tag=='row': rows.append(e)
def group(b):
    if b is None: return 'unknown'
    n=b.get('name',''); p=b.get('path','')
    if n in('SwiftUI','SwiftUICore','AttributeGraph','AppKit','UIFoundation','CoreText','QuartzCore','CoreGraphics','RenderBox','HIToolbox','DesignLibrary','HIServices','CoreUI','SkyLight','libFontParser.dylib','AccessibilityFoundation','Accessibility'): return 'SwiftUI/AppKit/drawing'
    if n.startswith('libswift'): return 'Swift runtime'
    if '/Contents/MacOS/' in p: return 'app'
    return 'system: '+n
def core(name):
    if name is None: return False
    return '::' in name or bool(re.match(r'^_*(vb_mac|vb_|blood|qfnthunk|R[NI]|vulti_ffi|uniffi_|ffi_)',name))
G=collections.Counter(); S=collections.Counter(); I=collections.Counter(); T=0; th=collections.Counter()
for r in rows:
    t=res(r.find('sample-time')); w=res(r.find('weight')); b=r.find('tagged-backtrace'); b=res(b)
    if t is None: continue
    ms=int(t.text)/1e6
    if not t0<=ms<=t1: continue
    tn=(res(r.find('thread')).get('fmt') or '')
    wt=int(w.text)/1e6 if w is not None else 1
    m='Main Thread' in tn; th['main' if m else 'other']+=wt
    if which=='main' and not m: continue
    bt=b
    if b is not None and b.find('backtrace') is not None: bt=res(b.find('backtrace'))
    fr=[res(x) for x in bt.findall('frame')] if bt is not None else []
    T+=wt
    if not fr: G['no stack']+=wt; continue
    n=fr[0].get('name'); bi=res(fr[0].find('binary')); g=group(bi)
    if g=='app': g='core (Blood or Rust)' if core(n) else 'app Swift'
    G[g]+=wt; S[(n,g)]+=wt
    seen=set()
    for x in fr:
        k=x.get('name')
        if k in seen: continue
        seen.add(k); I[(k,(res(x.find('binary')).get('name') if x.find('binary') is not None else '?'))]+=wt
print(f'window {t0:.0f} to {t1:.0f} ms: {T:.0f} ms of samples ({which}); by thread {dict((k,round(v)) for k,v in th.items())}')
print('-- by library, self time'); [print(f'{v:8.1f} ms {v/T*100:5.1f}%  {k}') for k,v in G.most_common(16)]
print('-- top frames, self time'); [print(f'{v:8.1f} ms  {k[1]:24} {k[0][:130]}') for k,v in S.most_common(top)]
print('-- frames, with what they call'); [print(f'{v:8.1f} ms  {k[1]:18} {k[0][:130]}') for k,v in I.most_common(top*2)]
