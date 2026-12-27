from parse import *
def lat(tag):
    d=float(re.search(r'<duration>([\d.]+)',open(O+tag+'.info').read())[1])*1e9
    sw={r['swap-id'][0]:int(r['timestamp'][0]) for r in rows(O+tag+'-display-surface-swap.xml') if 'Built-In' in (r['display-name'][1] or '')}
    up={}
    for r in rows(O+tag+'-hitches-updates.xml'):
        if r['containment-level'][0]!='0' or 'frames' not in (r['process'][1] or ''): continue
        s=int(r['start'][0])
        if d-5.4e9<=s<=d-0.2e9 and r['swap-id'][0] in sw: up[r['swap-id'][0]]=(s,int(r['duration'][0]))
    a=[(sw[k]-s)/1e6 for k,(s,u) in up.items()]; b=[(sw[k]-s-u)/1e6 for k,(s,u) in up.items()]; c=[u/1e6 for s,u in up.values()]
    print(tag,'n',len(a),'commit begin->display %.2f %.2f %.2f'%spread(a),'| commit end->display %.2f %.2f %.2f'%spread(b),'| commit length %.2f %.2f %.2f'%spread(c))
for s in ('list1000','push','ring','resize','glass','type'):
    for r in '123':
        try: lat('swift-%s-%s'%(s,r))
        except Exception as e: print(s,r,repr(e))
for n in ('before','after'):
    for r in '123':
        try: lat(n+'-resize-'+r)
        except Exception as e: print(n,r,repr(e))
