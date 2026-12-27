"""speed_table.py <folder of speed.sh> <name> ...: its runs as a table."""
import sys,glob,re,statistics as st
O,names=sys.argv[1],sys.argv[2:]
def read(n,e):
    t={}
    for f in sorted(glob.glob(f'{O}/{n}-{e}.run*')):
        for l in open(f):
            c=[x.strip().strip('*') for x in l.split('|')]
            if len(c)>4 and re.fullmatch(r'[\d.]+',c[4] or 'x'): t.setdefault(c[1],[]).append(float(c[4]))
    return t
T={(n,e):read(n,e) for n in names for e in('own','clang')}
print('| Row |',' | '.join(f'{n}, {e}' for e in('own','clang') for n in names),'| |'); print('|---|'+'---|'*(2*len(names)+1))
for row in T[names[0],'own']:
    out=[];mark=[]
    for e in('own','clang'):
        v=[T[n,e].get(row,[]) for n in names]
        out+=[f'{st.median(x):.2f}' if x else '-' for x in v]
        if v[0] and v[-1] and st.median(v[-1])-st.median(v[0])>max(.05,max(v[0])-min(v[0])): mark.append('slower, '+e)
        if v[-1] and st.median(v[-1])>1: mark.append('over 1.00, '+e)
    print(f'| {row} |',' | '.join(out),'|','; '.join(mark),'|')
