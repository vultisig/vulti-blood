#!/usr/bin/env python3
# EXPERIMENT (reports/crypto/sharing.md): constant-time review helper for the
# Linux x86-64 build (the ct.py tools read macOS otool output):
#   objdump -dr --no-show-raw-insn <lib.a> > dis.txt
#   python3 -I ct_x86.py dis.txt <package>           counts per function
#   python3 -I ct_x86.py dis.txt <package> times ..  each branch (with the
#       three instructions before it), division and register-indexed load of
#       the functions whose name has one of the words
# It counts; what a branch is ON is for a reader to say.
import re, sys
funcs, fn = {}, None
for line in open(sys.argv[1]):
    m = re.match(r'^[0-9a-f]+ <(.+)>:$', line)
    if m:
        fn = funcs.setdefault(m.group(1), [])
        continue
    if fn is None: continue
    m = re.match(r'^\s+([0-9a-f]+):\t(\S.*)$', line.rstrip())
    if m and not m.group(2).startswith('R_X86'):
        fn.append((m.group(1), m.group(2).strip()))
    elif 'R_X86' in line and fn:
        fn[-1] = (fn[-1][0], fn[-1][1] + '   ; ' + line.split()[-1])
pkg, want = sys.argv[2], sys.argv[3:]
cond = re.compile(r'^j(?!mp)\w+\s')
div = re.compile(r'^i?div')
# A load whose address has an index register: disp(base,index,scale).
idx = re.compile(r'\([^)]*,%r[^)]*\)')
seg = re.compile(r'^(lea|nop|data16|cs )')
for f, ins in funcs.items():
    if f'blood${pkg}_' not in f: continue
    name = f.split('_', 1)[1].rsplit('$', 1)[0]
    if want and not any(w == name or w in name for w in want): continue
    c = [i for i, x in enumerate(ins) if cond.match(x[1])]
    d = [i for i, x in enumerate(ins) if div.match(x[1])]
    x = [i for i, y in enumerate(ins) if idx.search(y[1]) and not seg.match(y[1])]
    print(f"{name}\tinsns={len(ins)}\tcondbr={len(c)}\tdiv={len(d)}\tindexed={len(x)}")
    if want:
        for i in c:
            print('   ', ' | '.join(y[1] for y in ins[max(0, i - 3):i + 1]))
        for i in d + x:
            print('    *', ins[i][0], ins[i][1])
