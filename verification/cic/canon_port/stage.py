"""Stage complete ML-KEM canon and the corresponding portable Rust lane."""
from pathlib import Path
import sys,subprocess
root,out=map(Path,sys.argv[1:])
here=Path(__file__).resolve().parent
subprocess.run([sys.executable,'-B',here.parent/'kem_port/stage.py',root,out],check=True)
dst=out/'apps/vproof'
src=(dst/'body.blood').read_text()
rust,=[line for line in src.splitlines() if 'let rust: i16 =' in line]
copies=set()
for prefix in ['vault/mlkem_', 'vault3/mlkem_', 'sync/v_mlkem_', 'pairing/mlkem_', 'seal3/mlkem_', 'mlkem/']:
    field=(root/'blood'/(prefix+'field.blood')).read_text()
    start=field.index('@inline(always)\n@overflow(wrap)\nfn canon(')
    copies.add(field[start:field.index('\n}',start)+2])
canon,=copies
widen,expr=canon.splitlines()[3:5]
expr=expr.strip()
(dst/'body.blood').write_text(f'''namespace vproof
const Q: i32 = 3329
{canon}
@overflow(wrap)
fn rust_lane(a: i16) -> i16 {{
{rust}
    rust
}}
@overflow(wrap)
fn compare(a: i16) -> (u64,u64) {{
{widen}
{rust}
    ({expr},rust.to_u64())
}}
''')
(dst/'specs/kem_spec.blood').write_text('''namespace vproof
priv fn domain(a: i16) -> bool {
    a >= 0 - 3328 && a <= 3328 && (a >= 0 || a < 0)
}
priv fn representative(a: i16, ret: u64) -> bool {
    ret < 3329
}
priv fn lane(a: i16, ret: i16) -> bool {
    (a >= 0 && ret == a) || (a < 0 && ret == a + 3329)
}
priv fn agrees(a: i16, ret: (u64,u64)) -> bool { ret.0 == ret.1 }
@derive(Copy)
@verify.Contract(target: canon, pre: domain, post: representative, total: true)
priv struct Canon {}
@derive(Copy)
@verify.Contract(target: rust_lane, pre: domain, post: lane, total: true)
priv struct Lane {}
@derive(Copy)
@verify.Contract(target: compare, pre: domain, post: agrees, total: true)
priv struct Compare {}
''')
for f in (dst/'proofs').glob('*.proof'): f.unlink()
(dst/'proofs/canon.proof').write_text((here/'canon.proof').read_text())
