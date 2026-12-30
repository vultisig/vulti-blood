"""Read the checksum-pinned portable Rust source and translate selected expressions."""
from hashlib import sha256
import os
from pathlib import Path
import re
import tarfile
import tomllib


def load(root):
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
    return rust


def expressions(root):
    rust = load(root)
    def function(signature, last):
        start = rust.index(signature)
        block = rust[start:rust.index('\n}', start)]
        if not block.endswith(last):
            raise ValueError('Reference output order changed')
        return block

    def rhs(source, lhs):
        result, = re.findall(r'^ +'+re.escape(lhs)+r' = ([^;\n]+);$',source,re.M)
        return result.replace('FIELD_MODULUS','Q').replace('gamma2','GAMMA2')

    power = function('fn power2round_element(t: i32)', '(t0, t1)')
    split = function('fn decompose_element(gamma2: Gamma2, r: i32)', '(r0, r1)')
    branch = split.split('GAMMA2_V261_888 => {',1)[1]
    if 'let r1 = {' not in split or '\n                result_0\n' not in branch:
        raise ValueError('Unexpected gamma2 branch')
    # Names and widths are checked against the locked crate above.
    def bits(expr):
        return expr.replace('(BITS_IN_LOWER_PART_OF_T - 1)','12').replace('BITS_IN_LOWER_PART_OF_T','13')

    correction, = re.findall(r'^    r0 -= ([^;\n]+);$', split, re.M)
    return {
        'power_norm': re.sub(r'\bt\b','input',rhs(power,'let t')),
        'power_hi': bits(rhs(power,'let t1')),
        'power_lo': bits(rhs(power,'let t0')),
        'split_norm': re.sub(r'\br\b','a',rhs(split,'let r')),
        'ceil': rhs(split,'let ceil_of_r_by_128'),
        'result': rhs(branch,'let result'),
        'masked': rhs(branch,'let result_0'),
        'alpha': rhs(split,'let alpha'),
        'raw': rhs(split,'let mut r0'),
        'correction': correction.replace('FIELD_MODULUS','Q'),
    }
