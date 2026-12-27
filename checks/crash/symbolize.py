#!/usr/bin/env python3
"""symbolize.py <symbol file> <shipped binary> [<crash text file>]: names and lines for the addresses of a Blood crash text.
The text carries absolute addresses and no load base (reports/crash/upstream/01), so the base is
recovered from the frame inside _start: it is the one value that puts that frame on _start's call."""
import re, subprocess, sys
sym, ship = sys.argv[1], sys.argv[2]
text = open(sys.argv[3]).read() if len(sys.argv) > 3 else sys.stdin.read()
pcs = [int(m.group(1), 16) for m in re.finditer(r'#\d+ .*?0x([0-9a-f]+)', text)]
def run(*a): return subprocess.run(a, capture_output=True, text=True, check=True).stdout
start = next(int(l.split()[0], 16) for l in run('llvm-nm', '--defined-only', sym).splitlines() if l.endswith(' _start'))
dis = run('llvm-objdump', '-d', '--no-show-raw-insn', f'--start-address={start}', f'--stop-address={start + 64}', ship)
ins = [(int(m.group(1), 16), m.group(2)) for m in re.finditer(r'^\s*([0-9a-f]+):\s+(\S+)', dis, re.M)]
# the report prints return address - 1
rets = [ins[i + 1][0] - 1 for i, (_, op) in enumerate(ins[:-1]) if op.startswith('call')]
bases = {p - r for p in pcs for r in rets if p > r and (p - r) % 4096 == 0}
assert len(bases) == 1, f'base not found: {bases}'
base = bases.pop()
end = max(int(l.split()[0], 16) + int(l.split()[1], 16)
          for l in run('llvm-nm', '-S', '--defined-only', sym).splitlines() if len(l.split()) == 4 and l.split()[2] in 'tT')
for n, p in enumerate(pcs):
    off = p - base
    if not 0 < off < end:
        print(f'#{n} outside the program (a system library)'); continue
    out = run('llvm-symbolizer', '--obj=' + sym, '--inlines', hex(off)).strip().split('\n')
    print(f'#{n} +{off:#x} ' + ' <- '.join(f'{out[i]} {out[i + 1].split("/")[-1]}' for i in range(0, len(out), 2)))
