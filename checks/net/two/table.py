#!/usr/bin/env python3
"""table.py results.jsonl...      far.py's results as the tables of reports/net/traveller.md: all rounds of a build and a way together.
Middle / worst in seconds, and how many came where that is not all. The traveller: the longest that a login saved in that step took, the worst of the rounds."""
import json, statistics, sys
R = [json.loads(l) for f in sys.argv[1:] for l in open(f)]
# At rest only what was measured with the apps' folders in memory, where there is such a row: the rented machines' disks stand still for a second now and then.
new = {(r["place"], r["public"], r["build"], r["way"], r["what"]) for r in R if r.get("disk")}
R = [r for r in R if r.get("disk") or (r["place"], r["public"], r["build"], r["way"], r["what"]) not in new]
WAYS = {"t": "tailcat", "tr": "tailcat, relay alone", "i": "iroh", "ti": "both"}; order = lambda v: list(dict.fromkeys(v))
s = lambda ms: f"{ms / 1000:.2f}" if ms < 10000 else f"{ms / 1000:.1f}"
def cell(rows, worst=False):
    v = [x for r in rows for x in r["all"]]; g = [x for x in v if x is not None]
    if not v: return "–"
    if not g: return f"**0 of {len(v)}**"
    return (s(max(g)) if worst else f"{s(statistics.median(g))} / {s(max(g))}") + ("" if len(g) == len(v) else f", **{len(g)} of {len(v)}**")
for place in order((r["place"], r["public"]) for r in R):
    P = [r for r in R if (r["place"], r["public"]) == place]; cols = [(w, b) for w in WAYS for b in order(r["build"] for r in P) if any(r["way"] == w and r["build"] == b for r in P)]
    for far in (False, True):
        W = [w for w in order(r["what"] for r in P) if w.startswith(("traveller", "away")) == far]
        if not W: continue
        print(f"\n{place[0]}{', public relays' if place[1] else ''}{': the longest silence' if far else ': middle / worst'}, s\n\n| | " + " | ".join(f"{WAYS[w]} {b.removeprefix('ui-')}" for w, b in cols) + " |\n|---|" + "---|" * len(cols))
        for w in W: print(f"| {w} | " + " | ".join(cell([r for r in P if r["what"] == w and (r["way"], r["build"]) == c], far) for c in cols) + " |")
    T = [r for r in P if "lost" in r]
    if T: print(f"\nLost: {sum({(r['at'][:13], r['way'], r['build'], r['round'], r['what'].split(',')[0]): r['lost'] for r in T}.values())}. Exact on both in every travel: {all(all(r['exact']) for r in T)}. Travels: {sum(r['what'] in ('traveller, at home', 'away, at home') for r in T)}.")
