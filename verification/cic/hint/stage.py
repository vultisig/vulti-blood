"""Compare the continuations after the separately verified Decompose call."""
from pathlib import Path
import sys, subprocess
root, out = map(Path,sys.argv[1:3])
here=Path(__file__).resolve().parent
subprocess.run([sys.executable,'-B',here.parent/'signed/stage.py',root,out],check=True)
dst = out/'apps/vproof'
sys.path.insert(0, str(here.parents[1]/'reference'))
import mldsa
rust=mldsa.load(root).split('fn use_one_hint(',1)[1].split('\n}',1)[0]
start, branches = rust.split('let (r0, r1) = decompose_element(gamma2, r);')
guard = branches.split('match gamma2')[0].replace(';','')
active = branches.split('GAMMA2_V261_888 => {')[1].split(');',1)[1].split('\n        }')[0]
body=['namespace vproof','pub const GAMMA2_DIV: u64 = 32']
tails=set()
for prefix in ['mldsa/', 'vault/mldsa_', 'vault3/mldsa_', 'sync/v_mldsa_', 'pairing/pqid_mldsa_', 'pqid/mldsa_']:
    text=(root/'blood'/(prefix+'field.blood')).read_text()
    tail=text.split('@inline(always)\n@overflow(wrap)\nfn use_hint(a: i32, hint: i32) -> i32 {\n    let (a1, a0) = decompose(a)',1)[1]
    tails.add(tail.split('\n}',1)[0])
tail,=tails
spec=['namespace vproof']
def add(name,hi,lo,impl):
    args=f'{hi}: i32, {lo}: i32, hint: i32'
    body.append(f'@overflow(wrap)\nfn {name}({args}) -> i32 {{\n{impl}\n}}')
    pre=f'({hi} == 0 || {hi} == 15 || ({hi} > 0 && {hi} < 15)) && hint >= 0 && hint <= 1'
    post=f'''ret >= 0 && ret < 16 && (
        (hint == 0 && ret == {hi}) ||
        (hint == 1 && {lo} > 0 && (ret == {hi}+1 || ret+16 == {hi}+1)) ||
        (hint == 1 && {lo} <= 0 && (ret+1 == {hi} || ret+1 == {hi}+16)))'''
    if name=='compare_hint': post='ret == 0'
    spec.append(f'''priv fn pre_{name}({args}) -> bool {{ {pre} }}
priv fn post_{name}({args}, ret: i32) -> bool {{ {post} }}
@derive(Copy)
@verify.Contract(target: {name}, pre: pre_{name}, post: post_{name}, total: true)
priv struct {name.capitalize()}Spec {{}}''')
add('blood_hint','a1','a0',tail)
add('rust_hint','r1','r0',guard+active)
add('compare_hint','hi','lo','blood_hint(hi, lo, hint) - rust_hint(hi, lo, hint)')
(dst/'body.blood').write_text('\n'.join(body)+'\n')
(dst/'specs/signed_spec.blood').write_text('\n'.join(spec)+'\n')
