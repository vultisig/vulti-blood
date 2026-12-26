#!/usr/bin/env python3
"""Holds the labels of every `VBMac.x(...)` in the App files against VbMac.swift.
Labels and their order only: no types. No stand-in for the compiler."""
import re, sys
from pathlib import Path
here = Path(__file__).resolve().parent
there = {n: re.findall(r"(\w+)`?: ", re.sub(r"\[\w+: \w+\]", "", p)) for n, p in re.findall(
    r"^    public static func (\w+)\(([^{]*?)\) throws", (here / "../Sources/VultiBlood/VbMac.swift").read_text(), re.M)}
bad = seen = 0
for f in sorted(here.glob("*.swift")):
    s = f.read_text()
    for m in re.finditer(r"VBMac\.([a-z]\w*)\(", s):
        depth, i, piece, labels = 1, m.end(), "", []
        while depth:
            c = s[i]; i += 1
            depth += (c in "([{") - (c in ")]}")
            if depth and not (c == "," and depth == 1): piece += c; continue
            if l := re.match(r"\s*(\w+):", piece): labels.append(l[1])
            elif piece.strip(): labels.append("?")
            piece = ""
        seen += 1
        if there.get(m[1]) != labels:
            bad += 1; print(f"{f.name}: {m[1]} {labels}, wants {there.get(m[1])}")
print(f"{seen} calls, {bad} differ")
sys.exit(bad != 0)
