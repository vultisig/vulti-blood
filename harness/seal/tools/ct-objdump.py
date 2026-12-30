#!/usr/bin/env python3
# Constant-time review helper: ct.py for GNU objdump on x86-64. It counts and
# lists the same three things in the same functions; only the reading of the
# disassembly and the instruction names differ.
#   objdump -dr --no-show-raw-insn -M intel target/m-seal/blood/libvs_seal.a > dis.txt
#   python3 harness/seal/tools/ct-objdump.py dis.txt            counts per function
#   python3 harness/seal/tools/ct-objdump.py dis.txt times eval each branch, division
#                                                               and indexed load or store listed
import re, sys, collections
fn = None
funcs = collections.OrderedDict()
for line in open(sys.argv[1]):
    line = line.rstrip('\n')
    m = re.match(r'^[0-9a-f]+ <(.*)>:$', line)
    if m:
        fn = m[1]
        # Two symbols of one name (members of the archive) stay apart.
        while fn in funcs:
            fn += "'"
        funcs[fn] = []
        continue
    m = re.match(r'^ *([0-9a-f]+):\t(\S.*)$', line)
    if fn and m and not m[2].startswith('R_X86'):
        funcs[fn].append((m[1], m[2]))
want = sys.argv[2:]
# Conditional jumps (all but jmp), and the loop instructions.
cond = re.compile(r'^(bnd |notrack )?(j(?!mp)\w+|loop\w*)\b')
div = re.compile(r'^i?div\b')
# A memory operand with an index register: [base+index*scale+...]. `lea` and
# `nop` read nothing.
idx = re.compile(r'^(?!lea|nop|data16|cs nop).*\[[^\]]*\*[1248]')
for f, ins in funcs.items():
    if 'blood$seal_seal.' not in f and not f.startswith('vs_'):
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
