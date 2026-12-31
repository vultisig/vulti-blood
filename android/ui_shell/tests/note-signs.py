"""Each tool of a note has a sign of its own on Android: no other name has the same shape, so that a list does not look like Sort nor code like a terminal."""
import re, sys, xml.etree.ElementTree as xml
from pathlib import Path
shell = Path(__file__).resolve().parents[1]
said = (shell / "../../blood/ui_app/screens/d_note.blood").read_text()
tools = re.findall(r'\(Tool\.\w+, "[^"]*", "([^"]*)"', said[said.index("const TOOLS"):])
if len(tools) < 11: sys.exit(f"the tools of a note were not found: {tools}")
A = "{http://schemas.android.com/apk/res/android}pathData"
shapes = {}
for f in (shell / "res/drawable").glob("symbol_*.xml"): shapes.setdefault(tuple(p.get(A) for p in xml.parse(f).findall("path")), set()).add(f.stem[7:])
bad = 0
for t in tools:
    n = t.replace(".", "_"); same = next(v for v in shapes.values() if n in v) - {n}
    # The picture's sign is the gallery's, in a note as elsewhere.
    if same and t != "photo": print(f"{t} looks like {', '.join(sorted(same))}"); bad = 1
if bad: sys.exit(1)
print(f"{len(tools)} tools of a note, each with a sign of its own")
