#!/usr/bin/env python3
"""The longest run of each form, and how many places, per look, of result files."""
import re, sys
for path in sys.argv[1:]:
    print("##", path.split("/")[-1])
    title, best = None, {}
    def flush():
        if title:
            print(f"  {title}: " + ("; ".join(f"{n} {m}/{k}" for n, (m, k) in best.items()) or "nothing"))
    for line in open(path):
        if m := re.match(r"(\S+: .*) \(\d+ keys", line):
            flush(); title, best = m[1], {}
        elif m := re.match(r"    (.*): bytes .*\((\d+) long\), (\d+) below", line):
            a, b = best.get(m[1], (0, 0)); best[m[1]] = (max(a, int(m[2])), b + 1)
    flush()
