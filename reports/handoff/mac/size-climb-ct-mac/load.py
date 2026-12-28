import re,struct,bisect,collections
C=r'std\.crypto|vulti_app_(blob|xchacha|seal|cosign|key_shares|sshroot|passkey)|mlkem|[._]cryp\.|vulti_app_vault\.(seal|pqid|kdf)|vulti_app_picture'
B='SCRATCH/mac3/e100/b/'
def short(n):
    n=re.sub(r'^_?blood\$','',n); n=re.sub(r'\$[0-9a-f]{32}$','',n); return re.sub(r'priv\.\w+?\.','',n)
class P:
    def __init__(s,tag,dis=None,b=B):
        b='SCRATCH/mac3/e102/b/' if tag[0]=='x' else b; s.syms=[]; s.exe=b+tag+'/vulti-ui'
        on=False
        for l in open(b+tag+'/app.map',errors='replace'):
            if l.startswith('# Symbols'): on=True;continue
            if l.startswith('# Dead'):break
            p=l.rstrip('\n').split('\t')
            if on and len(p)==3 and p[0].startswith('0x'):
                s.syms.append((int(p[0],16),int(p[1],16),p[2].split('] ',1)[-1],p[2].split(']')[0].strip('[ ')))
        s.syms.sort(); s.addr=[x[0] for x in s.syms]
        s.ins={}
        for l in open(dis or tag+'.dis'):
            m=re.match(r'^([0-9a-f]{9,}):\s+(\S.*)$',l)
            if m: s.ins[int(m[1],16)]=re.sub(r'\s+',' ',re.sub(r'\s*[;<].*','',m[2])).strip()
    def at(s,a):
        i=bisect.bisect_right(s.addr,a)-1
        while i>=0 and s.syms[i][1]==0 and i>0 and s.syms[i-1][0]==s.syms[i][0]: i-=1
        x=s.syms[i]; return x,a-x[0]
    def dig(s,a,z,deep=1):
        import hashlib
        d=s.raw[a-0x100000000:a-0x100000000+z]
        if deep and z%8==0:
            o=b''
            for w in struct.unpack('<%dQ'%(z//8),d):
                t=w&0xfffffffff; t=t if t>=0x100000000 else t+0x100000000
                if w>>52 and 0x100001000<t<0x101000000 or (w&0xfffffffff)>=0x100000000 and t<0x101000000:
                    y,k=s.at(t); o+=(s.dig(y[0],y[1],0)+str(k)).encode()
                else: o+=struct.pack('<Q',w)
            d=o
        return hashlib.sha1(d).hexdigest()[:10]
    def what(s,v):
        x,o=s.at(v); a,z,n,_=x
        if 'lsite_' in n: return n+'+%d'%o
        if 'l_anon' in n or 'literal' in n or 'cstr' in n or '.str' in n or n.startswith('L') or n.startswith('l_') or 'blame' in n.lower() or n in('','anon'):
            import hashlib
            return 'const:%s+%d'%(s.dig(a,z),o)
        return short(n)+'+%d'%o
    def body(s,sym):
        """normalised instruction list, targets by name"""
        a,z,n,_=sym; out=[]; page={}
        if not hasattr(s,'raw'): s.raw=open(s.exe,'rb').read()
        for q in range(a,a+z,4):
            t=s.ins.get(q)
            if t is None: continue
            m=re.search(r'0x([0-9a-f]{9,})',t)
            if m and re.match(r'(adrp?|bl?|b\.\w+|cbn?z|tbn?z) ',t):
                v=int(m[1],16); y,o=s.at(v)
                r=re.match(r'adrp (x\d+)',t)
                if r: page[r[1]]=v; t='adrp '+r[1]+' PAGE'
                elif a<=v<a+z: t=t.replace(m[0],'.%+d'%((v-q)//4))
                else: t=t.replace(m[0],'{'+short(y[2])+('+%d'%o if o else '')+'}')
            else:
                r=re.match(r'add (x\d+), (x\d+), #0x([0-9a-f]+)$',t); l=re.match(r'(\S+) (.*)\[(x\d+)(?:, #0x([0-9a-f]+))?\]$',t)
                if r and r[2] in page: t='add %s, %s, DATA %s'%(r[1],r[2],s.what(page[r[2]]+int(r[3],16)))
                elif l and l[3] in page: t='%s %s[%s, DATA %s]'%(l[1],l[2],l[3],s.what(page[l[3]]+int(l[4] or '0',16)))
                w=re.match(r'(?:ldp|ldnp) (\w+), (\w+)|(?!st|cmp|cmn|tst|cb|tb|b)\S+ (\w+)',t)
                if w and not t.startswith('adrp'):
                    for g in w.groups():
                        if g: page.pop('x'+g[1:],None)
            out.append((q,t,None))
        while out and out[-1][1] in('nop','udf #0x0'): out.pop()
        return out
def funcs(p,rx=C):
    r=re.compile(rx); d=collections.defaultdict(list)
    tx=[x for x in p.syms if x[0] in p.ins]
    for x in tx:
        if r.search(x[2]) and x[1]: d[re.sub(r'priv\.\w+?\.','',re.sub(r'\$[0-9a-f]{32}$','',x[2]))].append(x)
    return d
