#!/usr/bin/env python3
"""The static half of the review, on the linked program (the Blood objects in
it are those of the port's static library). For every function of the port
and every std.crypto function reached, it counts conditional branches,
divisions, memory operands with an index register and other instructions
whose time can depend on their operands. Each branch and indexed access is
then set against two dynamic runs over all operations of the port:

  - callgrind: was it executed at all;
  - the taint list (tools/taint.py): did it depend on a secret.

What was executed and not reported did not depend on a marked secret in those
runs. What was NOT executed has to be read; it is printed.

    python3 -I harness-ct/tools/static_x86.py <binary> <package> <taint.txt> [--unread]"""
import collections, os, re, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor

exe, pkg, taint = sys.argv[1:4]
unread = "--unread" in sys.argv
def out(*a):
    return subprocess.run(a, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True, check=True).stdout

def short(n):
    n = re.sub(r"\$[0-9a-f]{32}$", "", re.sub(r"^blood\$", "", n))
    return re.sub(r"^(keys|mlkem|mldsa|frost|p256|p384)_(?=\1)", "", n)

funcs, cur = collections.OrderedDict(), None
for l in out("objdump", "-d", "--no-show-raw-insn", exe).splitlines():
    m = re.match(r"^([0-9a-f]+) <(.+)>:$", l)
    if m:
        cur = funcs.setdefault(int(m[1], 16), (short(m[2]), []))[1]
        continue
    m = re.match(r"^ +([0-9a-f]+):\t(\S.*)$", l)
    if m and cur is not None:
        cur.append((int(m[1], 16), re.sub(r"\s+", " ", m[2]).strip()))

def cover(op):
    with tempfile.TemporaryDirectory() as d:
        f = os.path.join(d, "cg")
        subprocess.run(["valgrind", "--tool=callgrind", "--dump-instr=yes", "--compress-pos=no", "--compress-strings=no",
                        "--toggle-collect=vct_watched", f"--callgrind-out-file={f}", exe, "plain", "blood", op],
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=True)
        return {int(l[2:].split()[0], 16) for l in open(f) if l.startswith("0x")}

ran = set()
with ThreadPoolExecutor(4) as pool:
    for s in pool.map(cover, out(exe, "list").split()): ran |= s
flagged = collections.defaultdict(set)
for l in open(taint):
    m = re.match(r"  blood: (branch|address) (\S+)\+0x([0-9a-f]+) ", l)
    if m: flagged[m[2]].add(int(m[3], 16))

cond = re.compile(r"^(bnd |notrack )?(j(?!mp)\w+|loop\w*)\b")
div = re.compile(r"^(i?div[bwlq]?|v?f?(div|sqrt)[ps][sd])\b")
# Microcoded, or known to depend on the operand on some x86-64 processor.
vary = re.compile(r"^(rep\w*|bs[fr]\w*|pdep\w*|pext\w*|vpgather\w*|vpmaskmov\w*|maskmov\w*|vmaskmov\w*)\b")
index = re.compile(r"\([^)]*,%\w+[^)]*\)")
nomem = re.compile(r"^(lea|nop|data16|cs )")
sel = re.compile(r"^(cmov|set)")
print("function | instructions | branches: all / executed / on a secret / not executed | divisions | other variable-time | indexed: all / on a secret / not executed | cmov, setcc")
total = collections.Counter()
rest = []
for a, (name, ins) in funcs.items():
    mine = name.startswith(pkg + ".") or re.match(r"^v[bdfkpq]t?_", name)
    if not (mine or name.startswith("std.")): continue
    hit = any(i[0] in ran for i in ins)
    if not (mine or hit): continue
    c = [k for k, i in enumerate(ins) if cond.match(i[1])]
    x = [k for k, i in enumerate(ins) if index.search(i[1]) and not nomem.match(i[1])]
    d = [k for k, i in enumerate(ins) if div.match(i[1])]
    v = [k for k, i in enumerate(ins) if vary.match(i[1])]
    fl = lambda ks: [k for k in ks if ins[k][0] - a in flagged[name]]
    no = lambda ks: [k for k in ks if ins[k][0] not in ran]
    s = sum(1 for i in ins if sel.match(i[1]))
    print(f"{name}{'' if hit else ' (never entered)'} | {len(ins)} | {len(c)} / {len(c)-len(no(c))} / {len(fl(c))} / {len(no(c))} | {len(d)} | {len(v)} | {len(x)} / {len(fl(x))} / {len(no(x))} | {s}")
    total.update(functions=1, instructions=len(ins), branches=len(c), executed=len(c) - len(no(c)), secret=len(fl(c)), unexecuted=len(no(c)), divisions=len(d), varying=len(v), indexed=len(x), indexed_unexecuted=len(no(x)))
    if hit:
        for k in no(c) + no(x) + d + v:
            rest.append(f"  {name}+{ins[k][0]-a:#x}: " + " | ".join(re.sub(r"<.*?>", "", i[1]).strip() for i in ins[max(0, k - 3):k + 1]))
print("TOTAL", dict(total))
if unread:
    print("\nNot executed, or a division or variable-time instruction, with the three instructions before it:")
    print("\n".join(rest))
