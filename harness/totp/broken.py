#!/usr/bin/env python3
"""Shows the harness can fail: builds copies of blood/totp with one
deliberate fault each, outside the repo, and runs the parity tests on them.

    python3 -I harness/totp/broken.py <scratch folder> <workspace> [name...]

<workspace>: where `cargo test -p vb-totp` works (the repo's root on the Mac
its Cargo.toml names)."""
import os
import re
import shutil
import subprocess
import sys

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
FAULTS = {
    'gf-polynomial': ('((a >> 7) & ONES) * 0x1b)', '((a >> 7) & ONES) * 0x1d)'),
    'gf-seven-bits': ('for bit in 0..8u64 {', 'for bit in 0..7u64 {'),
    'gf-tail-left': ('            for i in 0..n { b[at + i] = ((p >> (8 * i)) & 255).to_u8() }', '            for i in 1..n { b[at + i] = ((p >> (8 * i)) & 255).to_u8() }'),
    'piece-without-secret': ('piece[i] = piece[i] ^ secret[i]', 'piece[i] = piece[i] ^ 0'),
    'join-other-way': ('gf_mul_all(mut y1, x2)', 'gf_mul_all(mut y1, x1)'),
    'block-not-counted': ('std.bytes.store_u32_be_slice(mut n, 0, block)', 'std.bytes.store_u32_be_slice(mut n, 0, 0)'),
    'letter-off-by-one': ("l - '2' + 26", "l - '2' + 25"),
    'plain-takes-any-byte': ('        if value == 255 {\n            key.zeroize()\n            return .None\n        }\n', '        if value == 255 { continue }\n'),
}
scratch, workspace = os.path.abspath(sys.argv[1]), sys.argv[2]
assert not scratch.startswith(REPO + os.sep), 'a scratch folder outside the repo'
print('| Fault | Mismatches: stored vectors, random cases |\n|---|---|', flush=True)
for name in sys.argv[3:] or FAULTS:
    old, new = FAULTS[name]
    pkg = os.path.join(scratch, name)
    shutil.rmtree(pkg, ignore_errors=True)
    shutil.copytree(os.path.join(REPO, 'blood/totp'), pkg, ignore=shutil.ignore_patterns('.blood', '*_tests.blood'))
    path = os.path.join(pkg, 'totp.blood')
    text = open(path).read()
    assert text.count(old) == 1, f'{name}: {text.count(old)} places'
    open(path, 'w').write(text.replace(old, new))
    lib = os.path.join(scratch, name + '.so')
    env = dict(os.environ, PATH=os.environ['PATH']+':'+os.path.expanduser('~/.blood/bin'))
    subprocess.run(['blood', 'build', 'totp', '--release', '--emit', 'cdylib', '-o', lib], cwd=pkg, env=env, check=True, capture_output=True)
    run = subprocess.run(['cargo', 'test', '--offline', '--release', '-p', 'vb-totp', '--test', 'totp', '--no-fail-fast', '--', '--nocapture', '--test-threads', '1', 'blood_'],
                         cwd=workspace, env=dict(env, VB_BLOOD_LIB_TOTP=lib), capture_output=True, text=True)
    out = run.stdout + run.stderr
    count = lambda part: sum(int(n) for n in re.findall(r'cases, (\d+) mismatches', part))
    # Tests run in the order of their names: random cases, then the vectors.
    a, _, b = out.partition('Blood on vectors')
    n, m = count(b), count(a)
    print(f'| {name} | {n}, {m}{"" if n + m else " **NOT CAUGHT**"} |', flush=True)
