#!/usr/bin/env python3
"""help-check.py <clone of vultisig/vulti at 3f6bfc16> [another help.json, as the site has it now]

The Help is the released site's file; core/help.blood says in OURS what stands otherwise in the Blood apps. Fails when a line of OURS is not in the file once,
or when the file, so changed, still speaks of the switch "On trial", which these apps do not have."""
import json, re, sys
from pathlib import Path

src = (Path(__file__).resolve().parent / "core/help.blood").read_text(encoding="utf-8")
table = re.search(r"pub const OURS: \[\(str, str\); (\d+)\] = \[\n(.*?)\n\]", src, re.S)
S = r'"((?:[^"\\]|\\.)*)"'
ours = [(json.loads(f'"{a}"'), json.loads(f'"{b}"')) for a, b in re.findall(rf"\({S}, {S}\)", table[2])]
assert len(ours) == int(table[1]) > 0, "OURS could not be read"


def texts(v):
    if isinstance(v, str): yield v
    elif v is not None and not isinstance(v, (int, float)):
        for x in v.values() if isinstance(v, dict) else v: yield from texts(x)


bad = 0
for f in [Path(sys.argv[1]) / "site/help.json", *map(Path, sys.argv[2:])]:
    all_ = list(texts(json.loads(f.read_text(encoding="utf-8"))))
    for a, _ in ours:
        n = sum(t.count(a) for t in all_)
        if n != 1: bad += 1; print(f"{f}: {n} times, not once: {a!r}")
    for t in all_:
        for a, b in ours: t = t.replace(a, b)
        if re.search("on trial", t, re.I): bad += 1; print(f"{f}: still says it: {t[:160]!r}")
print(f"help: {len(ours)} texts of ours, {bad} out of step")
sys.exit(bad > 0)
