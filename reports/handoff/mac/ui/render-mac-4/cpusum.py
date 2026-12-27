import re,statistics as st,collections
d=collections.defaultdict(lambda:collections.defaultdict(list));k=None
for l in open('SCRATCH/mac3/e50/cpu.txt'):
    if l.startswith('=='): _,n,s,*_=l.split(); k=(s,n); d[k]['app'].append([]); d[k]['ws'].append([]); d[k]['idle'].append([]); continue
    m=re.match(r'\s*\d+\s+(\S+)\s+([\d.]+)\s+(\d+)',l)
    if m: d[k]['ws' if m[1]=='WindowServer' else 'app'][-1].append(float(m[2])); m[1]!='WindowServer' and d[k]['idle'][-1].append(int(m[3]))
for k,v in d.items():
    f=lambda x:'%.1f (rounds %s)'%(st.median(sum(x,[])),', '.join('%.1f'%st.median(r) for r in x))
    print('| %s | %s | %s | %s | %s |'%(k[0],k[1],f(v['app']),f(v['ws']),', '.join(str(r[-1]-r[0]) for r in v['idle'])))
