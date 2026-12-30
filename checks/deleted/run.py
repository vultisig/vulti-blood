"""Each refusing check of a port deleted, one at a time: does its harness notice? See README.md."""
import re,os,signal,sys,subprocess,shutil,threading,queue
R=os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))); W=R+'/target/deleted'
H={'mldsa':dict(lib='VD_BLOOD_LIB_DIR',a='libvd_mldsa.a',env={'VD_SCALE':'10'},files=['mldsa.blood','poly.blood']),
'mlkem':dict(lib='VB_MLKEM_LIB_DIR',a='libvb_mlkem.a',env={'MLKEM_N':'1000'},files=['mlkem.blood']),
'p256':dict(lib='VP_BLOOD_LIB_DIR',a='libvp_p256.a',env={'VP_PERCENT':'5'},files=['ecdsa.blood','point.blood','mont.blood','h2c.blood']),
'p384':dict(lib='VQ_BLOOD_LIB_DIR',a='libvq_p384.a',env={'VQ_PERCENT':'5'},files=['ecdsa.blood','point.blood','mont.blood']),
'frost':dict(lib='VF_BLOOD_LIB_DIR',a='libvf_frost.a',env={'VF_SCALE':'0.05','VF_THREADS':'2'},files=['frost.blood','ed25519.blood','edwards.blood'])}
# What the pattern below does not see: (package, file, line, in its place, name).
X=[('mlkem','mlkem.blood','let bad: u8 = differ(ct, c2[0..CT_LEN])','let bad: u8 = 0; let _ = differ(ct, c2[0..CT_LEN])','decaps: never the rejection secret'),
('mlkem','mlkem.blood','if c0 >= 3329 || c1 >= 3329 { ok = false }','if c1 >= 3329 { ok = false }','check_ek without c0'),
('mlkem','mlkem.blood','if c0 >= 3329 || c1 >= 3329 { ok = false }','if c0 >= 3329 { ok = false }','check_ek without c1'),
('mlkem','mlkem.blood','if c0 >= 3329 || c1 >= 3329 { ok = false }','if c0 > 3329 || c1 > 3329 { ok = false }','check_ek takes q itself'),
('frost','ed25519.blood','    std.crypto.ct_eq(rb, signature[0..32])','    let _ = std.crypto.ct_eq(rb, signature[0..32])\n    true','ed25519 verify without R compare'),
('frost','frost.blood','    if !holds(a, s.r, s.c, z) {','    if false && !holds(a, s.r, s.c, z) {','aggregate gives an unchecked signature'),
('frost','frost.blood','    if bad is .Some(e) { fail e }','','sign: error dropped'),
]
def muts(m):
    yield ('BASE',None,None,None)
    for f in H[m]['files']:
        L=open(f'{R}/blood/{m}/{f}').read().split('\n')
        for i,l in enumerate(L):
            x=re.match(r'(\s*)if (.*) \{ (fail \.\w+|return false|return \.None) \}\s*$',l)
            if not x or 'Room' in x[3]: continue
            parts=x[2].split(' || ')
            if len(parts)==1 or any(p.count('(')!=p.count(')') for p in parts): yield (f'{f}:{i+1} {l.strip()}',f,i,'')
            else:
                for k in range(len(parts)): yield (f'{f}:{i+1} without `{parts[k]}` {x[3]}',f,i,f"{x[1]}if {' || '.join(parts[:k]+parts[k+1:])} {{ {x[3]} }}")
    for p,f,old,new,name in X:
        if p!=m: continue
        L=open(f'{R}/blood/{m}/{f}').read().split('\n')
        i=[k for k,l in enumerate(L) if l.strip()==old.strip()]
        assert len(i)==1,(name,i)
        yield (f'{f}:{i[0]+1} {name}',f,i[0],L[i[0]].replace(old.strip(),new.strip()) if new else '')
def run(m,mu,lane,env2={},tests=None):
    name,f,i,new=mu; h=H[m]; d=f'{W}/l{lane}'; p=f'{d}/{m}'; shutil.rmtree(p,ignore_errors=True)
    shutil.copytree(f'{R}/blood/{m}',p,ignore=shutil.ignore_patterns('.blood'))
    if f:
        L=open(f'{p}/{f}').read().split('\n'); L[i]=new; open(f'{p}/{f}','w').write('\n'.join(L))
    lib=f'{d}/lib-{m}'; shutil.rmtree(lib,ignore_errors=True); os.makedirs(lib)
    e=dict(os.environ,BLOOD_CACHE_DIR=f'{d}/cache',BLOOD_OFFLINE='1',BLOOD_TOOLCHAIN_AUTO='0',CARGO_NET_OFFLINE='true')
    b=subprocess.run(['blood','build',m,'--release','--emit','staticlib','-o',f'{lib}/{h["a"]}'],cwd=p,env=e,capture_output=True,text=True)
    if b.returncode: return 'NOTBUILT '+(b.stdout+b.stderr)[:160].replace('\n',' ')
    e.update({h['lib']:lib,'CARGO_TARGET_DIR':f'{d}/t-{m}'}); e.update(h['env']); e.update(env2)
    e['CARGO_PROFILE_RELEASE_LTO']='off'; e['CARGO_PROFILE_TEST_LTO']='off'
    # A session of its own: a copy that never ends is stopped with its test program.
    t=subprocess.Popen(['cargo','test','--release','--offline','--locked','--no-fail-fast']+(tests or []),cwd=f'{R}/harness/{m}',env=e,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,start_new_session=True)
    try: o,_=t.communicate(timeout=1500)
    except subprocess.TimeoutExpired:
        os.killpg(t.pid,signal.SIGKILL); t.communicate(); return 'TIMEOUT'
    bad=re.findall(r'^test (\S+) \.\.\. FAILED',o,re.M)
    if t.returncode==0: return 'SURVIVED' if f else 'BASE OK'
    if not bad: return 'ENDED '+o[-200:].replace('\n',' ')
    return 'caught by '+','.join(bad[:4])
if __name__=='__main__':
    ms=sys.argv[1].split(','); lanes=int(sys.argv[2]) if len(sys.argv)>2 else 3; os.makedirs(W,exist_ok=True); q=queue.Queue()
    for m in ms:
        for mu in muts(m): q.put((m,mu))
    print(q.qsize(),'copies',flush=True)
    def go(k):
        while True:
            try: m,mu=q.get_nowait()
            except queue.Empty: return
            said=run(m,mu,k); print(f'{m} | {mu[0]} | {said}',flush=True)
    T=[threading.Thread(target=go,args=(k,)) for k in range(lanes)]
    [t.start() for t in T]; [t.join() for t in T]
