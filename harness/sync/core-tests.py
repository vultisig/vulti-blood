#!/usr/bin/env python3
"""Runs vulti-core's own tests that reconcile, resolve or sync, unchanged, on
core-tests/ (the real core, with every reconcile and resolve run in Blood too
and compared). The files are copied from cargo's checkout of the core at the
pinned commit into core-tests/tests, which git ignores.

    python3 -I harness/sync/core-tests.py [file...]

Prints each file's result line and how many calls were compared. A test that
measures time or memory of the real core may fail here for what this adds: the
report names those."""
import collections
import glob
import os
import re
import shutil
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
# Not hash_pins: it pins what a reconcile writes from the test's own random
# bytes, and core-tests/ gives both sides others. tests/pins.rs has those pins.
FILES = ['activity', 'activity_hardening', 'backup', 'codes', 'convergence', 'deletions', 'history', 'import_counts', 'items',
         'merge', 'passkeys', 'released_sites', 'share', 'sketch', 'sync', 'sync_fuzz', 'sync_hardening', 'sync_released', 'vault_v3']
crate = os.path.join(HERE, 'core-tests')
env = dict(os.environ, CARGO_TARGET_DIR=os.environ.get('CARGO_TARGET_DIR', os.path.join(HERE, '../../target/m-sync')) + '-core')
meta = subprocess.run(['cargo', 'metadata', '--offline', '--locked', '--format-version', '1'], cwd=HERE, capture_output=True, text=True, check=True).stdout
core = re.search(r'"([^"]*/crates/vulti-core)/Cargo.toml"', meta)[1]
want = sys.argv[1:] or FILES
to = os.path.join(crate, 'tests')
shutil.rmtree(to, ignore_errors=True)
os.makedirs(to)
for name in ['common', 'fixtures', 'old']:
    shutil.copytree(os.path.join(core, 'tests', name), os.path.join(to, name))
for f in want:
    shutil.copy(os.path.join(core, 'tests', f + '.rs'), to)
for f in glob.glob(os.path.join(core, 'tests', '*.json')):
    shutil.copy(f, to)
counts = os.path.join(env['CARGO_TARGET_DIR'], 'counts.txt')
os.makedirs(env['CARGO_TARGET_DIR'], exist_ok=True)
if os.path.exists(counts):
    os.remove(counts)
built = subprocess.run(['cargo', 'test', '--offline', '--release', '--no-run', '--tests'], cwd=crate, env=env, capture_output=True, text=True)
if built.returncode:
    sys.exit(built.stderr[-6000:])
exes = dict(re.findall(r'Executable tests/(\w+)\.rs \((.*)\)', built.stderr))


def one(f):
    p = subprocess.run([os.path.join(crate, exes[f])], cwd=crate, env=dict(env, VY_COUNTS=counts), capture_output=True, text=True)
    out = [f'{f}: {" ".join(re.findall(r"^test result: (.*)$", p.stdout, re.M)) or p.stderr[-500:]}']
    for t in re.findall(r'^test (\S+) \.\.\. FAILED', p.stdout, re.M):
        why = re.search(rf"---- {re.escape(t)} stdout ----\n(.*?)\n\n", p.stdout, re.S)
        out.append(f'    FAILED {t}: {why[1][:600] if why else ""}')
    return p.returncode != 0, '\n'.join(out)


bad = False
with ThreadPoolExecutor(int(env.get('VY_JOBS', '3'))) as pool:
    for failed, text in pool.map(one, want):
        bad |= failed
        print(text, flush=True)
print('compared:', dict(collections.Counter(open(counts).read().split('\n')[:-1])) if os.path.exists(counts) else 'nothing')
sys.exit(bad)
