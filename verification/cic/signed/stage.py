"""Copy the production signed functions and parameters without arithmetic rewrites."""
from pathlib import Path
import shutil, sys, tempfile, subprocess
root, out = map(Path, sys.argv[1:])
here = Path(__file__).resolve().parent
# Reuse the six-copy source and upstream crate checks without importing any model.
with tempfile.TemporaryDirectory() as tmp:
    subprocess.run([sys.executable, '-B', here.parent/'rounding/stage.py', root, tmp], check=True)
dst = out/'apps/vproof'
(dst/'specs').mkdir(parents=True,exist_ok=True)
shutil.copyfile(here.parent/'time/package.blood',dst/'package.blood')
shutil.copyfile(here/'signed_spec.blood', dst/'specs/signed_spec.blood')
src = root/'blood/mldsa'
text = (src/'field.blood').read_text()
body = ['namespace vproof']
for name in ['GAMMA2_DIV','Q','GAMMA2']:
    line, = (line for line in (src/'params.blood').read_text().splitlines() if line.startswith('pub const '+name+':'))
    body.append(line)
for name in ['power2round','decompose']:
    start = text.index('@inline(always)\n@overflow(wrap)\nfn '+name+'(')
    body.append(text[start:text.index('\n}',start)+2])
(dst/'body.blood').write_text('\n'.join(body)+'\n')

# Keep the reference normalization, evaluation order and returned low/high order.
# The Rust excerpts are pinned by the prior crate check.
sys.dont_write_bytecode = True
sys.path.insert(0, str(here.parents[1]/'reference'))
import mldsa
expr = mldsa.expressions(root)
reference = f'''
@overflow(wrap)
fn rust_power(input: i32) -> (i32, i32) {{
    let t = {expr['power_norm']}
    let t1 = {expr['power_hi']}
    let t0 = {expr['power_lo']}
    (t0, t1)
}}
@overflow(wrap)
fn delta(a: i32) -> (i32, i32) {{
    let blood = power2round(a)
    let rust = rust_power(a)
    (blood.0 - rust.1, blood.1 - rust.0)
}}
'''
with (dst/'body.blood').open('a') as stream:
    stream.write(reference)
