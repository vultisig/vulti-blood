#!/usr/bin/env python3
"""only.py <folder>: the Mac library's Blood files with the watch's exports alone, for build.sh --with <folder>.

A library of the calls that the watch app makes and of nothing else: to see how little of Blood's runtime a watch needs (reports/watch/arm64-32.md).
build.sh ends with an error after it has made the library, since the C header still has every function."""
import re, sys
from pathlib import Path
root = Path(__file__).resolve().parents[2]; to = Path(sys.argv[1]); to.mkdir(parents=True, exist_ok=True)
keep = set(re.search(r'^    calls="(.*?)"', (root / "checks/watch/run.sh").read_text(), re.S | re.M)[1].split()) | {"interface_version"}
kept = set()
for f in (root / "mac/blood-ffi").glob("*.blood"):
    parts = re.split(r'^@export\("vb_mac_([a-z0-9_]+)"\)\n', f.read_text(), flags=re.M); out = parts[0]
    for name, p in zip(parts[1::2], parts[2::2]):
        first = p.split("\n", 1)[0]; end = len(first) + 1 if first.endswith("}") else p.index("\n}\n") + 3
        if name in keep: out += f'@export("vb_mac_{name}")\n' + p; kept.add(name)
        else: out += p[end:]
    # A comment above a function that is gone belongs to nothing.
    (to / f.name).write_text(re.sub(r"^///", "//", out, flags=re.M))
if kept != keep: sys.exit(f"only: not there: {keep - kept}")
print(f"only: {len(kept)} exports")
