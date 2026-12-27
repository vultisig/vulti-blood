# steptable.py: per step the longest time the text before was still shown, uncovered and covered runs, new and before
import sys,re,glob,io,contextlib
src=open('seccheck.py').read()
def run(f):
    b=io.StringIO(); old=sys.argv; sys.argv=['x',f]
    s=src.replace("print('==',f","OUT.append((res,)) if 0 else print('==',f").replace("worst=sorted","RES.update({k:v for k,v in res.items()});worst=sorted")
    RES={}
    with contextlib.redirect_stdout(b): exec(s,{'RES':RES,'OUT':[],'__name__':'x'})
    sys.argv=old; return RES
G={'new':['sec-new-1.txt','sec-new-2.txt','sec-new-3.txt'],'before':['sec-bef-1.txt','sec-bef-2.txt','sec-bef-3.txt'],
 'new, covered':sorted(glob.glob('sec-new-cov-[2-5].txt')),'before, covered':sorted(glob.glob('sec-bef-cov-[2-5].txt'))}
R={k:[run(f) for f in v] for k,v in G.items()}
steps=sorted({s for v in R.values() for r in v for s in r},key=lambda s:int(s.split('-')[0]))
print('step\t'+'\t'.join(R))
for s in steps: print(s+'\t'+'\t'.join(' / '.join('%.0f'%(r[s][0]*1000) if s in r else '-' for r in v) for v in R.values()))
