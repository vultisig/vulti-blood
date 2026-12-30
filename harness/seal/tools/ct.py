#!/usr/bin/env python3
# Constant-time review helper (NOT YET RUN, see reports/crypto/seal.md):
#   otool -tV target/m-seal/blood/libvs_seal.a > dis.txt
#   python3 harness/seal/tools/ct.py dis.txt            counts per function
#   python3 harness/seal/tools/ct.py dis.txt times eval each branch, division
#                                                       and indexed load listed
import re, sys, collections
fn = None
funcs = collections.OrderedDict()
for line in open(sys.argv[1]):
    line = line.rstrip('\n')
    if line.endswith(':') and not line.startswith(('0', '\t', ' ')):
        fn = line[:-1]
        funcs.setdefault(fn, [])
        continue
    if fn and '\t' in line:
        parts = line.split('\t')
        if len(parts) >= 2:
            funcs[fn].append((parts[0], '\t'.join(parts[1:])))
want = sys.argv[2:]
cond = re.compile(r'^(b\.\w+|cbz|cbnz|tbz|tbnz)\b')
div = re.compile(r'^(udiv|sdiv)\b')
idx = re.compile(r'^(ldr\w*|str\w*)\t.*\[\w+, [xw]\d+(, (lsl|uxtw|sxtw)[^\]]*)?\]')
for f, ins in funcs.items():
    if '_blood$seal_seal.' not in f and not f.startswith('_vs_'):
        continue
    if want and not any(w in f for w in want):
        continue
    c = [i for i in ins if cond.match(i[1])]
    d = [i for i in ins if div.match(i[1])]
    x = [i for i in ins if idx.match(i[1])]
    print(f"{f}\tinsns={len(ins)}\tcondbr={len(c)}\tdiv={len(d)}\tindexed={len(x)}")
    if want:
        for i in c + d + x:
            print('   ', i[0], i[1])
