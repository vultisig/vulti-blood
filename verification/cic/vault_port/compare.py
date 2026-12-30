"""Native comparison of the exact passphrase methods at the length threshold."""
from pathlib import Path
import hashlib,os,shutil,subprocess,sys,tempfile
sys.dont_write_bytecode=True
from oracle import check
here=Path(__file__).resolve().parent
root=Path(sys.argv[1]).resolve() if len(sys.argv)>1 else here.parents[2]
repo=Path(os.environ.get("VULTI_RUST") or sys.exit("Set VULTI_RUST to a clone of github.com/vultisig/vulti that holds 3f6bfc16"))
rev='3f6bfc16e1a3f8523e2858d2e237a0acfd4f8ab8'
if rev not in (root/'harness-emergency/Cargo.toml').read_text(): raise ValueError('wrong revision')
pins={p:h for h,p in (row.split() for row in (here/'sources.sha256').read_text().splitlines())}
rust='crates/vulti-core/src/emergency.rs'
blood='blood/emergency/emergency.blood'
raw=subprocess.check_output(['git','-C',str(repo),'show',rev+':'+rust])
if hashlib.sha256(raw).hexdigest()!=pins[rust] or hashlib.sha256((root/blood).read_bytes()).hexdigest()!=pins[blood]:
    raise ValueError('source changed')
with tempfile.TemporaryDirectory() as tmp:
    w=Path(tmp)
    check(raw.decode(),w,True)
    oracle=w/'threshold.bin'
    print('Threshold data SHA-256',hashlib.sha256(oracle.read_bytes()).hexdigest())
    package=w/'emergency'
    shutil.copytree(root/'blood/emergency',package)
    (package/'workspace.blood').write_text('Workspace { members: ["."] }\n')
    test='''namespace emergency
test "native scalar admission" {
    provide { std.sys.Host } {
        let raw = std.sys.Fs.read("ORACLE")?
        assert raw.len() == 1112064 * 8
        let bad: u64 = 0
        for i in 0..1112064u64 {
            let at = 8 * i
            let c = std.text.from_utf8_slice(raw[at + 1..at + 1 + raw[at].to_u64()]) ?? ""
            if c.is_empty() { bad += 1; continue }
            let left = "${c}1234567"
            let right = "1234567${c}"
            let inner = "1234${c}567"
            if long_enough(trim(left)) != (raw[at + 5] == 1) { bad += 1 }
            if long_enough(trim(right)) != (raw[at + 6] == 1) { bad += 1 }
            if long_enough(trim(inner)) != (raw[at + 7] == 1) { bad += 1 }
        }
        assert bad == 0
    }
}
'''
    (package/'oracle_tests.blood').write_text(test.replace('ORACLE',str(oracle)))
    p=subprocess.run(['blood','test','-k','native scalar admission','--release','--engine','native'],
        env=dict(os.environ,BLOOD_NO_VERDICT_CACHE='1'),cwd=package,text=True,stdout=subprocess.PIPE,stderr=subprocess.STDOUT)
    print(p.stdout[:1600])
    p.check_returncode()
    if 'executed=1 passed=1 failed=0' not in p.stdout: raise ValueError('test not run')
    print('Blood and Rust agree for all 3336192 inputs')
