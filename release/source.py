#!/usr/bin/env python3
"""release/source.py WORKSPACE    a quick look for blood/ui_app/push.sh: whether a text of a RELEASE workspace (VB_KIND=release) holds what a release build
may not (release/forbidden.tsv). A second, where release/gate.sh, which builds it and is the word on it, takes minutes and runs after the push.
Only the app's own Blood sources, the texts in quotes, without comments and tests. What it finds is in the file; whether it is in the program too the gate says."""
import re, sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
import check
ws = Path(sys.argv[1])
if (ws / "kind").read_text().strip() != "release": sys.exit(f"source: {ws} is no release workspace")
# The stand-in program of other systems and its package: the tests' driver itself, which no platform's program is made of (release/gate.sh).
DRIVER = {"main.blood", "package.blood", "walk.blood"}
# In the sources and in no release program, as the gate has shown (0 of its marks): layers and a usage text that only the tests' driver names. Another is told.
KNOWN = {("app/core/net_identity.blood", "org.vulti.blood.test"), ("app/core/real_app.blood", "Vulti Blood Screens"),
         ("app/core/real_app.blood", "walk FOLDER"), ("app/core/way_out.blood", "_vbuitest._tcp"),
         ("app/core/link.blood", "iroh may go directly"), ("app/core/link.blood", "all ways at once")}
bad, seen = [], 0
for f in sorted((ws / "app").rglob("*.blood")):
    if "tests" in f.parts or f.name.endswith("_tests.blood") or (f.parent == ws / "app" and f.name in DRIVER): continue
    seen += 1
    for n, line in enumerate(f.read_text(errors="replace").splitlines(), 1):
        if line.lstrip().startswith("//"): continue
        for x in re.findall(r'"((?:[^"\\]|\\.)*)"', line):
            for needle, what, forms, only in check.needles("gate"):
                if forms[0] in x.encode() and (str(f.relative_to(ws)), needle) not in KNOWN: bad.append(f"{f.relative_to(ws)}:{n}: {needle!r} ({what})")
if seen < 100: sys.exit(f"source: only {seen} sources in {ws}: not the app")
print("\n".join(bad + [f"source: {seen} sources, {len(bad)} texts that a release build may not hold"]))
sys.exit(1 if bad else 0)
