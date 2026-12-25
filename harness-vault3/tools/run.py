#!/usr/bin/env python3
"""The differential tests over the cores, and the fixture tests.

    cd harness-vault3 && CARGO_TARGET_DIR=<dir> python3 -I tools/run.py [seed or -] [percent] [jobs]

Builds the tests, runs each differential test in slices (VK3_SPLIT: a case
depends on the seed and its number only), adds the slices up and fails if a
slice failed, printed no counts, or a test did not run all its cases."""
import collections, os, re, subprocess, sys
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
seed = sys.argv[1] if len(sys.argv) > 1 else "-"
percent = int(sys.argv[2]) if len(sys.argv) > 2 else 100
jobs = int(sys.argv[3]) if len(sys.argv) > 3 else 4
env = dict(os.environ, VK3_PERCENT=str(percent))
if seed != "-":
    env["VK3_SEED"] = seed
b = subprocess.run(["cargo", "test", "--offline", "--release", "--no-run", "--test", "differential", "--test", "vectors"], cwd=HERE, env=env,
                   stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
exe = {n: os.path.join(HERE, p) for n, p in re.findall(r"tests/(\w+)\.rs \((.*?)\)", b.stdout)}
if b.returncode or len(exe) != 2:
    sys.exit(b.stdout[-3000:])
want = {n: int(c.replace("_", "")) * percent // 100 for n, c in
        re.findall(r'Run::new\("(\w+)", 0x\w+, ([\d_]+)\)', open(os.path.join(HERE, "tests/differential.rs")).read())}

def part(job):
    t, k, n = job
    p = subprocess.run([exe["differential"], "--exact", t, "--nocapture"], env=dict(env, VK3_SPLIT=f"{k}/{n}"), stdout=subprocess.PIPE,
                       stderr=subprocess.STDOUT, text=True)
    return t, k, p.returncode, p.stdout

todo = [(t, k, n) for t in want for n in [1 if percent < 5 else 8] for k in range(n)]
got = {t: [collections.Counter(), collections.Counter(), []] for t in want}
with ThreadPoolExecutor(jobs) as pool:
    for t, k, rc, out in pool.map(part, todo):
        m = re.search(r"cases (\d+) comparisons (\d+) refused by both (\d+) mismatches (\d+) seed (\w+)", out)
        if not m:
            got[t][2].append(f"slice {k}: exit {rc}, no counts: {out.strip().splitlines()[-3:]}")
            continue
        got[t][0].update(cases=int(m[1]), comparisons=int(m[2]), refused=int(m[3]), mismatches=int(m[4]))
        shown = m[5]
        for w, c in re.findall(r"^  (\S+) (\d+)$", out, re.M):
            got[t][1][w] += int(c)
        got[t][2] += re.findall(r"  MISMATCH .*", out)[:1]
        if rc and m[4] == "0":
            got[t][2].append(f"slice {k}: exit {rc}")
bad, total = 0, collections.Counter()
for t, (c, notes, trouble) in got.items():
    ok = not trouble and c["cases"] == want[t] and c["mismatches"] == 0
    bad += not ok
    total.update(c)
    print(f"{t}: cases {c['cases']} comparisons {c['comparisons']} refused by both {c['refused']} mismatches {c['mismatches']} {'ok' if ok else 'FAILED'}")
    print("    " + " ".join(f"{w}={n}" for w, n in sorted(notes.items())))
    for x in trouble[:2]:
        print("    " + x)
print(f"TOTAL (seed {shown}): cases {total['cases']} comparisons {total['comparisons']} refused by both {total['refused']} mismatches {total['mismatches']}; tests failed {bad} of {len(want)}")
p = subprocess.run([exe["vectors"], "--nocapture"], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
print("fixtures:", (re.findall(r"test result:.*?failed", p.stdout) or [f"no result, exit {p.returncode}"])[0], "|", " ".join(re.findall(r"^test (\w+) \.\.\. FAILED", p.stdout, re.M)))
sys.exit(bool(bad or p.returncode))
