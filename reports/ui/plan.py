#!/usr/bin/env python3
"""Moves rows of screens-plan.md and counts again.

  plan.py 49=built 127=part:"no dragging out" 19=not:"A, on the shell's camera view" 16=never:"Needs a watch."
"""
import re, sys
from pathlib import Path

f = Path(__file__).with_name("screens-plan.md"); t = f.read_text()
ALL = range(1, 222)
HEADS = {"x": "Not to be built here", "n": "Not begun, and", "p": "In part, and", "b": "Built"}
SIGN = {"b": "b", "p": "p", "n": "–", "x": "x"}


def group(n):
    return "A" if n <= 71 or 125 <= n <= 142 else "B" if 72 <= n <= 114 or 208 <= n <= 212 else "C" if 115 <= n <= 174 else "D"


def part(k):
    a = t.index("\n## " + HEADS[k]); b = t.find("\n## ", a + 3)
    return a, b if b > 0 else len(t)


name, state, more = {}, {}, {}
for k in "xnpb":
    a, b = part(k)
    for m in re.finditer(r"^- \*\*(\d+)\*\* (.*)$" if k == "x" else r"^\| (\d+) \| (.*) \|$", t[a:b], re.M):
        n = int(m[1])
        assert n not in state, f"row {n} is there twice"
        state[n] = k
        if k == "x": name[n], _, more[n] = m[2].partition(". ")
        else:
            c = m[2].split(" | ")
            name[n], more[n] = (c[0], c[1]) if k == "n" else (c[1], c[2] if k == "p" else "")
assert sorted(state) == list(ALL), set(ALL) - set(state)
for a in sys.argv[1:]:
    n, _, w = a.partition("="); w, _, why = w.partition(":")
    state[int(n)], more[int(n)] = {"built": "b", "part": "p", "not": "n", "never": "x"}[w], why


def put(k, lines):
    global t
    a, b = part(k); s = t[a:b]
    keep = [l for l in s.split("\n") if not re.match(r"^\| \d+ \||^- \*\*\d+\*\* ", l)]
    at = next((i + 1 for i, l in enumerate(keep) if l.startswith("|---")), 3)
    t = t[:a] + "\n".join(keep[:at] + lines + keep[at:]) + t[b:]


of = lambda k: [n for n in ALL if state[n] == k]
put("x", [f"- **{n}** {name[n]}. {more[n]}" for n in of("x")])
put("n", [f"| {n} | {name[n]} | {more[n]} |" for n in of("n")])
put("p", [f"| {n} | {group(n)} | {name[n]} | {more[n]} |" for n in of("p")])
put("b", [f"| {n} | {group(n)} | {name[n]} |" for n in of("b")])
count = lambda rows: [sum(1 for n in rows if state[n] == k) for k in "bpnx"]
for g in "ABCD":
    q = count([n for n in ALL if group(n) == g])
    t, m = re.subn(rf"^(\| {g}: [^|]*\|) .*$", rf"\1 {' | '.join(map(str, q))} | {sum(q)} |", t, flags=re.M)
    assert m == 1, g
q = count(ALL)
t = re.sub(r"\| \*\*All\*\* \| .*", "| **All** | " + " | ".join(f"**{x}**" for x in q) + " | **221** |", t)
t = re.sub(r"\*\*Of (the )?221 (features|rows) .*?not begun", lambda m: f"**Of {m[1] or ''}221 {m[2]} {q[0]} are built, {q[1]} in part, {q[2]} not begun", t, count=1)


def section(m):
    rows = [int(x) for x in re.findall(r"(\d+) [bp–x]", m[2])]
    return f"| {m[1]} | {' | '.join(map(str, count(rows)))} | {', '.join(f'{n} {SIGN[state[n]]}' for n in rows)} |"


t = re.sub(r"^\| ([^|]+) \| \d+ \| \d+ \| \d+ \| \d+ \| ((?:\d+ [bp–x](?:, )?)+) \|$", section, t, flags=re.M)
f.write_text(t)
print(dict(zip(("built", "in part", "not begun", "not here"), q)))
