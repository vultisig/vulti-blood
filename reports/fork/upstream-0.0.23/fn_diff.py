#!/usr/bin/env python3
"""Which functions of a release archive a compiler change has altered, so that only those need reading again.
    python3 -I fn_diff.py <old.a> <new.a> <package name>
A function is its instructions with relocations, by name without the compiler's hash; addresses inside it are
made relative, hashes in the names it refers to are dropped. Prints: same text | same instructions, other
operands | changed, with conditional jumps, moves and divisions before and after."""
import collections, re, subprocess, sys
JCC = re.compile(r"^j(?!mp)"); H = re.compile(r"\$[0-9a-f]{32}|\.[0-9]+(?=$|[+-])|__unnamed_\d+|\.L[\w.$]+")
def load(path):
    fns, cur, base = collections.defaultdict(list), None, 0
    for l in subprocess.run(["objdump", "-dr", "--no-show-raw-insn", path], stdout=subprocess.PIPE, text=True, check=True).stdout.splitlines():
        if m := re.match(r"^([0-9a-f]+) <(.*)>:$", l):
            cur = []; base = int(m[1], 16); fns[H.sub("", m[2])].append(cur)
        elif cur is None: continue
        elif m := re.match(r"^\s+[0-9a-f]+: (R_\S+)\s+(\S+)", l): cur.append(("@", m[1] + " " + H.sub("", m[2])))
        elif m := re.match(r"^\s+([0-9a-f]+):\t(\S+)\s*(.*)$", l):
            op, a = m[2], re.sub(r"\s*#.*", "", m[3])
            if op.startswith(("j", "call")) and (t := re.match(r"([0-9a-f]+) <", a)): a = hex(int(t[1], 16) - int(m[1], 16))
            if op.startswith("nop") or "nopw" in l or "xchg   %ax,%ax" in l: continue
            cur.append((op, a))
    return fns
old, new = load(sys.argv[1]), load(sys.argv[2]); pkg = sys.argv[3]
num = lambda f, r: sum(bool(re.match(r, o)) for o, _ in f)
tot = collections.Counter()
for n in sorted({*old, *new}):
    std = not (n.startswith(f"blood${pkg}") or re.match(r"v[a-z]_", n))
    k = "std" if std else "port"
    a, b = old.get(n, []), new.get(n, [])
    if not a or not b: tot[k, "only old" if a else "only new"] += 1; s = "ONLY " + ("OLD" if a else "NEW"); a, b = a or [[]], b or [[]]
    elif sorted(map(str, a)) == sorted(map(str, b)): tot[k, "same"] += 1; continue
    elif [[o for o, _ in f if o != "@"] for f in a] == [[o for o, _ in f if o != "@"] for f in b]: tot[k, "same instructions"] += 1; s = "OPERANDS"
    else: tot[k, "changed"] += 1; s = "CHANGED"
    fa, fb = [i for f in a for i in f], [i for f in b for i in f]
    print(f"{k} {s} {n}: instructions {len(fa)}>{len(fb)} jcc {num(fa, r'j(?!mp)')}>{num(fb, r'j(?!mp)')} cmov {num(fa, 'cmov')}>{num(fb, 'cmov')} div {num(fa, 'i?div')}>{num(fb, 'i?div')}")
print("TOTAL", dict(sorted((" ".join(k), v) for k, v in tot.items())))
