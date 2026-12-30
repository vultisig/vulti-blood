"""Stage production Decompose and portable libcrux on exhaustive disjoint intervals."""
from pathlib import Path
import sys, subprocess
root, out = map(Path,sys.argv[1:3])
part = sys.argv[3]
here=Path(__file__).resolve().parent
subprocess.run([sys.executable,'-B',here.parent/'signed/stage.py',root,out],check=True)
dst = out/'apps/vproof'
body = (dst/'body.blood').read_text().split('@overflow(wrap)\nfn rust_power')[0]
# Rust normalizes r before the fixed parameter branch. Keep this as a separately
# checked operation and swap its final tuple into the port's high-first order.
sys.dont_write_bytecode = True
sys.path.insert(0, str(here.parents[1]/'reference'))
import mldsa
expr = mldsa.expressions(root)
body += f'''
@overflow(wrap)
fn normalize(a: i32) -> i32 {{ {expr['split_norm']} }}
@overflow(wrap)
fn rust_split(r: i32) -> (i32,i32) {{
    let ceil_of_r_by_128 = {expr['ceil']}
    let result = {expr['result']}
    let r1 = {expr['masked']}
    let alpha = {expr['alpha']}
    let r0 = {expr['raw']}
    r0 = r0 - ({expr['correction']})
    (r1,r0)
}}
@overflow(wrap)
fn agreement(a: i32) -> (i32,i32) {{
    let blood = decompose(a)
    let r = normalize(a)
    let rust = rust_split(r)
    (blood.0 - rust.0, blood.1 - rust.1)
}}
'''
(dst/'body.blood').write_text(body)
pre = {'zero':'a >= 0 && a <= 0', 'middle':'a > 0 && a <= 8118528', 'wrap':'a > 8118528 && a < 8380417'}[part]
post = ('ret.0 == 0 && ret.1 + 8380417 == a' if part=='wrap' else
        'ret.0 >= 0 && ret.0 < 16 && ret.1 + 261888 > 0 && ret.1 <= 261888 && a == ret.0 * 523776 + ret.1')
(dst/'specs/signed_spec.blood').write_text(f'''namespace vproof
priv fn domain(a: i32) -> bool {{ {pre} }}
priv fn split_residue(a: i32, ret: (i32,i32)) -> bool {{ {post} }}
priv fn unchanged(a: i32, ret: i32) -> bool {{ ret == a }}
priv fn same(a: i32, ret: (i32,i32)) -> bool {{ ret.0 == 0 && ret.1 == 0 }}
@derive(Copy)
@verify.Contract(target: decompose, pre: domain, post: split_residue, total: true)
priv struct SplitSpec {{}}
@derive(Copy)
@verify.Contract(target: rust_split, pre: domain, post: split_residue, total: true)
priv struct RefSpec {{}}
@derive(Copy)
@verify.Contract(target: normalize, pre: domain, post: unchanged, total: true)
priv struct NormSpec {{}}
@derive(Copy)
@verify.Contract(target: agreement, pre: domain, post: same, total: true)
priv struct MatchSpec {{}}
''')
proof = []
for name in ('decompose','rust_split'):
    # The alpha multiplication is ordered differently. Only the port has
    # a compile-time parameter branch, shifting later obligation indices.
    names=['signed_'+side+'_'+str(i) for i in (0,2,4,5,6,8,10,11,12,13,14,16,17,19,21,22) for side in ('low','high')]
    names+=['div_lhs_15','div_rhs_15','mask_low_20','mask_high_20']
    final=(here/(part+'.proof')).read_text()
    if name=='rust_split':
        def reference_index(label):
            base, number = label.rsplit('_',1)
            index = int(number)
            return f'{base}_{index - 1}' if index > 2 else label
        names = [reference_index(label) for label in names]
        final=final.replace('quot_18','quot_17').replace('div_15','div_14').replace('quot_9','quot_8').replace('quot_7','quot_6')
    for n in names:
        proof.append('goal vproof.'+name+'.'+n+' { intros; cases pre { intro lower upper => omega } }')
    proof.append(final.replace('vproof.decompose','vproof.'+name))
(dst/'proofs').mkdir(exist_ok=True)
(dst/'proofs/decompose.proof').write_text('\n'.join(proof))
