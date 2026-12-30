"""Check the branchless signed ML-DSA hint bit against portable libcrux."""
from pathlib import Path
import sys, subprocess
root, out = map(Path,sys.argv[1:3])
part = sys.argv[3]
here = Path(__file__).resolve().parent
subprocess.run([sys.executable,'-B',here.parent/'signed/stage.py',root,out],check=True)
dst = out/'apps/vproof'
sys.path.insert(0, str(here.parents[1]/'reference'))
import mldsa
rust=mldsa.load(root).split('fn compute_one_hint(low: i32, high: i32, gamma2: i32) -> i32 {',1)[1].split('\n}',1)[0]
if rust.strip() != '''if (low > gamma2) || (low < -gamma2) || (low == -gamma2 && high != 0) {
        1
    } else {
        0
    }''': raise ValueError('Unexpected compute_one_hint')
body=(dst/'body.blood').read_text().split('@inline(always)')[0]
copies=set()
for prefix in ['mldsa/', 'vault/mldsa_', 'vault3/mldsa_', 'sync/v_mldsa_', 'pairing/pqid_mldsa_', 'pqid/mldsa_']:
    text=(root/'blood'/(prefix+'field.blood')).read_text()
    start=text.index('@inline(always)\n@overflow(wrap)\nfn make_hint(')
    copies.add(text[start:text.index('\n}',start)+2])
impl,=copies
body += impl+'''
@overflow(wrap)
fn compute_one_hint(low: i32, high: i32) -> i32 {
    if low > GAMMA2 { return 1 }
    if low < 0 - GAMMA2 { return 1 }
    if low == 0 - GAMMA2 {
        if high == 0 { return 0 }
        return 1
    }
    0
}
@overflow(wrap)
fn same_hint(a0: i32, a1: i32) -> i32 {
    make_hint(a0,a1) - compute_one_hint(a0,a1)
}
'''
(dst/'body.blood').write_text(body)
condition, bit={
    'over': ('a0 > 261888 && a0 <= 2147221759',1),
    'under': ('a0 + 2147221759 >= 0 && a0 + 261888 < 0',1),
    'inside': ('a0 + 261888 > 0 && a0 <= 261888',0),
    'edge_zero': ('a0 + 261888 == 0 && a1 == 0',0),
    'edge_set': ('a0 + 261888 == 0 && a1 > 0',1),
}[part]
spec=f'''namespace vproof
priv fn domain(a0: i32, a1: i32) -> bool {{ {condition} && a1 >= 0 && a1 < 16 }}
priv fn result(a0: i32, a1: i32, ret: i32) -> bool {{ ret == {bit} }}
priv fn equal(a0: i32, a1: i32, ret: i32) -> bool {{ ret == 0 }}
@derive(Copy)
@verify.Contract(target: make_hint, pre: domain, post: result, total: true)
priv struct MakeSpec {{}}
@derive(Copy)
@verify.Contract(target: compute_one_hint, pre: domain, post: result, total: true)
priv struct RustSpec {{}}
@derive(Copy)
@verify.Contract(target: same_hint, pre: domain, post: equal, total: true)
priv struct MatchSpec {{}}
'''
(dst/'specs/signed_spec.blood').write_text(spec)
proofdir = dst/'proofs'
proofdir.mkdir(exist_ok=True)
facts = []
def known(label,negative):
    rhs='(Int.negSucc 0)' if negative else '(Int.ofNat 0)'
    facts.append(f'have got_{label} : ({label} = {rhs}) := {{ omega }}')
def signs(index,left,right):
    for name, value in [('a',left),('b',right),('r',left or right)]:
        known('sign_'+name+'_'+str(index),value)
over,under=part=='over',part=='under'
edge=part.startswith('edge')
known('quot_1',over)
known('quot_4',under)
signs(8,under,not under and not edge)
known('quot_9',not edge)
if edge:
    signs(13,False,bit)
    known('quot_14',bit)
signs(16,over,under)
known('or_16',over or under)
known('and_17',edge and bit)
signs(19,over or under,edge and bit)
known('or_19',bit)
known('quot_20',bit)
(proofdir/'mask.proof').write_text('''goal vproof.make_hint.returns {
    intros; cases pre { intro args hi => cases args { intro region lo => cases region { intro l r => {
        '''+';\n        '.join(facts)+''';
        unfold [Specs.vproof.make_hint.post]; omega
    } } } }
}
''')
