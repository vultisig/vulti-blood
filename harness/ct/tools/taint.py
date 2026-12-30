#!/usr/bin/env python3
"""Runs `secrets taint` (src/main.rs) under valgrind's memcheck for every
operation, the secrets marked undefined, and lists each place where a branch
or an address depended on one: function, offset in it, the instruction, and
its callers. From harness/shares/tools/taint.py; this one also reads the
instruction out of the program and knows no operation names.

    python3 -I harness/ct/tools/taint.py <binary> [blood|rust|both] [operations...]"""
import bisect, collections, re, subprocess, sys
from concurrent.futures import ThreadPoolExecutor

def out(*a):
    return subprocess.run(a, stdout=subprocess.PIPE, text=True, check=True).stdout

exe = sys.argv[1]
side = sys.argv[2] if len(sys.argv) > 2 else "both"
ops = sys.argv[3:] or out(exe, "list").split()
syms = sorted((int(p[0], 16), p[2]) for p in (l.split() for l in out("nm", exe).splitlines()) if len(p) == 3 and p[1] in "tT")
starts = [a for a, _ in syms]
names = [n for _, n in syms if n.startswith("_R")]
rust = dict(zip(names, subprocess.run(["c++filt"], input="\n".join(names), stdout=subprocess.PIPE, text=True, check=True).stdout.split("\n")))
insns = {}
for l in out("objdump", "-d", "--no-show-raw-insn", exe).splitlines():
    m = re.match(r"^ +([0-9a-f]+):\t(\S.*)$", l)
    if m: insns[int(m[1], 16)] = re.sub(r"\s+", " ", re.sub(r"<.*", "", m[2])).strip()

def short(n):
    if n.startswith("_R"): n = re.sub(r"<([^<>]*::)?|>|::h[0-9a-f]{16}", "", rust.get(n, n))[:110]
    n = re.sub(r"^blood\$", "", n)
    n = re.sub(r"\$[0-9a-f]{32}$", "", n)
    n = re.sub(r"^(keys|mlkem|mldsa|frost|p256|p384)_(?=\1)", "", n)
    return re.sub(r"::h[0-9a-f]{16}$|17h[0-9a-f]{16}E.*$", "", n)

def place(addr):
    """valgrind loads a position-independent program at 0x108000."""
    a = int(addr, 16) - 0x108000
    i = bisect.bisect_right(starts, a) - 1
    return (short(syms[i][1]), a - starts[i], insns.get(a, "?")) if 0 <= i else ("?", a, "?")

def one(job):
    s, op = job
    p = subprocess.run(["valgrind", "--error-limit=no", "--num-callers=8", exe, "taint", s, op], stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
    total = re.search(r"ERROR SUMMARY: (\d+) errors from (\d+) contexts", p.stderr)
    found = []
    for block in re.split(r"\n==\d+== \n", p.stderr):
        m = re.search(r"(Conditional jump or move depends on uninit\w+|Use of uninit\w+ value of size \d+|Syscall param .*|Invalid .*)", block)
        if m:
            what = "branch" if m[1].startswith("Cond") else "address" if m[1].startswith("Use") else m[1]
            fr = re.findall(r"(?:at|by) 0x([0-9A-F]+): ", block)
            found.append((what, [place(a) for a in fr[:5]], len(fr) and int(fr[0], 16) < 0x4000000))
    return s, op, p.stdout.strip(), total, found

jobs = [(s, o) for s in (["blood", "rust"] if side == "both" else [side]) for o in ops]
distinct = collections.OrderedDict()
with ThreadPoolExecutor(4) as pool:
    for s, op, ran, total, found in pool.map(one, jobs):
        print(f"{ran or s + ' ' + op + ': NO RESULT'}; {total[2] if total else '?'} places, {total[1] if total else '?'} times")
        for what, fr, own in found:
            f, off, ins = fr[0] if own else ("(a system library)", 0, "?")
            by = next((x[0] for x in fr[1:] if x[0] != f), "")
            distinct.setdefault((s, what, f, off, ins, by if not by.startswith(('vct', 'v0')) else ''), []).append(op)
print("\nDistinct places (side: what, function+offset, instruction, called from, operations):")
for (s, what, f, off, ins, by), where in sorted(distinct.items(), key=lambda x: x[0][:4]):
    print(f"  {s}: {what} {f}+{off:#x}  `{ins}`  < {by}  [{', '.join(dict.fromkeys(where))}]")
