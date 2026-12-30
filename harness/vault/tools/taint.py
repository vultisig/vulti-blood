#!/usr/bin/env python3
"""Runs src/bin/secrets.rs `taint` under valgrind's memcheck for every
operation, the session's m and k marked undefined, and lists each place IN
BLOOD CODE where a branch or an address depended on them. What the harness
does for the modules without a port (Rust, which looks a session's keys up in
a map by m) is counted apart.

    python3 -I harness/vault/tools/taint.py <secrets binary> [operations...]"""
import re
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

exe = sys.argv[1]
ops = sys.argv[2:] or subprocess.run([exe, 'list'], stdout=subprocess.PIPE, text=True).stdout.split()


def short(n):
    return re.sub(r'(_[0-9a-f]{20,})?\$[0-9a-f]{32}$|::h[0-9a-f]{16}$', '', re.sub(r'^blood\$', 'blood ', n))


def one(op):
    p = subprocess.run(['valgrind', '--error-limit=no', '--num-callers=12', '--main-stacksize=67108864', exe, 'taint', op],
                       stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
    found, host = {}, 0
    for block in re.split(r'\n==\d+== \n', p.stderr):
        m = re.search(r'(Conditional jump or move depends|Use of uninit\w+ value of size \d+|Syscall param .*|Invalid .*)', block)
        if not m:
            continue
        frames = [short(f) for f in re.findall(r'(?:at|by) 0x[0-9A-F]+: (.*?) \(', block)]
        if not frames[0].startswith('blood '):
            # memcmp and the like called by Blood count as Blood's.
            if not (len(frames) > 1 and frames[1].startswith('blood ') and re.match(r'(__)?(mem|str|bcmp)', frames[0])):
                host += 1
                continue
        what = 'branch' if m[1].startswith('Cond') else 'address' if m[1].startswith('Use') else m[1]
        key = f"{what} in {' < '.join(frames[:3])}"
        found[key] = found.get(key, 0) + 1
    return op, p.stdout.strip() or 'NO RESULT ' + p.stderr[-300:], found, host


with ThreadPoolExecutor(4) as pool:
    for op, ran, found, host in pool.map(one, ops):
        print(f'{ran}; {len(found)} kinds of place in Blood, {host} places in the harness', flush=True)
        for k, n in found.items():
            print(f'    {n} x {k}')
