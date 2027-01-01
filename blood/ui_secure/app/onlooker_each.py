#!/usr/bin/env python3
"""What each step of each session wrote, beside onlooker.py, which compares many: for finding WHY a value follows the name.
  onlooker_each.py [busy] <vulti-ui> <folder devices.sh made> <one|two> [pairs, 12]
For each session: the name's kind, which kind of session went before it, and for each look of Mac A how many files were made in that step, and of those
how many times each file was put in place, in the order of the first. Sessions that should be alike and are not stand out."""
import collections, sys
from pathlib import Path
pairs = int(sys.argv.pop()) if sys.argv[-1].isdigit() else 12
s = (Path(__file__).resolve().parent / "onlooker.py").read_text(); cut = s.index("\nbegan = time.time()\nwith "); s = s[:cut]
def put(a, b):
    global s
    assert s.count(a) == 1, a
    s = s.replace(a, b)
put("self.n += 1; self.ids += bool(mask & CREATE)", "self.n += 1; self.ids += bool(mask & CREATE); self.log = getattr(self, 'log', []) + ([f] if mask & TO else [])")
put("        self.drain(); out = {}; files", "        self.drain(); put_there, self.log = getattr(self, 'log', []), []; out = {}; files")
put("        self.wrote = set(); return out", "        self.wrote = set(); out['.'] = dict(put=put_there); return out")
exec(compile(s, "onlooker.py", "exec"))
two = "two" in args[2:]
STARTS = {(two, last): start(two, last) for last in ("vault", "decoy")}
def go(a): return a, one(two, "work", a[1], a[0])
with concurrent.futures.ThreadPoolExecutor(2) as pool: done = list(pool.map(go, [(i, real) for i in range(pairs) for real in (True, False)]))
seen = collections.defaultdict(collections.Counter)
for (i, real), looks in done:
    kind = f"{'vault' if real else 'decoy'} after {('vault', 'decoy')[i % 2]}"
    for step, files in looks.items(): seen[step][kind, tuple(collections.Counter("slot" if f.startswith("slots/") else f for f in files["."]["put"]).items())] += 1
for step, c in seen.items():
    print(step)
    for (kind, put_), n in sorted(c.items()): print(f"  {kind}, {n} times: {sum(k for _, k in put_)} put: " + " ".join(f"{f}{f'*{k}' if k > 1 else ''}" for f, k in put_))
shutil.rmtree(room)
