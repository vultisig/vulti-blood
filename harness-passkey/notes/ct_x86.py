#!/usr/bin/env python3
"""Reads x86-64 machine code (ct.py is the arm64 one):
    objdump -dr --no-show-raw-insn libvpk_passkey.a > code.s
    ct_x86.py [-v] [-c] code.s <function name, or its start and *>...
For each function: its length, its conditional jumps, its divisions, and its
loads with an index register. -v lists those lines, -c the calls."""
import re, sys
args = sys.argv[1:]
flags = [a for a in args if a in ('-v', '-c')]
args = [a for a in args if a not in flags]
funcs, cur = {}, None
clean = lambda s: re.sub(r'\$[0-9a-f]{32}', '', s).replace('blood$passkey_passkey.', '')
for line in open(args[0]):
    m = re.match(r'^[0-9a-f]+ <(.+)>:$', line)
    if m:
        cur = funcs.setdefault(clean(m.group(1)), [])
    elif cur is not None and line.strip():
        cur.append(line.rstrip())
jump = re.compile(r'\t(j(?!mp)[a-z]+|loop\w*)\b')
div = re.compile(r'\t(i?div[a-z]*)\s')
indexed = re.compile(r'\(%\w+,%\w+(,\d)?\)|\(,%\w+,\d\)')
for name, ins in funcs.items():
    if not any(w == name or (w.endswith('*') and name.startswith(w[:-1])) for w in args[1:]):
        continue
    code = [l for l in ins if re.match(r'^\s*[0-9a-f]+:\t(?!R_)', l)]
    j = [l for l in code if jump.search(l)]
    d = [l for l in code if div.search(l) and '%xmm' not in l]
    x = [l for l in code if indexed.search(l) and '\tlea' not in l and '\tnop' not in l and '\tcs nop' not in l]
    print(f"{name}: {len(code)} instructions, {len(j)} conditional jumps, {len(d)} divisions, {len(x)} indexed accesses")
    if '-v' in flags:
        for l in ins:
            if l in j or l in d or l in x: print('   ', l.strip())
    if '-c' in flags:
        calls = sorted({clean(m.group(1)) for l in ins for m in [re.search(r'R_X86_64_(?:PLT32|PC32|GOTPCRELX?|REX_GOTPCRELX)\s+(\S+?)[-+]0x', l)] if m and 'blood$' in m.group(1)})
        print('    calls:', ' '.join(calls))
