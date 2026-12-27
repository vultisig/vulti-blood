#!/usr/bin/env python3
"""no-lines.py <symbol file>: how many functions, and how many exports, have no line."""
import subprocess, sys
f = sys.argv[1]
def run(a, **k): return subprocess.run(a, capture_output=True, text=True, check=True, **k).stdout
s = {}
for l in run(['llvm-nm', '--defined-only', f]).splitlines():
    a, t, n = l.split(' ', 2)
    if t in 'tTwW': s[int(a, 16)] = n
r = run(['llvm-symbolizer', '--obj=' + f, '--no-inlines'], input=''.join(f'{a:#x}\n' for a in s)).strip().split('\n\n')
assert len(r) == len(s)
no = [n for n, b in zip(s.values(), r) if b.split('\n')[1].startswith('??')]
ex = sum(n.startswith('vb_') for n in s.values())
print(f'functions {len(s)}, without a line {len(no)}; exports {ex}, without {sum(n.startswith("vb_") for n in no)}')
