"""Check both ports and stage nonnegative arithmetic, biasing signed low limbs."""
from pathlib import Path
from hashlib import sha256
import os, re, shutil, sys, tarfile, tomllib

root, out = map(Path, sys.argv[1:])
here = Path(__file__).resolve().parent
cargo = Path(os.environ.get('CARGO_HOME', Path.home()/'.cargo'))
harness = root/'harness-mldsa'
lib = 'libcrux-ml-dsa'
dep, = [p for p in tomllib.loads((harness/'Cargo.lock').read_text())['package'] if p['name']==lib]
if dep['version']!='0.0.12' or tomllib.loads((harness/'Cargo.toml').read_text())['dependencies'][lib]['version']!='=0.0.12':
    raise ValueError('ML-DSA reference changed')
crate = 'libcrux-ml-dsa-0.0.12'
archive = next(p for p in (cargo/'registry/cache').glob('*/'+crate+'.crate') if sha256(p.read_bytes()).hexdigest()==dep['checksum'])
with tarfile.open(archive) as tar:
    rust = tar.extractfile(crate+'/src/simd/portable/arithmetic.rs').read()
    constants = tar.extractfile(crate+'/src/constants.rs').read().decode()
if sha256(rust).hexdigest()!='b9b7bcb9c64d1c5b03e4f49955ade1580d0b79da8cedab458a0321a0e145fa65':
    raise ValueError('Review the Rust arithmetic')
rust = rust.decode()
for line in ['BITS_IN_LOWER_PART_OF_T: usize = 13;', 'FIELD_MODULUS: i32 = 8_380_417;', 'GAMMA2_V261_888: Gamma2 = 261_888;']:
    if line not in constants: raise ValueError(line)
for line in ['let t1 = (t - 1 + (1 << (BITS_IN_LOWER_PART_OF_T - 1))) >> BITS_IN_LOWER_PART_OF_T;',
             'let t0 = t - (t1 << BITS_IN_LOWER_PART_OF_T);',
             'let ceil_of_r_by_128 = (r + 127) >> 7;',
             'let result = (ceil_of_r_by_128 * 1025 + (1 << 21)) >> 22;',
             'let result_0 = result & 15;',
             'let mut r0 = r - (r1 * alpha);',
             'r0 -= (((FIELD_MODULUS - 1) / 2 - r0) >> 31) & FIELD_MODULUS;']:
    if rust.count(line)!=1: raise ValueError(line)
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
