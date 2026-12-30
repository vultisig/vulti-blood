#!/usr/bin/env python3
"""Runs src/bin/secrets.rs `taint` under valgrind's memcheck for every
operation, the secrets marked undefined, and lists each place where a branch
or an address depended on one: the function, its offset, and its callers.

    python3 harness/pairing/tools/taint.py <secrets binary> [blood|rust|both] [operations...]"""
import bisect, os, re, subprocess, sys, tempfile, time, types
from concurrent.futures import ThreadPoolExecutor

OPS = ["new", "respond", "finish", "complete", "seal", "open", "to_qr", "from_qr"]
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
    cmd = ["valgrind", "--error-limit=no", "--num-callers=8", "--demangle=yes", "--main-stacksize=16000000"]
    if side == "rust" or op in ("seal", "open", "to_qr", "from_qr"):
        p = subprocess.run([*cmd, exe, "taint", side, op], stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
        said, log, marked = p.stdout, p.stderr, ""
    else:
        with tempfile.TemporaryDirectory() as d:
            v = subprocess.Popen([*cmd, "--vgdb=yes", "--vgdb-error=0", f"--vgdb-prefix={d}/v", exe, "taint", side, op], stdout=subprocess.PIPE, stderr=open(d + "/log", "w"), text=True)
            while not any(f.startswith("v") for f in os.listdir(d)): time.sleep(0.1)
            g = subprocess.run(["gdb", "-batch", "-x", os.path.join(os.path.dirname(os.path.abspath(__file__)), "public.py"), exe], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, env=dict(os.environ, VGDB_PREFIX=d + "/v"))
            try: said = v.communicate(timeout=120)[0]
            except subprocess.TimeoutExpired:  # gdb gave up and nothing lets it go on
                v.kill(); said = v.communicate()[0]
            log = open(d + "/log").read()
            marked = (re.search(r"MARKED .*", g.stdout) or [g.stdout[-600:]])[0]
    p = types.SimpleNamespace(stdout=said, stderr=log)
    out = []
    ran = p.stdout.strip() + (" (" + marked + ")" if marked else "")
    total = re.search(r"ERROR SUMMARY: (\d+) errors from (\d+) contexts", p.stderr)
    for block in re.split(r"\n==\d+== \n", p.stderr):
        m = re.search(r"(Conditional jump or move depends on uninit\w+|Use of uninit\w+ value of size \d+|Syscall param .*|Invalid .*)", block)
        if m:
            fr = re.findall(r"(?:at|by) 0x([0-9A-F]+): (.*?) \(", block)
            what = "branch" if m[1].startswith("Cond") else "address" if m[1].startswith("Use") else m[1]
            out.append((what, fr[0][0], [short(f) for _, f in fr[:4]]))
    return side, op, ran, total, out

jobs = [(s, o, "") for s in (["blood", "rust"] if side == "both" else [side]) for o in ops]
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
