#!/usr/bin/env python3
"""symbols.py      Every symbol that a screen of blood/ui_app names has a shape for Android, and one in the font of Linux and Windows.

The names are found as linux/ui_shell/symbols.py finds them when it makes the font; this needs no fontTools and so runs in the gate (push.sh). A symbol
without a shape is a dot on those systems, and their programs cannot be packed."""
import re, sys
from pathlib import Path

here = Path(__file__).resolve().parent; root = here.parents[1]
said = "\n".join(f.read_text() for f in here.rglob("*.blood") if not {"tests", "on_mac", ".blood"} & set(f.parts))
last = ("circle", "fill", "square", "raised", "viewfinder", "number", "extension", "size", "slash", "stars")
asked = set(re.findall(r'app\.look\.symbol\(mut v, "[^"]*", "([^"]+)"', said))
asked |= set(re.findall(r'(?:do_row|told_row|told_press)\((?:s, )?mut v, (?:"[^"]*", )?"([a-z0-9.]+)", ', said))
asked |= {w for w in re.findall(r'"([a-z0-9]+(?:\.[a-z0-9]+)+)"', said) if w.split(".")[-1] in last}
measured = set(re.findall(r'\("([a-z0-9.]+)", \[', (here / "screens/signs.blood").read_text()))
for f in (here / "screens").glob("*.blood"):
    if f.name != "signs.blood": asked |= measured & set(re.findall(r'"([a-z0-9.]+)"', f.read_text()))
for body in re.findall(r"(?ms)^fn \w+_symbol\([^\n]*?-> str \{(.*?)^\}", said): asked |= set(re.findall(r'=> "([a-z0-9.]+)"', body))
asked -= {"b", "end", "on", "tech"}   # keys of rows, not symbols
android = {f.stem.removeprefix("symbol_").replace("_", ".") for f in (root / "android/ui_shell/res/drawable").glob("symbol_*.xml")}
more = re.search(r"(?ms)^MORE = \{(.*?)^\}", (root / "linux/ui_shell/symbols.py").read_text())[1]
font = android | set(re.findall(r'(?:^\s*|, )"([a-z0-9.]+)": ', more, re.M))
bad = 0
for where, has in (("Android", android), ("the font of Linux and Windows", font)):
    for n in sorted(asked - has): bad += 1; print(f"{n}: no shape for {where}")
print(f"symbols: {len(asked)} asked for, {bad} without a shape")
sys.exit(1 if bad or len(asked) < 80 else 0)
