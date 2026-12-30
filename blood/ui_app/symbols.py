#!/usr/bin/env python3
"""symbols.py      Every symbol that a screen of blood/ui_app names has a shape for Android, and one in the font of Linux and Windows.

The names are found as linux/ui_shell/symbols.py finds them when it makes the font; this needs no fontTools and so runs in the gate (push.sh). A symbol
without a shape is a dot on those systems, and their programs cannot be packed.
And: a secret's box (`SecretEditorSpec`) gives every letter the width of "0", so its face has one width, or the letters lie over each other."""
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
boxes = re.findall(r"SecretEditorSpec \{[^\n]*?font: ([^\n]*?\))", said); faces = [b for b in boxes if "FACE_MONO" not in b and "BODY, face)" not in b]
# `face` in entry.blood: what a secret has.
if not re.search(r"let face = if hidden[^\n]*\{ ui\.FACE_MONO \}", said): faces.append("entry.blood's `face`")
for b in faces: bad += 1; print(f"a secret's box with a face of many widths: {b}")
if len(boxes) != said.count("SecretEditorSpec {"): bad += 1; print("a secret's box names no face")
print(f"symbols: {len(asked)} asked for, {bad} without a shape or a face")
sys.exit(1 if bad or len(asked) < 80 else 0)
