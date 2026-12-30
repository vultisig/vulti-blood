#!/usr/bin/env python3
"""Constant-time review helper for x86-64 (reports/crypto/sshroot.md):

  objdump -d -r --no-show-raw-insn target/m-sshroot/blood/libvr_sshroot.a > dis.txt
  python3 -I harness-sshroot/tools/ct.py dis.txt            counts per function
  python3 -I harness-sshroot/tools/ct.py dis.txt NAME...    each conditional jump
        (with what set its flags), division, and load by a register index, of
        the functions whose name holds NAME

It finds the places to read; it does not know what is secret. cmov, setcc,
sbb and adc are not listed: they do not branch."""
import collections
import re
import sys

JCC = re.compile(r'^j(?!mp)\w+\b')
DIV = re.compile(r'^i?div[bwlq]?\b')
# A memory operand with an index register: disp(base,index,scale). `lea`
# touches no memory; `nop` operands are padding.
IDX = re.compile(r'\(%?\w*,%\w+')
FLAGS = re.compile(r'^(cmp|test|sub|add|dec|inc|and|or|xor|sh[lr]|sar|neg|bt|adc|sbb|vptest|ptest|ucomi|v?pcmp|sha)')

funcs = collections.OrderedDict()
name = None
for line in open(sys.argv[1]):
    m = re.match(r'^[0-9a-f]+ <(.*)>:$', line)
    if m:
        name = m.group(1)
        funcs[name] = []
        continue
    m = re.match(r'^\s+([0-9a-f]+):\t(.*?)\s*$', line)
    if m and name is not None and not m.group(2).startswith('R_X86'):
        funcs[name].append((m.group(1), m.group(2)))

want = sys.argv[2:]
for name, body in funcs.items():
    if want and not any(w in name for w in want):
        continue
    if not want and 'sshroot' not in name and 'seal' not in name and not re.match(r'v[rs]_', name) and 'crypto' not in name:
        continue
    jumps, divs, loads = [], [], []
    last = ''
    for at, ins in body:
        if JCC.match(ins):
            jumps.append((at, ins.split('#')[0].strip(), last))
        if DIV.match(ins):
            divs.append((at, ins, ''))
        if IDX.search(ins) and not ins.startswith(('lea', 'nop', 'cs nop', 'data16')):
            loads.append((at, ins, ''))
        if FLAGS.match(ins):
            last = ins
    print(f'{name}\tinsns={len(body)}\tjcc={len(jumps)}\tdiv={len(divs)}\tindexed={len(loads)}')
    if want:
        for kind, found in (('J', jumps), ('D', divs), ('X', loads)):
            for at, ins, why in found:
                print(f'   {kind} {at}: {ins}' + (f'    <- {why}' if why else ''))
