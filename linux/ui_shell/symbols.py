#!/usr/bin/env python3
"""symbols.py ANDROID_DRAWABLES OUT.otf      the screens' symbols as a font, for the toolkit's Linux host.

The screens name Apple's symbols. The shapes are those that android/ui_shell/symbols.py made from today's app's own icons. Each glyph is NAMED as its symbol
("lock.fill"), and that is how the host finds it; its code, from U+E000 on, means nothing. Needs fonttools 4.61.1 and skia-pathops 0.9.0."""
import re, sys
from pathlib import Path
import xml.etree.ElementTree as ET
from fontTools.fontBuilder import FontBuilder
from fontTools.misc.transform import Transform
from fontTools.pens.boundsPen import BoundsPen
from fontTools.pens.t2CharStringPen import T2CharStringPen
from fontTools.pens.transformPen import TransformPen
from fontTools.svgLib.path import parse_path
import pathops

A = "{http://schemas.android.com/apk/res/android}"
# Where a name with dots cannot be told from its file (symbol_lock_fill): the names that the screens use say it.
src, out = Path(sys.argv[1]), Path(sys.argv[2])
EM = 1000
# A symbol of size p stands about 1.2 p high beside text of that size, and the icons keep a twelfth of their square free on each side.
SCALE = EM * 1.2 / 20

glyphs, advance, names = {}, {}, [".notdef"]
def empty(): return T2CharStringPen(EM, None).getCharString()
glyphs[".notdef"] = empty(); advance[".notdef"] = (EM, 0)
for f in sorted(src.glob("symbol_*.xml")):
    name = f.stem.removeprefix("symbol_").replace("_", ".")
    root = ET.parse(f).getroot(); side = float(root.get(A + "viewportWidth"))
    k = SCALE * 24 / side
    # The square's middle lies in the middle of the em, which the font calls the height of its capitals.
    t = Transform(k, 0, 0, -k, EM / 2 - k * side / 2, EM / 2 + k * side / 2)
    whole = pathops.Path()
    for p in root.iter("path"):
        one = pathops.Path(fillType=pathops.FillType.EVEN_ODD); parse_path(p.get(A + "pathData"), TransformPen(one.getPen(), t)); 
        whole = pathops.op(whole, one, pathops.PathOp.UNION, fix_winding=True)
    whole.simplify(fix_winding=True, keep_starting_points=False)
    b = BoundsPen(None); whole.draw(b)
    if b.bounds is None: sys.exit(f"{name}: nothing in it")
    pen = T2CharStringPen(EM, None); whole.draw(pen); glyphs[name] = pen.getCharString(); advance[name] = (EM, int(b.bounds[0])); names.append(name)
fb = FontBuilder(EM, isTTF=False)
fb.setupGlyphOrder(names); fb.setupCharacterMap({0xE000 + i: n for i, n in enumerate(names[1:])})
fb.setupCFF("VultiSymbols", {"FullName": "Vulti Symbols"}, glyphs, {}); fb.setupHorizontalMetrics(advance)
fb.setupHorizontalHeader(ascent=EM, descent=0); fb.setupNameTable({"familyName": "Vulti Symbols", "styleName": "Regular"})
fb.setupOS2(sTypoAscender=EM, sTypoDescender=0, usWinAscent=EM, usWinDescent=0, sCapHeight=EM, version=4)
fb.setupPost(); fb.setupHead(unitsPerEm=EM, created=0, modified=0); fb.font.recalcTimestamp = False; fb.save(out)
print(len(names) - 1, "symbols,", out.stat().st_size, "bytes")
