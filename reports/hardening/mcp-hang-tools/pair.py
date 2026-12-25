# pair.py SEED OUT: the fixed Swift helpers against the fixed vulti-relay, byte for byte, with no app
import subprocess,random,sys,time,struct
O=sys.argv[2].rstrip('/')+'/'   # what build.sh wrote
S=O+'mcp'; R=[O+'vulti-relay','mcp']
env={'HOME':'/nonexistent','VULTI_AGENT_SOCKET':'/nonexistent/a','VULTI_BROWSER_SOCKET':'/nonexistent/b','VULTI_APP':'/nonexistent'}
def run(c,d,pieces=None):
    p=subprocess.Popen(c,stdin=-1,stdout=-1,env=env)
    if pieces is None: return p.communicate(d)[0]
    import threading
    out=[]; t=threading.Thread(target=lambda: out.append(p.stdout.read())); t.start()
    i=0
    for n in pieces: p.stdin.write(d[i:i+n]); p.stdin.flush(); i+=n
    p.stdin.write(d[i:]); p.stdin.close(); t.join(); p.wait(); return out[0]
d=open(O+'lines','rb').read()
a,b=run([S],d),run(R,d)
print('random lines, a third damaged, some not UTF-8:',d.count(b'\n'),'lines;',a.count(b'\n'),'answers; same:',a==b)
r=random.Random(int(sys.argv[1])); L=1<<20; same=0; n=0; ans={}
src=[x for x in d.split(b'\n') if x.strip()]
for k in range(int(sys.argv[3]) if len(sys.argv) > 3 else 400):
    x=r.choice(src).strip()
    pad=b'"p":"'+r.choice([b'y',b'\xff',b'\\n',b'{'])*1
    size=r.choice([L-40,L-1,L,L+1,L+2,L+3,L+70000,2*L,3*L+5])
    fill=max(0,size-len(x)-8)
    # Padded inside: at the front or at the back of the object; or whatever the line is, with spaces.
    c=r.choice([b'y',b'[',b'\xff'])
    if x[:1]==b'{' and x[-1:]==b'}' and len(x)>2 and r.random()<.8:
        m=b'"p":"'+c*fill+b'"'
        x=b'{'+m+b','+x[1:] if r.random()<.5 else x[:-1]+b','+m+b'}'
    else: x=x+b' '*fill
    if r.random()<.1: x=x[:-r.randint(1,5)]
    line=x+r.choice([b'\n',b'\r\n'])+b'{"id":"next"}\n'
    pc=[r.choice([1,1000,65536,L,L+1,L+2]) for _ in range(r.randint(0,4))]
    a,b=run([S],line,pc),run(R,line,pc)
    n+=1; same+=a==b
    if a!=b: print('DIFFERS',a[:200],b[:200],line[:80],len(line))
    for w in a.split(b'\n')[:-2]: 
        key=('null' if b'"id":null' in w else 'id')+(' too large' if b'-32600' in w else ' no app'); ans[key]=ans.get(key,0)+1
print('long lines in pieces:',n,'same:',same,ans)
fr=lambda b: struct.pack('<I',len(b))+b
h=b''.join(fr(bytes(r.randrange(256) for _ in range(20))+b'x'*r.choice([0,L-20,L-19,L*5])) for _ in range(60))+b'\xff\xff\xff\xff'
a,b=run([O+'host'],h),run([R[0]],h); print('browser host, 60 frames, no app: same:',a==b,a.count(b'too large'),'too large')
