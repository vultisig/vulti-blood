#!/usr/bin/env python3
"""The table of a run: tally.py WORK [WORK/turns.tsv from another machine ...]"""
import os, sys
rows, seen = {}, []
for w in sys.argv[1:]:
    for l in open(w if w.endswith(".tsv") else os.path.join(w, "turns.tsv")):
        at, prog, t, secs, n, cov, ft, kept, hit = l.rstrip("\n").split("\t")
        r = rows.setdefault((prog, t), [0, 0, 0, 0, 0, 0]); seen.append(at)
        r[0] += int(secs); r[1] += int(n); r[2] = max(r[2], int(cov or 0)); r[3] = max(r[3], int(ft or 0)); r[4] = max(r[4], int(kept)); r[5] += hit != ""
print(f"{min(seen)} to {max(seen)} UTC\n\n| Program | Target | Core hours | Inputs | A second | Edges | Features | Corpus | Stops |\n|---|---|--:|--:|--:|--:|--:|--:|--:|")
for (p, t), r in sorted(rows.items()): print(f"| {p} | {t} | {r[0] / 3600:.2f} | {r[1]:,} | {r[1] // max(r[0], 1):,} | {r[2]:,} | {r[3]:,} | {r[4]:,} | {r[5]} |")
s = [sum(r[i] for r in rows.values()) for i in range(6)]
print(f"| **all** | {len(rows)} | {s[0] / 3600:.2f} | {s[1]:,} | | | | | {s[5]} |")
