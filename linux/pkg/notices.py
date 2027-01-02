#!/usr/bin/env python3
"""notices.py WGPU_NATIVE_SOURCE > files/copyright        whose work is in the package, with the licences' own words

This repository's licence, and those of libwgpu_native.so and the crates in it, as `cargo metadata` names them for Linux. Each text is printed once."""
import json, subprocess as sp, sys
from pathlib import Path
src = Path(sys.argv[1]); root = Path(__file__).resolve().parents[2]
m = json.loads(sp.run(["cargo", "metadata", "--format-version", "1", "--locked", "--offline", "--filter-platform", "x86_64-unknown-linux-gnu", "--features", "vulkan,wgsl"], cwd=src, capture_output=True, text=True).stdout
    or sp.run(["cargo", "metadata", "--format-version", "1", "--offline", "--filter-platform", "x86_64-unknown-linux-gnu"], cwd=src, capture_output=True, text=True, check=True).stdout)
by = {p["id"]: p for p in m["packages"]}; nodes = {n["id"]: n for n in m["resolve"]["nodes"]}
root_id = next(p["id"] for p in m["packages"] if p["name"] == "wgpu-native"); got, todo = set(), [root_id]
while todo:   # What is linked: no build-time and no test crate.
    i = todo.pop()
    if i in got: continue
    got.add(i); todo += [d["pkg"] for d in nodes[i]["deps"] if any(k["kind"] is None for k in d["dep_kinds"])]
texts = {}
print("Vulti Blood. No outside cryptographer has reviewed it. Copyright: its authors (https://github.com/vultisig/vulti-blood). Apache License 2.0, below.\n")
print("The program is written in Blood (https://github.com/anomalyco/blood) and has parts of its library and its toolkit in it: see THIRD-PARTY-NOTICES.md there.\n")
print("libwgpu_native.so, built from https://github.com/gfx-rs/wgpu-native, and the crates in it:\n")
for p in sorted((by[i] for i in got), key=lambda p: p["name"]):
    print(f"  {p['name']} {p['version']}: {p['license'] or 'see its files'}")
    for f in sorted(Path(p["manifest_path"]).parent.glob("*")):
        if f.is_file() and any(w in f.name.upper() for w in ("LICENSE", "LICENCE", "COPYING", "NOTICE")):
            t = f.read_text(errors="replace").strip(); key = " ".join(t.split()); texts.setdefault(key, (t, []))[1].append(f"{p['name']} {f.name}")
own = (root / "LICENSE").read_text().strip(); texts.setdefault(" ".join(own.split()), (own, []))[1].insert(0, "Vulti Blood LICENSE")
for t, who in texts.values(): print("\n" + "-" * 80 + "\n" + ", ".join(who) + "\n\n" + t)
