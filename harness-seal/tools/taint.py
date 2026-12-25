#!/usr/bin/env python3
"""Runs src/bin/secrets.rs `taint` under valgrind's memcheck for every
operation, the secrets marked undefined, and lists each place where a branch
or an address depended on one: the function, its offset, and its callers.

    python3 harness-seal/tools/taint.py <secrets binary> [blood|rust|both] [operations...]"""
import bisect, re, subprocess, sys
from concurrent.futures import ThreadPoolExecutor

OPS = ["seal", "seal_rejected", "open_secret", "open_x", "open_shared", "open_device", "public_of_secret", "random_scalar", "deal",
       "reshare_part", "sum", "interpolate"]
exe = sys.argv[1]
side = sys.argv[2] if len(sys.argv) > 2 else "both"
ops = sys.argv[3:] or OPS
base = {}
for l in subprocess.run(["nm", exe], stdout=subprocess.PIPE, text=True).stdout.splitlines():
    p = l.split()
    if len(p) == 3 and p[1] in "tT":
        base[p[2]] = int(p[0], 16)
starts = sorted((a, n) for n, a in base.items())

def offset(addr):
    """Where in its function (as objdump of the library numbers it): valgrind
    loads a position-independent executable at 0x108000."""
    a = int(addr, 16) - 0x108000
    i = bisect.bisect_right(starts, (a, "~")) - 1
    return hex(a - starts[i][0]) if i >= 0 else "?"

def short(n):
    n = re.sub(r"^blood\$|(_[0-9a-f]{20,})?\$[0-9a-f]{32}$", "", n)
    return re.sub(r"_[0-9a-f]{40,}$|::h[0-9a-f]{16}$", "", n)

def one(job):
    side, op, n = job
    p = subprocess.run(["valgrind", "--error-limit=no", "--num-callers=8", "--demangle=yes", exe, "taint", side, op, str(n)],
                       stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
    out = []
    ran = p.stdout.strip()
    total = re.search(r"ERROR SUMMARY: (\d+) errors from (\d+) contexts", p.stderr)
    for block in re.split(r"\n==\d+== \n", p.stderr):
        m = re.search(r"(Conditional jump or move depends on uninit\w+|Use of uninit\w+ value of size \d+|Syscall param .*|Invalid .*)", block)
        if m:
            fr = re.findall(r"(?:at|by) 0x([0-9A-F]+): (.*?) \(", block)
            what = "branch" if m[1].startswith("Cond") else "address" if m[1].startswith("Use") else m[1]
            out.append((what, fr[0][0], [short(f) for _, f in fr[:4]]))
    return side, f"{op} {n}", ran, total, out

# The lengths of plaintext that take the cipher's different paths, for the
# operations with a cipher in them.
def lengths(op):
    return [200] if op in ("seal_rejected", "public_of_secret", "random_scalar", "deal", "reshare_part", "sum", "interpolate") else [0, 32, 200, 1024, 5000]

jobs = [(s, o, n) for s in (["blood", "rust"] if side == "both" else [side]) for o in ops for n in lengths(o)]
distinct = {}
with ThreadPoolExecutor(4) as pool:
    for s, op, ran, total, found in pool.map(one, jobs):
        print(f"{ran or s + ' ' + op + ': NO RESULT'}; {total[2] if total else '?'} places, {total[1] if total else '?'} times")
        for what, addr, frames in found:
            key = (s, f"{what} at +{offset(addr)} in {frames[0]}")
            distinct.setdefault(key, set()).add(op)
            print(f"    {what} at +{offset(addr)} in {' < '.join(frames)}")
print("\nDistinct places:")
for (s, place), where in sorted(distinct.items()):
    print(f"  {s}: {place}  [{', '.join(sorted({w.split()[0] for w in where}))}]")
