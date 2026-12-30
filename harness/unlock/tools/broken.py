#!/usr/bin/env python3
"""Proof that the harness can fail: copies blood/unlock out of the repo, makes
one change, builds it, and runs Blood's tests and 2% of every differential.

    python3 -I harness/unlock/tools/broken.py <scratch folder> <k>/<n>   the copies whose number is k mod n"""
import os,re,shutil,subprocess,sys,glob
S=os.path.abspath(sys.argv[1]); R=os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
C='(shares\\.c(?:384|256|ed))'
M=[ # name, file glob, regex, replacement
('threshold not checked','unlock_*',r'if partials\.len\(\) < need \{ fail \.NotEnoughDevices \{ need, have: partials\.len\(\) \} \}','if partials.len() < need { need = partials.len() }'),
('the first equation not checked','unlock_*',r'if !\(ok1 && ok2\)','if !ok2'),
('the second equation not checked','unlock_*',r'if !\(ok1 && ok2\)','if !ok1'),
('epoch not checked','unlock_*',r'if p\.epoch != public\.epoch \{ fail \.EpochMismatch \}',''),
('epoch looked at after the proof','unlock_*',r'(if p\.epoch != public\.epoch \{ fail \.EpochMismatch \})(.*?)(        acc = )',r'\2        \1\n\3'),
('all partials used, not the first few','unlock_*',r'for i in 0\.\.need \{\n        let p','for i in 0..partials.len() {\n        let p'),
('the same device twice','unlock_*',r'    unlock\.shares\.check_ids\(ids\)\?\n',''),
('weighted by another set','unlock_*',r'lagrange_at_zero\(p\.id, ids\)','lagrange_at_zero(p.id, public.verification_shares.keys())'),
('the id left out of the hash','unlock_*',r'\[who, b\[0\]','[b[0]'),
('the ephemeral left out of the hash','unlock_*',r'b\[0\], b\[1\], b\[2\]','b[0], b[2]'),
('nonce drawn first','unlock_*',r'(    let point = [^\n]*times\(r, secret\)\)\?\n)(    let k = [^\n]*\n    defer k\.wipe\(\)\n)',r'\2\1'),
('co-signers not known','unlock_*',r'public\.verification_share\(p\.id\)','public.verification_shares.get(p.id)'),
]
k,n=map(int,sys.argv[2].split('/'))
env=dict(os.environ,PATH=os.environ['PATH']+':'+os.path.expanduser('~/.blood/bin'),BLOOD_TOOLCHAIN_AUTO='0',BLOOD_OFFLINE='1',CARGO_TARGET_DIR=f'{R}/target/m-unlock-broken{k}')
for j,(name,g,a,b) in enumerate(M):
    if j%n!=k: continue
    d=f'{S}/broken/un{j}'; shutil.rmtree(d,ignore_errors=True); os.makedirs(d)
    for f in glob.glob(R+'/blood/unlock/*.blood'): shutil.copy(f,d)
    hits=0
    for f in glob.glob(f'{d}/{g}.blood'):
        t,c=re.subn(a,b,open(f).read(),flags=re.S); hits+=c; open(f,'w').write(t)
    if not hits: print(name,'NOTHING CHANGED'); continue
    t=subprocess.run(['blood','test'],cwd=d,env=env,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True).stdout.strip().split('\n')[-1]
    o=f'{S}/broken/unout{j}'
    r=subprocess.run([R+'/harness/unlock/build-blood.sh'],env=dict(env,VUN_PKG=d,VUN_OUT=o),capture_output=True,text=True)
    if r.returncode: print(name,'BUILD',r.stderr[-600:],r.stdout[-600:]); continue
    e=dict(env,VUN_BLOOD_LIB_DIR=o,VUN_PERCENT='2')
    r=subprocess.run('cargo test --offline --locked --release -j 2 --no-fail-fast -- --nocapture --test-threads 1',shell=True,cwd=R+'/harness/unlock',env=e,capture_output=True,text=True)
    parts=re.findall(r'(\S+): seed.*?comparisons (\d+), refused by both \d+, mismatches (\d+)',r.stdout,re.S|re.M)
    tests=re.findall(r'^test (\S+) \.\.\. FAILED|FAILED',r.stdout,re.M)
    print(f"{j} {name} | places {hits} | blood {re.findall(r'passed=.*?failed=[0-9]+',t)} | "+', '.join(f'{p} {m}/{c}' for p,c,m in parts if m!='0')+f' | parts seen {len(parts)}, tests failed {len(re.findall(chr(94)+chr(32)*4+r"\w+$",r.stdout[r.stdout.find(chr(10)+chr(102)+"ailures:"):],re.M))}',flush=True)
