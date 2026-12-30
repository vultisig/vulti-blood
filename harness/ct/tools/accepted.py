#!/usr/bin/env python3
"""The comparison of check.sh: the places taint.py found in each build against
the accepted ones. A line of the accepted list: branch or address, function,
and in how many places in the four builds. The number must be the same, not
only no higher: changed code may lose places and gain a leak (seen with a
branch on a kept half-byte put into ML-DSA's `eta_block`: 3 places for 10).
    python3 -I harness/ct/tools/accepted.py <list> <work>/<port> [--accept]"""
import collections, os, re, sys
path, work = sys.argv[1:3]
BUILDS = ["default", "x86-64", "clang", "clang-x86-64"]
found = collections.defaultdict(lambda: [0] * 4)
for i, b in enumerate(BUILDS):
    text = open(f"{work}-{b}/taint.txt").read()
    places = set(re.findall(r"^  blood: (branch|address) (\S+)\+(0x[0-9a-f]+) ", text[text.index("\nDistinct"):], re.M))
    for kind, fn, _ in places: found[kind, fn][i] += 1
if "--accept" in sys.argv:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    note = [l for l in open(path) if l.startswith("#")] if os.path.exists(path) else []
    open(path, "w").write("".join(note) + "".join(f"{k} {f} {' '.join(map(str, n))}\n" for (k, f), n in sorted(found.items())))
    sys.exit(print("written:", path))
have = {tuple(l.split()[:2]): list(map(int, l.split()[2:])) for l in open(path) if l.strip() and l[0] != "#"}
bad = 0
for key in sorted({*found, *have}):
    for b, x, y in zip(BUILDS, found.get(key, [0] * 4), have.get(key, [0] * 4)):
        if x != y:
            bad = 1
            print(f"NOT ACCEPTED: {' '.join(key)}, {b} build: {x} places, {y} accepted")
print("FAILED" if bad else f"ok: {len(found)} functions, {sum(map(sum, found.values()))} places in four builds, all accepted")
sys.exit(bad)
