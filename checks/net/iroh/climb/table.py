#!/usr/bin/env python3
"""table.py FILE ... [CASE] BASE      the lines of ends.py as a table: median/worst of each value for each pair, and in brackets the median over BASE's (a pair, as rust:rust)."""
import json, sys
from statistics import median
*files, base = sys.argv[1:]; case = files.pop() if len(files) > 1 and "." not in files[-1] and "/" not in files[-1] else None; rows, pairs = {}, []
for f in files:
    for l in open(f):
        try: v = json.loads(l)
        except ValueError: continue
        if case and v.get("case") != case: continue
        p, w = v["pair"], v["what"]; pairs += [p] * (p not in pairs)
        if w == "link": put = {"start to linked": v["start"], "dial": v["dial"], "first answer": v["first"]} if v["ok"] else {}; bad = ("link", v["ok"])
        elif w in ("asks", "down", "up"): put = {f"{w} {v['bytes']}": v["ms"]} if v["ok"] else {}; bad = (f"{w} {v['bytes']}", v["ok"])
        elif w == "steady": put = {k: v[k] for k in ("MBs", "worst_second", "cpu_ms_per_MB_down", "cpu_ms_per_MB_up", "MB_mem_down", "MB_mem_up", "wire_per_byte")}; bad = None
        elif w == "pulse": put = {"longest silence, s": v["longest_s"], "links it took": v["links"], "ask": v["median"] or 0}; bad = None
        elif w == "drop": put = {"drop median": v["median"], "drop worst": v["worst"], "drop good of %d" % v["of"]: v["good"]}; bad = None
        else: put, bad = {}, (w, not w.startswith("ended"))
        if bad and not bad[1]: rows.setdefault("FAILED " + bad[0], {}).setdefault(p, []).append(1)
        for k, x in put.items(): rows.setdefault(k, {}).setdefault(p, []).append(x)
print("| |" + "|".join(pairs) + "|\n|---|" + "---|" * len(pairs))
for k, r in rows.items():
    out = []; b = median(r[base]) if base in r else 0
    for p in pairs:
        v = r.get(p)
        if not v: out.append(""); continue
        if k.startswith("FAILED"): out.append(str(len(v))); continue
        worst = min(v) if k in ("MBs", "worst_second") or "good" in k else max(v); out.append(f"{median(v):.4g} / {worst:.4g}" + (f" ({median(v) / b:.2f})" if b else ""))
    print(f"|{k}|" + "|".join(out) + "|")
