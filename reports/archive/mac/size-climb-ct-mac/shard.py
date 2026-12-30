import re,sys,collections
def rd(t):
    fs={};sy={}
    for l in open((f'b/{t}/app.map' if t[0]=='x' else f'../e100/b/{t}/app.map'),errors='replace'):
        m=re.match(r'\[ *(\d+)\] (.*)',l)
        if m and m[1] not in fs and not l.startswith('0x'): fs[m[1]]=m[2].strip().split('/')[-1]; continue
        m=re.match(r'0x[0-9A-Fa-f]+\s+0x([0-9A-Fa-f]+)\s+\[ *(\d+)\] (_blood\$.*)',l)
        if m: sy[m[3].strip()]=(m[2],int(m[1],16))
    return fs,sy
if __name__=='__main__':
    R=re.compile(r'std\.crypto|vulti_app_(blob|xchacha|seal|cosign|key_shares|sshroot|passkey)|mlkem|[._]cryp\.|vulti_app_vault\.(seal|pqid|kdf)|vulti_app_picture')
    for t in sys.argv[1:]:
        fs,sy=rd(t); g=collections.defaultdict(list)
        for s,(f,n) in sy.items(): g[f].append(s)
        c=[f for f in g if any(R.search(s) for s in g[f])]
        print(t,'objects with Blood functions',len(g),'of them with crypto',len(c),'crypto functions',sum(1 for s in sy if R.search(s)),'others in the same objects',sum(1 for f in c for s in g[f] if not R.search(s)))
