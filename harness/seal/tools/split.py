#!/usr/bin/env python3
"""The differential tests in parallel: the same cases as one full run
(a case depends on the seed and its number only), split by VS_FIRST.

    python3 harness/seal/tools/split.py <differential test binary> <vectors test binary> [jobs] [percent]

Prints each test's counts summed over its parts, the notes too, and fails if
any part fails, prints no counts, or a test did not run all its cases.
`percent` runs the first cases of each (the broken copies use it)."""
import os, re, subprocess, sys, collections
from concurrent.futures import ThreadPoolExecutor

CASES = {  # as in tests/differential.rs; and into how many parts
    "seal_open_round_trips": (100000, 16), "mutated_blobs": (100000, 12), "opening_with_the_device": (20000, 2),
    "random_scalars": (50000, 1), "pq_deal": (50000, 1), "pq_reshare_part": (50000, 1), "pq_poly": (100000, 1),
    "pq_sum": (50000, 1), "pq_interpolate": (50000, 2), "pq_reshare_across": (5000, 1),
}
diff, vec = sys.argv[1], sys.argv[2]
jobs = int(sys.argv[3]) if len(sys.argv) > 3 else 4
percent = int(sys.argv[4]) if len(sys.argv) > 4 else 100

def part(job):
    test, first, n = job
    env = dict(os.environ, VS_FIRST=str(first), VS_CASES=str(n))
    p = subprocess.run([diff, "--exact", test, "--nocapture"], env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    return test, first, p.returncode, p.stdout

todo = []
for t, (n, k) in CASES.items():
    n = n * percent // 100
    k = min(k, n)
    edges = [n * i // k for i in range(k + 1)]
    todo += [(t, a, b - a) for a, b in zip(edges, edges[1:])]
with ThreadPoolExecutor(jobs) as pool:
    done = list(pool.map(part, todo))

bad = 0
total = [0, 0, 0]
for t, (n, k) in CASES.items():
    n = n * percent // 100
    sums, notes, trouble = [0, 0, 0], collections.Counter(), []
    for test, first, rc, out in done:
        if test != t:
            continue
        m = re.search(rf"{t}: cases=(\d+) compared=(\d+) mismatches=(\d+) seed=(\w+) first={first}\n +(.*)", out)
        if not m:
            trouble.append(f"part at {first}: exit {rc}, no counts: {out.strip().splitlines()[-3:]}")
            continue
        for i in range(3):
            sums[i] += int(m[i + 1])
        seed = m[4]
        for x in m[5].split():
            w, c = x.rsplit("=", 1)
            notes[w] += int(c)
        if (rc != 0) != (int(m[3]) != 0):
            trouble.append(f"part at {first}: exit {rc} with {m[3]} mismatches")
        if int(m[3]):
            trouble += re.findall(r"  MISMATCH .*", out)[:1]
    ok = not trouble and sums[0] == n and sums[2] == 0
    bad += not ok
    total = [a + b for a, b in zip(total, sums)]
    print(f"{t}: cases={sums[0]} compared={sums[1]} mismatches={sums[2]} {'ok' if ok else 'FAILED'}")
    print("    " + " ".join(f"{w}={c}" for w, c in sorted(notes.items())))
    for x in trouble[:3]:
        print("    " + x)
print(f"TOTAL: cases={total[0]} compared={total[1]} mismatches={total[2]}, tests failed {bad} of {len(CASES)}")
p = subprocess.run([vec, "--nocapture"], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
print("vectors:", (re.findall(r"test result:.*", p.stdout) or ["no result, exit %d" % p.returncode])[0])
print("vectors failed:", " ".join(re.findall(r"^test (\w+) \.\.\. FAILED", p.stdout, re.M)) or "none")
sys.exit(bool(bad or p.returncode))
