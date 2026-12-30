"""Check both ports and stage nonnegative arithmetic, biasing signed low limbs."""
from pathlib import Path
from hashlib import sha256
import shutil, sys

root, out = map(Path, sys.argv[1:])
here = Path(__file__).resolve().parent
sys.dont_write_bytecode = True
sys.path.insert(0, str(here.parents[1]/'reference'))
import mldsa
mldsa.load(root)
pins = {
    'power2round':'c7e3ecbb88cda1fbbb392a72b3c6c7229193d1bfa2e27fefea3ad5a53d6cbacb',
    'decompose':'3fd9af0c2fa12734c7b6d8ed1e7ee83e398d8a9b8e4faba0b606096756685679',
}
for prefix in ['mldsa/', 'vault/mldsa_', 'vault3/mldsa_', 'sync/v_mldsa_', 'pairing/pqid_mldsa_', 'pqid/mldsa_']:
    text = (root/'blood'/(prefix+'field.blood')).read_text()
    params = (root/'blood'/(prefix+'params.blood')).read_text()
    for line in ['GAMMA2_DIV: u64 = 32','Q: i32 = 8380417','GAMMA2: i32 = (Q - 1) / GAMMA2_DIV.to_i32()']:
        if 'pub const '+line+'\n' not in params: raise ValueError(prefix+line)
    for name, digest in pins.items():
        start = text.index('fn '+name+'(')
        s = text[start:text.index('\n}',start)+2]
        if sha256(s.encode()).hexdigest()!=digest: raise ValueError(prefix+name)
dst=out/'apps/vproof'
(dst/'specs').mkdir(parents=True,exist_ok=True)
shutil.copyfile(here.parent/'time/package.blood',dst/'package.blood')
if (here/'rounding.proof').exists():
    (dst/'proofs').mkdir(exist_ok=True)
    shutil.copyfile(here/'rounding.proof',dst/'proofs/rounding.proof')
body=['namespace vproof']
contracts=['namespace vproof']
def check(name, impl, post, args='a: u64', pre='a < 8380417'):
    body.append(f'fn {name}({args}) -> u64 {{\n    {impl}\n}}')
    contracts.append(f'''priv fn pre_{name}({args}) -> bool {{ {pre} }}
priv fn post_{name}({args}, ret: u64) -> bool {{ {post} }}
@derive(Copy)
@verify.Contract(target: {name}, pre: pre_{name}, post: post_{name}, total: true)
priv struct {name.title().replace('_','')}Spec {{}}
''')

check('power_high','(a + 4096 - 1) / 8192','ret <= 1023 && ret == (a + 4095) / 8192')
check('power_low','let high = power_high(a)\n    a + 4096 - high * 8192',
      'ret >= 1 && ret <= 8192 && ret == (a + 4095) % 8192 + 1')
check('rounded','let t = (a + 127) / 128\n    (t * 1025 + 2097152) / 4194304',
      'ret <= 16 && ret == (a + 261887) / 523776')
check('mask','a & 15','ret == a % 16',pre='a <= 16')
check('high','let t = rounded(a)\n    if t == 16 { 0 } else { t }',
      'ret < 16 && (if a > 8118528 { ret == 0 } else { ret == (a + 261887) / 523776 })')
check('low','''let h = high(a)
    let shifted = a + 261888 - 523776 * h
    if shifted > 4190208 + 261888 { shifted - 8380417 } else { shifted }''',
      '''ret <= 523776 && (if a > 8118528 { ret + 8118529 == a } else { ret == (a + 261887) % 523776 + 1 })''')
(dst/'body.blood').write_text('\n'.join(body)+'\n')
(dst/'specs/rounding_spec.blood').write_text('\n'.join(contracts)+'\n')
