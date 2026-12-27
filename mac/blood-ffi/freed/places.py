#!/usr/bin/env python3
"""Names the places that freed.c found: freed.py <file>. The stack holds addresses of calls long over; one counts where the call before it
goes to the function that the last one is in. A `~` stands before a name that is only likely (the function between left by a jump)."""
import bisect, collections, struct, subprocess, sys
import os
if not os.path.exists(sys.argv[1]): print("0 places"); sys.exit()
program = sys.argv[1] + ".program"
raw = open(program, "rb").read()
run = lambda *a: subprocess.run(a, capture_output=True, text=True).stdout.splitlines()
table = sorted((int(p[0], 16), p[2]) for p in (l.split(" ", 2) for l in run("nm", "--defined-only", program)) if len(p) == 3 and p[1] in "tTwW")
starts = [a for a, _ in table]
loads = [(int(p[1], 16), int(p[2], 16), int(p[4], 16)) for p in (l.split() for l in run("readelf", "-lW", program)) if p and p[0] == "LOAD"]
def at(v):
    for off, va, size in loads:
        if va <= v < va + size: return off + v - va
def inside(v): i = bisect.bisect_right(starts, v - 1) - 1; return table[i] if i >= 0 else (0, "?")
def target(v):
    o = at(v - 5)
    return v + struct.unpack_from("<i", raw, o + 1)[0] if o is not None and raw[o] == 0xE8 else None
def short(n): return n.removeprefix("blood$").removeprefix("ui_").rsplit("_" if n.startswith("ui_") else "$", 1)[0]
def chain(words):
    out, k = [], 0
    if not words: return ()
    f = inside(words[0]); out.append(f[1])
    while k + 1 < len(words) and len(out) < 40:
        real = next((j for j in range(k + 1, len(words)) if target(words[j]) == f[0]), None)
        if real is None:
            real = next((j for j in range(k + 1, len(words)) if target(words[j]) is not None and inside(words[j])[0] != f[0]), None)
            if real is None: break
            f = inside(words[real]); out.append("~" + f[1])
        else: f = inside(words[real]); out.append(f[1])
        k = real
    return tuple(("~" if n[0] == "~" else "") + short(n.lstrip("~")) for n in out if "std.rt" not in n and "__blood_drop" not in n)[:9]
places = collections.defaultdict(set)
for line in open(sys.argv[1]):
    p = line.split()
    places[chain([int(a, 16) for a in p[4:]])].add(p[1])
for calls, what in sorted(places.items(), key=lambda x: x[0]): print(" < ".join(calls[:6]), "|", " ".join(sorted(what))[:160])
print(len(places), "places")
