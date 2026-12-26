import sys,re,os,glob,statistics as st
import xml.etree.ElementTree as ET
O='/private/tmp/claude-501/s/599319929471/scratchpad/mac3/render/ix/'
def rows(f):
    ids={};out=[];cols=None
    for ev,e in ET.iterparse(f,events=('end',)):
        if e.tag=='schema': cols=[c.find('mnemonic').text for c in e.findall('col')]
        if e.get('id'): ids[e.get('id')]=(e.text or '',e.get('fmt'))
        if e.tag=='row':
            r={}
            for c,x in zip(cols,list(e)):
                r[c]=ids[x.get('ref')] if x.get('ref') else (x.text or '',x.get('fmt'))
            out.append(r)
    return out
def spread(v):
    v=sorted(v);n=len(v)
    return (v[(n+1)//2-1],v[(n*99+99)//100-1],v[-1]) if n else (0,0,0)
def one(tag):
    d=float(re.search(r'<duration>([\d.]+)',open(O+tag+'.info').read())[1])*1e9
    lo,hi=d-5.4e9,d-0.2e9
    sw=sorted({int(r['timestamp'][0]) for r in rows(O+tag+'-display-surface-swap.xml') if 'Built-In' in (r['display-name'][1] or '')})
    w=[t for t in sw if lo<=t<=hi]
    g=[(b-a)/1e6 for a,b in zip(w,w[1:])]
    h=[r for r in rows(O+tag+'-hitches.xml') if 'frames' in (r['process'][1] or '')]
    hw=[int(r['duration'][0])/1e6 for r in h if lo<=int(r['start'][0])<=hi]
    up=[r for r in rows(O+tag+'-hitches-updates.xml') if lo<=int(r['start'][0])<=hi and 'frames' in (r['process'][1] or '')]
    ds=[r for r in rows(O+tag+'-displayed-surfaces-interval.xml') if lo<=int(r['start'][0])<=hi]
    lat=[int(r['cpu-to-display-latency'][0])/1e6 for r in ds if r['cpu-to-display-latency'][0]]
    dd=sum(r['direct-to-display'][0]=='1' for r in ds)
    s=spread(g)
    return dict(swaps=len(w),gap=s,over8=sum(x>8.8333 for x in g),over16=sum(x>17.1667 for x in g),nh=len(hw),hms=sum(hw),updates=len(up),lat=spread(lat),nlat=len(lat),direct=dd,surf=len(ds),dur=d/1e9)
if __name__=='__main__':
    for t in sys.argv[1:] or sorted(x[len(O):-5] for x in glob.glob(O+'*.info')):
        try: r=one(t)
        except Exception as e: print(t,'ERR',repr(e)); continue
        print(t,'| dur %.2f swaps %d | gap %.3f %.3f %.3f | over8.3 %d over16.7 %d | hitches %d %.1f ms | CA updates %d | cpu-to-display %.2f %.2f %.2f (n %d) | direct %d/%d'%((r['dur'],r['swaps'])+r['gap']+(r['over8'],r['over16'],r['nh'],r['hms'],r['updates'])+r['lat']+(r['nlat'],r['direct'],r['surf'])))
