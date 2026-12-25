#!/usr/bin/env python3
"""Proof that the harness can fail: copies blood/cosign out of the repo, makes
one change, builds it, and runs Blood's tests and 2% of every differential.

    python3 -I harness-cosign/tools/broken.py <scratch folder> <k>/<n>   the copies whose number is k mod n"""
import os,re,shutil,subprocess,sys,glob
S=os.path.abspath(sys.argv[1]); R=os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
C='(shares\\.c(?:384|256|ed))'
M=[ # name, file glob, regex, replacement
('the mask added by both','cosign',r'mx = mx\.neg\(\)\n        mk = mk\.neg\(\)','mx = mx'),
('the higher id adds','cosign',r'if share\.id != lowest','if share.id == lowest'),
('k not masked','cosign',r'\.mul\(k_me\)\.add\(mk\)','.mul(k_me)'),
('both masks under one label','cosign',r'hash_to_scalar\(MASK_K','hash_to_scalar(MASK_X'),
('the share not checked against the members','cosign',r'    if !cosign\.shares\.c384\.same\(cosign\.shares\.c384\.times\(cosign\.shares\.c384\.generator\(\), x\)','    if false && !cosign.shares.c384.same(cosign.shares.c384.times(cosign.shares.c384.generator(), x)'),
('epoch of a part not checked','cosign',r'    for i in 0\.\.parts\.len\(\) \{ if parts\[i\]\.epoch != public\.epoch \{ fail \.EpochMismatch \} \}\n',''),
('a taken co-signer id allowed','cosign',r' \|\| public\.cosigners\.get\(new_id\)\.is_some\(\)',''),
('id 16 a co-signer','cosign',r'pub const LAST: u8 = 15','pub const LAST: u8 = 16'),
('a threshold of three allowed','cosign',r' \|\| public\.threshold != 2',''),
('a non-member participant allowed','cosign',r'    for i in 0\.\.participants\.len\(\) \{\n        if public\.verification_shares\.get\(participants\[i\]\)\.is_none\(\) \{ fail \.BadDeviceId \}\n    \}\n',''),
('a co-signer may prove it holds','cosign',r'public\.verification_shares\.get\((share|proof)\.id\)',r'public.verification_share(\1.id)'),
('context left out of the proof','cosign',r'\[who, a, b, context\]','[who, a, b]'),
('epoch of a proof not checked','cosign',r'    if proof\.epoch != public\.epoch \{[^\n]*\n',''),
('another label on a sealed part','cosign',r'vulti/cosign-part/v1','vulti/cosign-part/v2'),
]
k,n=map(int,sys.argv[2].split('/'))
env=dict(os.environ,PATH=os.path.expanduser('~/.blood/bin:')+os.environ['PATH'],BLOOD_TOOLCHAIN_AUTO='0',BLOOD_OFFLINE='1',CARGO_TARGET_DIR=f'{R}/target/m-cosign-broken{k}')
for j,(name,g,a,b) in enumerate(M):
    if j%n!=k: continue
    d=f'{S}/broken/co{j}'; shutil.rmtree(d,ignore_errors=True); os.makedirs(d)
    for f in glob.glob(R+'/blood/cosign/*.blood'): shutil.copy(f,d)
    hits=0
    for f in glob.glob(f'{d}/{g}.blood'):
        t,c=re.subn(a,b,open(f).read(),flags=re.S); hits+=c; open(f,'w').write(t)
    if not hits: print(name,'NOTHING CHANGED'); continue
    t=subprocess.run(['blood','test'],cwd=d,env=env,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True).stdout.strip().split('\n')[-1]
    o=f'{S}/broken/coout{j}'
    r=subprocess.run([R+'/harness-cosign/build-blood.sh'],env=dict(env,VCO_PKG=d,VCO_OUT=o),capture_output=True,text=True)
    if r.returncode: print(name,'BUILD',r.stderr[-600:],r.stdout[-600:]); continue
    e=dict(env,VCO_BLOOD_LIB_DIR=o,VCO_PERCENT='2')
    r=subprocess.run('cargo test --offline --locked --release -j 2 --no-fail-fast -- --nocapture --test-threads 1',shell=True,cwd=R+'/harness-cosign',env=e,capture_output=True,text=True)
    parts=re.findall(r'(\S+): seed.*?comparisons (\d+), refused by both \d+, mismatches (\d+)',r.stdout,re.S|re.M)
    tests=re.findall(r'^test (\S+) \.\.\. FAILED|FAILED',r.stdout,re.M)
    print(f"{j} {name} | places {hits} | blood {re.findall(r'passed=.*?failed=[0-9]+',t)} | "+', '.join(f'{p} {m}/{c}' for p,c,m in parts if m!='0')+f' | parts seen {len(parts)}, tests failed {len(re.findall(chr(94)+chr(32)*4+r"\w+$",r.stdout[r.stdout.find(chr(10)+chr(102)+"ailures:"):],re.M))}',flush=True)
