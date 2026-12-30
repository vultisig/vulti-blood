"""slice.py <function>...: every conditional branch, division and indexed access of the tip's function that the base's function of that name has
not in the same form, each with what it is made of (a backward slice inside the function, registers replaced by what was put in them)."""
import sys
from fd import *
COND=re.compile(r'^(b\.\w+|cbn?z|tbn?z)\b');DIV=re.compile(r'^[us]div\b');IDX=re.compile(r'\[(x\d+|sp), ([xw]\d+)')
def norm(r): return 'x'+r[1:] if r[0]=='w' else r
def exprs(p,s):
    b=p.body(s); res=[]
    def val(r,i,d):
        r=norm(r)
        if r in('xzr','x31'): return '0'
        if d==0: return '..'
        j=i-1; hop=0
        while j>=0 and hop<400:
            t=b[j][1]; o=t.split()[0]
            if o in('bl','blr') and r[0]=='x' and r[1:].isdigit() and int(r[1:])<18:
                return ('ret%s{%s}'%(r[1:],t[4:-1][-60:] if '{' in t else 'ptr')) if int(r[1:])<2 else 'clobbered'
            m=re.match(r'(\S+) (\w+)(?:, (.*))?$',t)
            if m and not o.startswith(('st','cmp','cmn','tst','cb','tb','ccmp')) and o not in('b','ret'):
                ds=[m[2]]
                if o.startswith('ldp'): ds.append(m[3].split(',')[0].strip())
                if any(re.fullmatch(r'[xw]\d+',q) and norm(q)==r for q in ds):
                    a=t[len(o)+1:].split(', ',1)[1] if ', ' in t else ''
                    def sub(m2):
                        return m2[0] if m2[0] in('sp','wzr','xzr') or norm(m2[0])=='x29' else val(m2[0],j,d-1)
                    return o+'('+re.sub(r'\b[xw]\d+\b',sub,a)+')'
            j-=1; hop+=1
        return 'arg:'+r if j<0 else r
    def flags(i,d):
        for j in range(i-1,-1,-1):
            t=b[j][1]; o=t.split()[0]
            if o in('cmp','cmn','tst','adds','subs','ands','ccmp','ccmn','adcs','sbcs','fcmp','bics','negs'):
                a=t[len(o)+1:]
                if o in('adds','subs','ands','adcs','sbcs','bics'): a=a.split(', ',1)[1]
                e=o+'('+re.sub(r'\b[xw]\d+\b',lambda m2:val(m2[0],j,d),a)+')'
                if o.startswith('ccm'): e+=' after '+flags(j,d-1)
                return e
            if o in('bl',): return 'flags after call'
        return '?'
    for i,(q,t,_) in enumerate(b):
        o=t.split()[0]
        if COND.match(t):
            if o.startswith('b.'): e=o+' '+flags(i,3)
            else:
                r=t.split()[1].strip(','); e=o+' '+val(r,i,3)+(' bit '+t.split(', ')[1] if o[0]=='t' else '')
            res.append(('branch',i,t,e))
        elif DIV.match(t): res.append(('div',i,t,t))
        elif (m:=IDX.search(t)): res.append(('index',i,t,o+' [%s + %s]'%(val(m[1],i,2) if m[1]!='sp' else 'sp',val(m[2],i,3))))
    return res
if __name__=='__main__':
    A,Q=get('base'),get('q'); all_='-a' in sys.argv
    for n in [a for a in sys.argv[1:] if a!='-a']:
        qa=find(A,n); have=collections.Counter()
        key=lambda e:re.sub(r'\b(sp|x29)?, #-?0x[0-9a-f]+\]','M]',re.sub(r'\[(sp|x29)[^\]]*\]','[S]',e))
        for s in qa:
            for k,i,t,e in exprs(A,s): have[k,key(e)]+=1
        for s in find(Q,n):
            r=exprs(Q,s); new=[]
            h=have.copy()
            for k,i,t,e in r:
                if h[k,key(e)]>0 and not all_: h[k,key(e)]-=1
                else: new.append((k,i,t,e))
            print('##',short(s[2])[:90],'branches/index/div in tip',len(r),'not in base in this form',len(new),'' if qa else '(no such function in base)')
            for k,i,t,e in new: print('  +%d %s | %s | %s'%(i,k,t[:40],e[:230]))
