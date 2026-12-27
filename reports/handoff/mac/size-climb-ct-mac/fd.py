import sys,difflib
from load import *
import pickle,os
def get(tag):
    f=tag+'.pkl'
    if os.path.exists(f): return pickle.load(open(f,'rb'))
    p=P(tag); pickle.dump(p,open(f,'wb')); return p
def find(p,n): return [x for x in p.syms if x[1] and x[0] in p.ins and short(x[2]).startswith(n) and re.fullmatch(re.escape(n)+r'(_[0-9a-f]{20,})?',short(x[2]))]
if __name__=='__main__':
    A,Q=get('base'),get('q')
    for n in sys.argv[1:]:
        for a,b in zip(find(A,n),find(Q,n)):
            x=[t for _,t,_ in A.body(a)];y=[t for _,t,_ in Q.body(b)]
            print('##',n,len(x),len(y))
            for l in difflib.unified_diff(x,y,lineterm='',n=2): print(l)
