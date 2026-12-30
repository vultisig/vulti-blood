#!/usr/bin/env python3
"""Proof that the harness can fail: copies blood/shares out of the repo, makes
one change, builds it, and runs Blood's tests and 2% of every differential.

    python3 -I harness/shares/tools/broken.py <scratch folder> <k>/<n>   the copies whose number is k mod n"""
import os,re,shutil,subprocess,sys,glob
S=os.path.abspath(sys.argv[1]); R=os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
C='(shares\\.c(?:384|256|ed))'
M=[ # name, file glob, regex, replacement
('share not checked','sharing_*',r'if !'+C+r'\.same\('+C+r'\.times_base\(share\), want\)','if false'),
('proof not checked','sharing_*',r'if !'+C+r'\.same\(left, right\)','if false'),
('id checked before the first draw','sharing_*',r'(let constant = '+C+r'\.random_scalar\(\)\?)',r'let _ = \2.id_scalar(dealer)?\n    \1'),
('Lagrange sign','lagrange_*',r'xj\.sub\(xi\)','xi.sub(xj)'),
('epoch wraps','sharing_*',r'if old_public\.epoch == 4294967295 \{ fail \.EpochMismatch \}\n    let epoch = old_public\.epoch \+ 1','let epoch = old_public.epoch.wrapping_add(1)'),
('hash length little-endian','group_*',r'store_u32_be_slice','store_u32_le_slice'),
('a second dealing not noticed','sharing_*',r'if twice \|\| ','if '),
('constant of a reshare not checked','sharing_*',r'if !'+C+r'\.same\('+C+r'\.point\(dealings\[at\]\.commitments\[0\]\), expected\)','if false'),
('Ed25519 torsion not checked','group_ed*',r' \|\| !shares\.frost\.edwards\.is_torsion_free\(p\)',''),
('u32 big-endian','rng*',r'load_u32_le','load_u32_be'),
('short hex scalar refused','group_p*',r'let _ = shares\.json\.hex_of\(v, mut x\)\?','if shares.json.hex_of(v, mut x)? != x.len() { fail .BadJson }'),
('random scalar reduced, not rejected','group_p*',r'try \{ return shares\.p(384|256)\.Scalar\.from_bytes\(bytes\)\? \} catch \{ _ => \{\} \}',r'return shares.p\1.Scalar.reduce(bytes)'),
('id times a point loses a bit','sharing_*',r'if x & top != 0 \{ acc','if x & top != 0 && top != 2 { acc'),
('parts hashed together lost when there is no room','group_*',r'    if at \+ 4 \+ p\.len\(\) > HELD \{\n        h\.update\(held\[0\.\.at\]\)','    if at + 4 + p.len() > HELD {'),
('parts: the share of k left out','sharing_*',r'if pq is \.Some\(x\) \{ k = \(move k\)\.with_pq\(x\) \}','if pq is .Some(x) && x.is_zero() == 1 { k = (move k).with_pq(x) }'),
]
k,n=map(int,sys.argv[2].split('/'))
env=dict(os.environ,PATH=os.environ['PATH']+':'+os.path.expanduser('~/.blood/bin'),BLOOD_TOOLCHAIN_AUTO='0',BLOOD_OFFLINE='1',CARGO_TARGET_DIR=f'{R}/target/m-shares-broken{k}')
for j,(name,g,a,b) in enumerate(M):
    if j%n!=k: continue
    d=f'{S}/broken/sh{j}'; shutil.rmtree(d,ignore_errors=True); os.makedirs(d)
    for f in glob.glob(R+'/blood/shares/*.blood'): shutil.copy(f,d)
    hits=0
    for f in glob.glob(f'{d}/{g}.blood'):
        t,c=re.subn(a,b,open(f).read()); hits+=c; open(f,'w').write(t)
    if not hits: print(name,'NOTHING CHANGED'); continue
    t=subprocess.run(['blood','test'],cwd=d,env=env,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True).stdout.strip().split('\n')[-1]
    o=f'{S}/broken/shout{j}'
    r=subprocess.run([R+'/harness/shares/build-blood.sh'],env=dict(env,VSH_PKG=d,VSH_OUT=o),capture_output=True,text=True)
    if r.returncode: print(name,'BUILD',r.stderr[-600:],r.stdout[-600:]); continue
    e=dict(env,VSH_BLOOD_LIB_DIR=o,VSH_PERCENT='2')
    r=subprocess.run('cargo test --offline --locked --release -j 2 --no-fail-fast -- --nocapture --test-threads 1',shell=True,cwd=R+'/harness/shares',env=e,capture_output=True,text=True)
    parts=re.findall(r'(\S+): seed.*?comparisons (\d+), refused by both \d+, mismatches (\d+)',r.stdout,re.S|re.M)
    tests=re.findall(r'^test (\S+) \.\.\. FAILED|FAILED',r.stdout,re.M)
    print(f"{j} {name} | places {hits} | blood {re.findall(r'passed=.*?failed=[0-9]+',t)} | "+', '.join(f'{p} {m}/{c}' for p,c,m in parts if m!='0')+f' | parts seen {len(parts)}, tests failed {len(re.findall(chr(94)+chr(32)*4+r"\w+$",r.stdout[r.stdout.find(chr(10)+chr(102)+"ailures:"):],re.M))}',flush=True)
