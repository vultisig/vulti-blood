#!/usr/bin/env python3
"""Names the places that freed.c found: freed.py <file>. The calls that were open when the block was freed, the last one first."""
import bisect, collections, functools, subprocess, sys
import os
if not os.path.exists(sys.argv[1]): print("0 places"); sys.exit()
run = lambda *a: subprocess.run(a, capture_output=True, text=True).stdout.splitlines()
@functools.cache
def table(program):
    all = sorted((int(p[0], 16), p[2]) for p in (l.split(" ", 2) for l in run("nm", "--defined-only", f"{sys.argv[1]}.program.{program}")) if len(p) == 3 and p[1] in "tTwW")
    return all, [a for a, _ in all]
def inside(program, v): all, starts = table(program); i = bisect.bisect_right(starts, v - 1) - 1; return all[i][1] if i >= 0 else "?"
def short(n): return n.removeprefix("blood$").removeprefix("ui_").rsplit("_" if n.startswith("ui_") else "$", 1)[0]
def chain(program, words): return tuple(n for n in (short(inside(program, w)) for w in words) if "std.rt" not in n and "__blood_drop" not in n)[:14]
places = collections.Counter()
for line in open(sys.argv[1]):
    p = line.split()
    places[(p[1], chain(p[4], [int(a, 16) for a in p[5:]]))] += 1
for (kind, calls), n in places.most_common(): print(f"{kind} from {n}\n    " + "\n    ".join(calls))
print(len(places), "places")
