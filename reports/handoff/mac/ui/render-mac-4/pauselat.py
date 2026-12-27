# pauselat.py: start (and end) of a commit to the display, by the time since the commit before; the first two seconds left out
from parse import *
def lat(tag):
    sw={r['swap-id'][0]:int(r['timestamp'][0]) for r in rows(O+tag+'-display-surface-swap.xml') if 'Built-In' in (r['display-name'][1] or '')}
    up=sorted((int(r['start'][0]),int(r['duration'][0]),r['swap-id'][0]) for r in rows(O+tag+'-hitches-updates.xml') if r['containment-level'][0]=='0' and 'frames' in (r['process'][1] or ''))
    t0=up[0][0]; B={'after-rest':[], 'after-0.3s':[], 'after-60ms':[], 'other':[]}; prev=None
    for s,d,k in up:
        g=(s-prev)/1e9 if prev else 0; prev=s
        if s-t0<2e9 or k not in sw: continue
        n='after-rest' if g>2 else 'after-0.3s' if .2<=g<=.4 else 'after-60ms' if g<.1 else 'other'
        B[n].append(((sw[k]-s)/1e6,(sw[k]-s-d)/1e6))
    print(tag,'|',' | '.join('%s n %d begin %.2f (%.2f-%.2f) end %.2f'%(n,len(v),st.median(a for a,b in v),min(a for a,b in v),max(a for a,b in v),st.median(b for a,b in v)) for n,v in B.items() if v))
for n in ('new','swift'):
    for r in '123':
        try: lat('%s-pause-%s'%(n,r))
        except Exception as e: print(n,r,repr(e))
