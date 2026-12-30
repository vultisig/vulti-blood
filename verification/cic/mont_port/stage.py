"""Expose the reduction multiplier as a second, proof-only return value."""
import sys, subprocess, tarfile, tomllib, os
from pathlib import Path
from hashlib import sha256

root,out=map(Path,sys.argv[1:3])
here=Path(__file__).resolve().parent
subprocess.run([sys.executable,'-B',here.parent/'signed/stage.py',root,out],check=True)
dst=out/'apps/vproof'
sys.path.insert(0,str(here.parents[1]/'reference'))
import mldsa
rust=mldsa.load(root)
crate='libcrux-ml-dsa-0.0.12'
cargo=Path(os.environ.get('CARGO_HOME',Path.home()/'.cargo'))
dep,=[p for p in tomllib.loads((root/'harness-mldsa/Cargo.lock').read_text())['package'] if p['name']=='libcrux-ml-dsa']
archive=next(p for p in (cargo/'registry/cache').glob('*/'+crate+'.crate') if sha256(p.read_bytes()).hexdigest()==dep['checksum'])
with tarfile.open(archive) as f:
    traits=f.extractfile(crate+'/src/simd/traits.rs').read().decode()
if 'const INVERSE_OF_MODULUS_MOD_MONTGOMERY_R: u64 = 58_728_449;' not in traits:
    raise ValueError('inverse changed')
for line in ['const MONTGOMERY_SHIFT: u8 = 32;', 'let res = value & ((1 << n) - 1);',
             'let t = get_n_least_significant_bits(MONTGOMERY_SHIFT, value as u64)\n        * INVERSE_OF_MODULUS_MOD_MONTGOMERY_R;',
             'let k = get_n_least_significant_bits(MONTGOMERY_SHIFT, t) as i32;',
             'let k_times_modulus = (k as i64) * (FIELD_MODULUS as i64);',
             'let c = (k_times_modulus >> MONTGOMERY_SHIFT) as i32;',
             'let value_high = (value >> MONTGOMERY_SHIFT) as i32;',
             'let res = value_high - c;']:
    if rust.count(line)!=1: raise ValueError(line)
copies=set()
for prefix in ['mldsa/', 'vault/mldsa_', 'vault3/mldsa_', 'sync/v_mldsa_', 'pairing/pqid_mldsa_', 'pqid/mldsa_']:
    text=(root/'blood'/(prefix+'field.blood')).read_text()
    start=text.index('@inline(always)\n@overflow(wrap)\nfn mont_reduce(')
    inverse,=[line for line in text.splitlines() if line.startswith('const QINV: ')]
    copies.add((inverse,text[start:text.index('\n}',start)+2]))
(inverse,port),=copies
if inverse!='const QINV: i32 = 58728449': raise ValueError(inverse)
body=(dst/'body.blood').read_text().split('@inline(always)')[0]+inverse+'\n'
head,ret,end=port.rsplit('\n',2)
body+=head.replace('-> i32 {','-> (i64,i64) {')+'\n    ('+ret.strip()+'.to_i64(), t.to_i64())\n}\n'
body+='''
@overflow(wrap)
fn rust_reduce(value: i64) -> (i64,i64) {
    let t = (value & 4294967295i64) * 58728449i64
    let k = (t & 4294967295i64).to_i32()
    let k_times_modulus = k.to_i64() * 8380417i64
    let c = (k_times_modulus >> 32).to_i32()
    let value_high = (value >> 32).to_i32()
    let res = value_high - c
    (res.to_i64(),k.to_i64())
}
@overflow(wrap)
fn compare(a: i64) -> (i64,i64) {
    let b = mont_reduce(a)
    let r = rust_reduce(a)
    (b.0,r.0)
}
'''
(dst/'body.blood').write_text(body)
(dst/'specs/signed_spec.blood').write_text('''namespace vproof
priv fn domain(a: i64) -> bool { a + 17996808470921216 > 0 && a < 17996808470921216 }
priv fn reduction(a: i64, ret: (i64,i64)) -> bool {
    ret.0 + 8380417 > 0 && ret.0 < 8380417 &&
    ret.1 + 2147483648 >= 0 && ret.1 <= 2147483647 &&
    a == ret.0 * 4294967296 + ret.1 * 8380417
}
priv fn equal(a: i64, ret: (i64,i64)) -> bool { ret.0 == ret.1 }
@derive(Copy)
@verify.Contract(target: mont_reduce, pre: domain, post: reduction, total: true)
priv struct Mont {}
@derive(Copy)
@verify.Contract(target: rust_reduce, pre: domain, post: reduction, total: true)
priv struct Ref {}
@derive(Copy)
@verify.Contract(target: compare, pre: domain, post: equal, total: true)
priv struct Compare {}
''')
(dst/'proofs').mkdir(exist_ok=True)
(dst/'proofs/mont.proof').write_text((here/'mont.proof').read_text())
