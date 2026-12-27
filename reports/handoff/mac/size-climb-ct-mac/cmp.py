import re,sys,collections,pickle
from load import *
A=P(sys.argv[1]);Q=P(sys.argv[2])
rx=sys.argv[4] if len(sys.argv)>4 else C
fa,fb=funcs(A,rx),funcs(Q,rx)
COND=re.compile(r'^(b\.\w+|cbn?z|tbn?z)\b');DIV=re.compile(r'^[us]div\b');IDX=re.compile(r'\[[xsp0-9]+, [xw]\d');SEL=re.compile(r'^(csel|csinc|csinv|csneg|cset|csetm|cinc|cneg|cinv|ccmp|ccmn|bsl|bit|bif|fcsel)\b')
CALL=re.compile(r'^(bl|b) \{(.*)\}')
def lines(p,s): return [t for _,t,_ in p.body(s)]
def ctr(L):
    return (len(L),sum(bool(COND.match(t)) for t in L),sum(bool(DIV.match(t)) for t in L),sum(bool(IDX.search(t)) for t in L),sum(bool(SEL.match(t)) for t in L))
def mask(L): return [re.sub(r'\b[xwvqdsbh]\d+\b','R',t) for t in L]
def ops(L): return collections.Counter(t.split()[0] for t in L)
def nob(t): return re.sub(r'\.[+-]\d+','.T',t)
def calls(L): return collections.Counter(re.sub(r'_[0-9a-f]{20,}$','',m[2]) for t in L if (m:=CALL.match(t)))
out=open(sys.argv[3],'w'); tot=collections.Counter()
for n in sorted(set(fa)|set(fb)):
    a,b=fa.get(n),fb.get(n)
    if a and b:
        La=sorted(lines(A,x) for x in a);Lb=sorted(lines(Q,x) for x in b)
        h=lambda t:re.sub(r'_[0-9a-f]{20,}','_H',t)
        Ha=[[h(t) for t in L] for L in La];Hb=[[h(t) for t in L] for L in Lb]
        if Ha==Hb: k='same'
        elif [mask(L) for L in Ha]==[mask(L) for L in Hb]: k='registers'
        elif [sorted(nob(t) for t in mask(L)) for L in Ha]==[sorted(nob(t) for t in mask(L)) for L in Hb]: k='order'
        elif [ops(L) for L in La]==[ops(L) for L in Lb]: k='operands'
        else: k='changed'
    else: k='gone' if a else 'new'
    tot[k]+=1
    if k=='same': continue
    ca=[ctr(L) for L in La] if a and b else [ctr(lines(A,x)) for x in a or []]
    cb=[ctr(L) for L in Lb] if a and b else [ctr(lines(Q,x)) for x in b or []]
    x=sum((calls(lines(A,s)) for s in a or []),collections.Counter());y=sum((calls(lines(Q,s)) for s in b or []),collections.Counter())
    print(k,short(n),ca,cb,'-calls',dict(x-y),'+calls',dict(y-x),sep='\t',file=out)
print(dict(tot))
