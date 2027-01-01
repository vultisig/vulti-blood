#!/usr/bin/env python3
"""speed-table.py <folder> <Rust's name> <Blood's name>: the three runs of watch/Speed.swift on each core, side by side."""
import sys
from pathlib import Path
rows = {}
names = dict(zip(sys.argv[2:4], ("rust", "blood")))
for c in names:
    for i in "123":
        for l in (Path(sys.argv[1]) / f"{c}{i}.txt").read_text().splitlines():
            f = l.split("\t")
            if len(f) == 4: rows.setdefault(f[0], {}).setdefault(names[c], []).append(float(f[1]))
print("| Call | Rust, µs | Blood, µs | Blood / Rust |\n|---|--:|--:|--:|")
over = 0
for n, r in rows.items():
    a, b = sorted(r["rust"])[1], sorted(r["blood"])[1]; over += b > a
    print(f"| {n} | {a:.3f} | {b:.3f} | {b / a:.2f} |")
print(f"\n{over} over 1.00 (the median of three runs' medians)")
