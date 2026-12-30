#!/usr/bin/env python3
"""Builds the tests once, then runs each in a process of its own, several at a
time. Fails if any test fails or none ran.

    python3 -I harness/sync/run-tests.py [name...]       (parts of test names; all)

VY_SEED and VY_PERCENT as in src/run.rs; VY_JOBS tests at once (4), each on
VY_THREADS threads (1). For a full run VY_JOBS=1 VY_THREADS=4 is quicker: one
test takes most of the time. The Blood library must be built (build-blood.sh)."""
import hashlib
import os
import re
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor, as_completed

HERE = os.path.dirname(os.path.abspath(__file__))
env = dict(os.environ)
env.setdefault('CARGO_TARGET_DIR', os.path.join(HERE, '../../target/m-sync'))
env.setdefault('VY_THREADS', '1')
built = subprocess.run(['cargo', 'test', '--offline', '--profile', 'diff', '--no-run', '--tests'],
                       cwd=HERE, env=env, capture_output=True, text=True)
if built.returncode:
    sys.exit(built.stderr)
lib = os.path.join(env.get('VY_BLOOD_LIB_DIR') or os.path.join(HERE, '../../target/m-sync/blood'), 'libvy_sync.a')
print(f"Blood: libvy_sync.a, staticlib, sha256 {hashlib.sha256(open(lib, 'rb').read()).hexdigest()}", flush=True)
exes = [os.path.join(HERE, m) for m in re.findall(r'Executable tests.*\((.*)\)', built.stderr)]
tests = [(x, m) for x in exes for m in re.findall(
    r'^(\S+): test$', subprocess.run([x, '--list'], capture_output=True, text=True, check=True).stdout, re.M)]
tests = [(x, t) for x, t in tests if not sys.argv[1:] or any(a in t for a in sys.argv[1:])]


def one(it):
    p = subprocess.run([it[0], '--exact', it[1], '--nocapture'], cwd=HERE, env=env, capture_output=True, text=True)
    lines = [l for l in p.stdout.splitlines() if l.strip() and not l.startswith(('running ', 'test '))]
    if p.returncode:
        lines += [f'FAILED {it[1]}: {p.stderr[-600:]}']
    return p.returncode, '\n'.join(lines)


bad = not tests
with ThreadPoolExecutor(int(env.get('VY_JOBS', '4'))) as pool:
    for f in as_completed([pool.submit(one, t) for t in tests]):
        code, text = f.result()
        bad |= code != 0
        print(text, flush=True)
print(f'{len(tests)} tests:', 'FAILED' if bad else 'all passed')
sys.exit(bad)
