# pauselat2.py: Blood hands a picture over by itself, no commit: hand-over to display of Instruments' displayed surfaces, by the time since the hand-over before; first two seconds left out
from parse import *
def ns(t):
    return int(t)
def lat(tag):
    R=[r for r in rows(O+tag+'-displayed-surfaces-interval.xml') if r['cpu-to-display-latency'][0] and 'frames' in (r['event-label'][1] or r['event-label'][0] or '')]
    H=sorted((ns(r['start'][0])-ns(r['cpu-to-display-latency'][0]),ns(r['cpu-to-display-latency'][0])/1e6) for r in R)
    B={'after-rest':[], 'after-0.3s':[], 'after-60ms':[], 'other':[]}; prev=None
    for h,l in H:
        g=(h-prev)/1e9 if prev else 0; prev=h
        if h-H[0][0]<2e9: continue
        B['after-rest' if g>2 else 'after-0.3s' if .2<=g<=.4 else 'after-60ms' if g<.1 else 'other'].append((l,round(g,2)))
    print(tag,'n',len(H),'|',' | '.join('%s n %d %.2f (%.2f-%.2f)'%(n,len(v),st.median(a for a,b in v),min(a for a,b in v),max(a for a,b in v)) for n,v in B.items() if v), [b for a,b in B['other']][:6])
for r in '123':
    for n in ('unset','tx','keep'):
        try: lat('%s-pause-%s'%(n,r))
        except Exception as e: print(n,r,repr(e))
for r in []:
    for n in ('new','swift'):
        try: lat('%s-pause-%s'%(n,r))
        except Exception as e: print(n,r,repr(e))
