"""Exercise the original Rust and Blood check_ids on the same complete slices."""
import sys
from pathlib import Path
import hashlib, os, shutil, subprocess, tempfile

here=Path(__file__).resolve().parent
root=here.parents[2]
rust=Path(os.environ.get("VULTI_RUST") or sys.exit("Set VULTI_RUST to a clone of github.com/vultisig/vulti that holds 3f6bfc16"))
rev='3f6bfc16e1a3f8523e2858d2e237a0acfd4f8ab8'
raw=subprocess.check_output(['git','-C',rust,'show',rev+':crates/vulti-core/src/group.rs'])
if hashlib.sha256(raw).hexdigest()!='860f1be9d22074127746ba1fd09029c445f1ff02b3196ab51232ab60e5139a4b':
    raise ValueError('group.rs changed')
src=raw.decode()
start=src.index('pub(crate) fn check_ids(')
fn=src[start:src.index('\n}',start)+2]
with tempfile.TemporaryDirectory() as tmp:
    work=Path(tmp)
    (work/'compare.rs').write_text('''
use std::io::{self,Write};
type DeviceId = u8;
enum Error { BadDeviceId }
type Result<T> = std::result::Result<T, Error>;
''' + fn + '''
fn main() {
    let mut out = Vec::new();
    for a in 0..=255 {
        for b in 0..=255 {
            out.push(check_ids(&[a,b]).is_ok() as u8);
        }
    }
    let mut ids=Vec::new();
    for n in 0..=255 {
        out.push(check_ids(&ids).is_ok() as u8);
        for b in 0..=255 {
            ids.push(b);
            out.push(check_ids(&ids).is_ok() as u8);
            ids.pop();
        }
        if n<255 { ids.push((n+1) as u8); }
    }
    io::stdout().write_all(&out).unwrap();
}
''')
    rustc=shutil.which('rustc') or Path(os.environ.get('CARGO_HOME',Path.home()/'.cargo'))/'bin/rustc'
    subprocess.run([rustc,'-O','compare.rs'],cwd=work,check=True)
    verdicts=subprocess.check_output([work/'compare'])
    if len(verdicts)!=131328: raise ValueError('Rust verdict count')
    print(rev,'Rust outcomes',len(verdicts),'accepted',sum(verdicts),'sha256',hashlib.sha256(verdicts).hexdigest())
    shutil.copytree(root/'blood/shares',work/'shares')
    package=work/'shares'
    (package/'workspace.blood').write_text('Workspace { members: ["."] }\n')
    data=''.join(f'\\x{x:02x}' for x in verdicts)
    (package/'threshold_tests.blood').write_text('''namespace shares
fn outcome(ids: [u8]) -> u8 {
    try { check_ids(ids)?; 1 } catch { Error.BadDeviceId => 0, _ => 2 }
}
test "pinned original ID verdicts" {
    let want: [u8] = b"''' + data + '''"
    let i: u64 = 0
    for a in 0..256u64 {
        for b in 0..256u64 {
            let pair: [u8; 2] = [a.to_u8(), b.to_u8()]
            assert outcome(pair) == want[i]
            i = i + 1
        }
    }
    let ids: [u8; 256] = [0; 256]
    for n in 0..256u64 {
        assert outcome(ids[0..n]) == want[i]
        i = i + 1
        for b in 0..256u64 {
            ids[n] = b.to_u8()
            assert outcome(ids[0..n+1]) == want[i]
            i = i + 1
        }
        if n < 255 { ids[n] = (n+1).to_u8() }
    }
    assert i == want.len()
}
''')
    subprocess.run(['blood','--version'],check=True)
    p=subprocess.run(['blood','test','-k','pinned original ID verdicts','--release','--engine','native'],
                     env=dict(os.environ,BLOOD_NO_VERDICT_CACHE='1'),cwd=package,text=True,stdout=subprocess.PIPE,stderr=subprocess.STDOUT)
    print(p.stdout[:1200].rstrip())
    p.check_returncode()
    if 'executed=1 passed=1 failed=0' not in p.stdout: raise ValueError('test skipped')
