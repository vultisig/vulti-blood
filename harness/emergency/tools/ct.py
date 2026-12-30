#!/usr/bin/env python3
# Constant-time review helper for x86-64, over objdump's output:
#   objdump -dr --no-show-raw-insn target/m-emergency/blood/libvem_emergency.a > dis.txt
#   python3 -I harness/emergency/tools/ct.py dis.txt                 counts per function
#   python3 -I harness/emergency/tools/ct.py dis.txt stretch opened_of   those listed: each conditional
#                      branch with the comparison before it, division, indexed access, call
# It only finds the places; whether a value there is secret is for a reader.
import re, sys
JCC = re.compile(r"^j(?!mp)\w+$")
funcs, name = {}, None
for line in open(sys.argv[1]):
    m = re.match(r"^[0-9a-f]+ <(.*)>:$", line)
    if m:
        name = re.sub(r"\$[0-9a-f]{32}$", "", m[1]).removeprefix("blood$").removeprefix("emergency_")
        funcs.setdefault(name, [])
        continue
    m = re.match(r"^\s+[0-9a-f]+: R_X86\S+\s+(\S+)$", line)
    if m and name and funcs[name]:
        funcs[name][-1][3] = m[1]
        continue
    m = re.match(r"^\s+([0-9a-f]+):\t(\S+)\s*(.*)$", line)
    if m and name:
        funcs[name].append([m[1], m[2], m[3], ""])
for f, code in funcs.items():
    if len(sys.argv) > 2 and not any(w in f for w in sys.argv[2:]):
        continue
    jcc = [i for i, c in enumerate(code) if JCC.match(c[1])]
    div = [i for i, c in enumerate(code) if re.match(r"^i?div", c[1])]
    idx = [i for i, c in enumerate(code) if c[1] not in ("lea", "nopw", "nopl", "nop") and re.search(r"\(%\w+,%\w+|\(,%\w+", c[2])]
    call = [i for i, c in enumerate(code) if c[1].startswith("call")]
    print(f"{f}: {len(code)} instructions, {len(jcc)} conditional branches, {len(div)} divisions, {len(idx)} indexed, {len(call)} calls")
    if len(sys.argv) > 2:
        for i in sorted(jcc + div + idx + call):
            at, op, arg, rel = code[i]
            arg = re.sub(r"<.*\+(0x[0-9a-f]+)>", r"\1", arg)
            if i in jcc:
                j = next((j for j in range(i - 1, max(i - 9, -1), -1) if re.match(r"^(cmp|test|sub|add|dec|inc|and|or|bt|neg|shr|xor)", code[j][1])), None)
                arg += "    after " + (f"{code[j][1]} {code[j][2]}" if j is not None else "?")
            rel = re.sub(r"\$[0-9a-f]{32}", "", rel)
            print(f"    {at}: {op} {arg}" + (f"    -> {rel}" if op.startswith(("call", "jmp")) or rel else ""))
