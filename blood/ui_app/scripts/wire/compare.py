#!/usr/bin/env python3
"""The messages of the Swift app beside this app's.

  compare.py <swift.txt> <blood.txt>

Each line has one message: `> {t='roster' devices={1=bytes 2017 ...} ...}`. For each kind of
message and each set of fields: which app sends it, and the kinds and lengths that differ. A
length may differ by a run (names, numbers in JSON): those are said, for a person to judge.
"""
import re, sys
from collections import defaultdict

def parse(s, i=0):
    if s[i] == "{":
        out = {}; i += 1
        while s[i] != "}":
            if s[i] == " ": i += 1; continue
            j = s.index("=", i); k = s[i:j]; out[k], i = parse(s, j + 1)
        return out, i + 1
    if s[i] == "'":
        j = i + 1
        while not (s[j] == "'" and (j + 1 == len(s) or s[j + 1] in " }")): j += 1
        return ("text", s[i + 1:j]), j + 1
    if s[i] == "[":
        j = s.index("]", i); return ("list", s[i:j + 1].replace(" ", "")), j + 1
    m = re.match(r"(bytes|text) (\d+)|(true|false)|(-?\d+)", s[i:])
    if not m: sys.exit(f"compare: cannot read: {s[i:i + 40]}")
    v = (m[1], int(m[2])) if m[1] else ("flag", m[3]) if m[3] else ("number", int(m[4]))
    return v, i + m.end()

def flat(m, at=""):
    for k, v in m.items():
        # A device's number is a place, not a name.
        name = f"{at}{'N' if k.isdigit() else k}"
        if isinstance(v, dict): yield (name + "{}", "object", len(v)); yield from flat(v, name + ".")
        else: yield (name, v[0], v[1])

def load(p):
    # t, inside a relay the inner one's -> the fields together -> field -> kind and values seen
    out = defaultdict(lambda: defaultdict(lambda: defaultdict(set)))
    for line in open(p, encoding="utf-8"):
        i = line.find("> {")
        if i < 0: continue
        m, _ = parse(line.rstrip("\n"), i + 2)
        t = m.get("t", ("", "?"))[1]
        if isinstance(m.get("m"), dict): t += "/" + m["m"].get("t", ("", "?"))[1]
        f = list(flat(m)); key = tuple(sorted({x[0] for x in f}))
        for name, kind, v in f: out[t][key][name].add((kind, v if kind in ("bytes", "text", "object") else None))
    return out

swift, blood = load(sys.argv[1]), load(sys.argv[2])
wrong = 0
for t in sorted(set(swift) | set(blood)):
    s, b = swift.get(t, {}), blood.get(t, {})
    if not s or not b:
        print(f"{t}: only {'Swift' if s else 'Blood'} sent it in these runs"); continue
    for key in sorted(set(b) - set(s)):
        near = min(s, key=lambda k: len(set(k) ^ set(key)))
        wrong += 1
        print(f"{t}: Blood's fields are none of Swift's: more {sorted(set(key) - set(near))}, missing {sorted(set(near) - set(key))}")
    for key in sorted(set(s) - set(b)): print(f"{t}: Swift alone also sent it with {sorted(key)}")
    for key in sorted(set(s) & set(b)):
        for name in key:
            x, y = s[key][name], b[key][name]
            if {k for k, _ in x} != {k for k, _ in y}: wrong += 1; print(f"{t}: {name} is {sorted({k for k, _ in x})} in Swift, {sorted({k for k, _ in y})} in Blood")
            elif x != y and not x & y: print(f"{t}: {name}: other lengths, {sorted(x, key=str)[:4]} in Swift, {sorted(y, key=str)[:4]} in Blood")
print(f"{len(set(swift) & set(blood))} kinds of message on both sides, {wrong} wrong")
sys.exit(1 if wrong else 0)
