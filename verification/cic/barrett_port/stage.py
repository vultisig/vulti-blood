"""Stage the six identical signed reductions and the pinned libcrux body."""
from pathlib import Path
import re,sys,subprocess
root,out=map(Path,sys.argv[1:3])
here=Path(__file__).resolve().parent
subprocess.run([sys.executable,'-B',here.parent/'signed/stage.py',root,out],check=True)
dst=out/'apps/vproof'
sys.path.insert(0,str(here.parents[1]/'reference'))
import mldsa
rust=mldsa.load(root).split('fn barrett_reduce_element(fe: FieldElement) -> FieldElement {',1)[1].split('\n}',1)[0]
if not rust.endswith('\n    result'): raise ValueError('unexpected return')
quotient,result=re.findall(r'^    let (?:quotient|result) = (.*);$',rust,re.M)
reference=f'''    let quotient = {quotient}
    let result = {result.replace('FIELD_MODULUS','Q')}
    result'''
copies=set()
for prefix in ['mldsa/', 'vault/mldsa_', 'vault3/mldsa_', 'sync/v_mldsa_', 'pairing/pqid_mldsa_', 'pqid/mldsa_']:
    text=(root/'blood'/(prefix+'field.blood')).read_text()
    functions=[]
    for name in ['reduce32','caddq','freeze']:
        head='@inline(always)\n@overflow(wrap)\nfn '+name+'('
        start=text.index(head)
        functions.append(text[start:text.index('}',start)+1])
    copies.add(tuple(functions))
(port,add,freeze),=copies
inner=port.split('{\n')[1].split('\n}')[0]
impl,expr=inner.rsplit('\n',1)
body=(dst/'body.blood').read_text().split('@inline(always)')[0]
body+='\n'.join([port,add,freeze])
body+=f'''
@overflow(wrap)
fn rust_reduce(fe: i32) -> i32 {{
{reference}
}}
@overflow(wrap)
fn compare_barrett(a: i32) -> (i32,i32) {{
{impl}
    let blood = {expr.strip()}
    let fe = a
{reference.rsplit(chr(10),1)[0]}
    (blood,result)
}}
'''
(dst/'body.blood').write_text(body)
(dst/'specs/signed_spec.blood').write_text('''namespace vproof
priv fn domain(a: i32) -> bool {
    a <= 2143289343 && (a + 2143289344 < 0 || a + 2143289344 >= 0)
}
priv fn reduced(a: i32, ret: i32) -> bool {
    ret + 6283009 >= 0 && ret <= 6283008
}
priv fn input(a: i32) -> bool { a + 8380417 > 0 && a < 8380417 }
priv fn canonical(a: i32, ret: i32) -> bool { ret >= 0 && ret < 8380417 }
priv fn equal(a: i32, ret: (i32,i32)) -> bool { ret.0 == ret.1 }
@derive(Copy)
@verify.Contract(target: reduce32, pre: domain, post: reduced, total: true)
priv struct Reduce {}
@derive(Copy)
@verify.Contract(target: rust_reduce, pre: domain, post: reduced, total: true)
priv struct Reference {}
@derive(Copy)
@verify.Contract(target: caddq, pre: input, post: canonical, total: true)
priv struct Add {}
@derive(Copy)
@verify.Contract(target: freeze, pre: domain, post: canonical, total: true)
priv struct Canonical {}
@derive(Copy)
@verify.Contract(target: compare_barrett, pre: domain, post: equal, total: true)
priv struct Equality {}
''')
(dst/'proofs').mkdir(exist_ok=True)
(dst/'proofs/barrett.proof').write_text((here/'barrett.proof').read_text())
