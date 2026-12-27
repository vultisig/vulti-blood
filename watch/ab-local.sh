#!/bin/sh
# Two programs built from watch/Speed.swift (by speed.sh or speed-local.sh), run by turns N times in a booted watch
# simulator; each row's median over the N runs' medians and its least (the truer one under load), and B over A. For one change at a time, under load.
#   watch/ab-local.sh <UDID> <program A> <program B> [N=5] [scratch folder]
set -eu
u=$1 a=$2 b=$3 n=${4:-5} o=${5:-$(dirname "$3")/ab}; mkdir -p "$o"
i=1; while [ $i -le "$n" ]; do
    nice -n 15 xcrun simctl spawn "$u" "$a" > "$o/a$i.txt"; nice -n 15 xcrun simctl spawn "$u" "$b" > "$o/b$i.txt"
    grep -q '^done$' "$o/a$i.txt" && grep -q '^done$' "$o/b$i.txt" || { echo "ab: run $i did not end with done"; exit 1; }
    i=$((i + 1)); done
python3 - "$o" "$n" <<'PY'
import sys, statistics
from pathlib import Path
o, n = Path(sys.argv[1]), int(sys.argv[2]); rows = {}
for c in "ab":
    for i in range(1, n + 1):
        for l in (o / f"{c}{i}.txt").read_text().splitlines():
            f = l.split("\t")
            if len(f) == 4: rows.setdefault(f[0], {}).setdefault(c, []).append(float(f[1]))
print("| Call | A, µs | B, µs | B / A | A least | B least | B / A, least | A most | B most |\n|---|--:|--:|--:|--:|--:|--:|--:|--:|")
for k, r in rows.items():
    a, b = statistics.median(r["a"]), statistics.median(r["b"])
    print(f"| {k} | {a:.2f} | {b:.2f} | {b / a:.2f} | {min(r['a']):.2f} | {min(r['b']):.2f} | {min(r['b']) / min(r['a']):.2f} | {max(r['a']):.2f} | {max(r['b']):.2f} |")
PY
