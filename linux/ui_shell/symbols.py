#!/usr/bin/env python3
"""symbols.py ANDROID_DRAWABLES OUT.otf      the screens' symbols as a font, for the toolkit's Linux host.
   symbols.py ANDROID_DRAWABLES FONT.otf --check linux|windows   verify a staged font using only fontTools.

The screens name Apple's symbols. The shapes are those that android/ui_shell/symbols.py made from today's app's own icons. Each glyph is NAMED as its symbol
("lock.fill"), and that is how the host finds it; its code, from U+E000 on, means nothing. Needs fonttools 4.61.1 and skia-pathops 0.9.0."""
import re, sys
from pathlib import Path
import xml.etree.ElementTree as ET

A = "{http://schemas.android.com/apk/res/android}"
# Where a name with dots cannot be told from its file (symbol_lock_fill): the names that the screens use say it.
src, out = Path(sys.argv[1]), Path(sys.argv[2])
EM = 1000

# Not among those: drawn here, on a grid of 24. A second path in a shape is cut out of it (even-odd).
def box(x, y, w, h): return f"M{x},{y}h{w}v{h}h{-w}z"
def ring(x, y, r): return f"M{x - r},{y}a{r},{r} 0 1,0 {2 * r},0a{r},{r} 0 1,0 {-2 * r},0z"
CORNERS = "M3,3h6v2H5v4H3zM15,3h6v6h-2V5h-4zM3,15h2v4h4v2H3zM19,15h2v6h-6v-2h4z"
LINES = "".join(box(9, y, 12, 2) for y in (5, 11, 17))
ONE, TWO = "M11,8.5h2.2v7.5h-1.8V10.4L9.8,11V9.4z", "M9,16v-1.4l3.4,-3.2c0.5,-0.5 0.7,-0.8 0.7,-1.2 0,-0.5 -0.4,-0.8 -1,-0.8 -0.7,0 -1.1,0.4 -1.2,1.1H9.1c0.1,-1.6 1.3,-2.6 3,-2.6 1.7,0 2.9,0.9 2.9,2.3 0,0.8 -0.4,1.5 -1.3,2.3l-1.9,1.8H15V16z"
MORE = {
    "keyboard": box(2, 5, 20, 14) + "".join(box(x, y, 2, 2) for x in (5, 8, 11, 14, 17) for y in (8, 11)) + box(8, 15, 8, 2),
    "hand.raised": "M8,13V5.5a1.2,1.2 0 0,1 2.4,0V11h0.8V3.7a1.2,1.2 0 0,1 2.4,0V11h0.8V4.7a1.2,1.2 0 0,1 2.4,0V12h0.8V7.2a1.2,1.2 0 0,1 2.4,0V15c0,4 -2.6,7 -6.4,7 -2.7,0 -4.3,-1.2 -5.6,-3.6L4.2,13.6c-0.7,-1.4 1,-2.6 2.1,-1.5z",
    "key.viewfinder": CORNERS + ring(9, 12, 3) + ring(9, 12, 1) + "M11.8,11h6.2v4h-2v-2h-1.2v1.6h-1.8V13h-1.2z",
    "list.number": LINES + "M4.4,4h1.6v4.5H4.7V5.4H3.6V4.6zM3.4,14v-0.9l1.9,-1.8H3.5v-1h3.2v0.9l-1.8,1.8h1.9v1zM3.5,16.2h3.2v0.9l-1,1.1c0.7,0.1 1.1,0.6 1.1,1.2 0,0.9 -0.7,1.4 -1.7,1.4 -0.9,0 -1.6,-0.4 -1.7,-1.3h1.2c0.1,0.3 0.2,0.4 0.5,0.4 0.3,0 0.5,-0.2 0.5,-0.5 0,-0.3 -0.2,-0.5 -0.7,-0.5h-0.4v-0.7l0.8,-1H3.5z",
    "puzzlepiece.extension": "M10,4a2.2,2.2 0 0,1 4.4,0v1H18a1.5,1.5 0 0,1 1.5,1.5V10h1a2.2,2.2 0 0,1 0,4.4h-1V19a1.5,1.5 0 0,1 -1.5,1.5h-3.6v-1a2.2,2.2 0 0,0 -4.4,0v1H6A1.5,1.5 0 0,1 4.5,19v-4.6h1a2.2,2.2 0 0,0 0,-4.4h-1V6.5A1.5,1.5 0 0,1 6,5h4z",
    "square.text.square": box(3, 3, 18, 18) + box(5, 5, 14, 14) + box(7, 8, 10, 1.6) + box(7, 11.2, 10, 1.6) + box(7, 14.4, 6, 1.6),
    "textformat.size": "M9,5h12v3h-4.5v12h-3V8H9zM3,10h8v2.6H8.3V20H5.7v-7.4H3z",
    # The system asks for a password here as often as for a finger.
    "touchid": "M12,1L3,5v6c0,5.55 3.84,10.74 9,12 5.16,-1.26 9,-6.45 9,-12V5l-9,-4zM10,17l-4,-4 1.41,-1.41L10,14.17l6.59,-6.59L18,9l-8,8z",
    # The kinds button. Without it the name takes the shape of Sort, which stands beside it.
    "line.3.horizontal.decrease.circle": "M10,18h4v-2h-4v2zM3,6v2h18V6H3zM6,13h12v-2H6v2z",
    "1.circle": ring(12, 12, 10) + ring(12, 12, 8.2) + ONE, "2.circle": ring(12, 12, 10) + ring(12, 12, 8.2) + TWO,
}


def symbol_name(path):
    return path.stem.removeprefix("symbol_").replace("_", ".")


if len(sys.argv) == 5 and sys.argv[3] == "--check":
    try:
        from symbol_check import check
    except ModuleNotFoundError as error:
        sys.exit(f"symbol check needs fontTools and symbol_check.py: {error}")

    required = {symbol_name(f) for f in src.glob("symbol_*.xml")}
    if not required:
        sys.exit("missing Android symbol catalog")
    try:
        check(out, sys.argv[4], required | MORE.keys())
    except Exception as error:
        sys.exit(f"invalid {sys.argv[4]} symbols.otf: {error or type(error).__name__}")
    sys.exit(0)


from fontTools.fontBuilder import FontBuilder
from fontTools.misc.transform import Transform
from fontTools.pens.boundsPen import BoundsPen
from fontTools.pens.t2CharStringPen import T2CharStringPen
from fontTools.pens.transformPen import TransformPen
from fontTools.svgLib.path import parse_path
import pathops

glyphs, advance, names = {}, {}, [".notdef"]
def empty(): return T2CharStringPen(EM, None).getCharString()
glyphs[".notdef"] = empty(); advance[".notdef"] = (EM, 0)
theirs = {}
for f in sorted(src.glob("symbol_*.xml")):
    root = ET.parse(f).getroot(); theirs[symbol_name(f)] = (float(root.get(A + "viewportWidth")), [p.get(A + "pathData") for p in root.iter("path")])
# The hosts look up names. Append new glyphs after the original sorted set
# to keep the private code points of existing symbols unchanged.
added = (
    "creditcard.fill", "faceid", "line.3.horizontal.decrease.circle.fill", "minus.circle", "number", "number.square",
    "person.badge.key", "photo.on.rectangle", "plus.circle", "square.and.arrow.down", "tag.slash",
    "abc", "airplane", "bag", "banknote", "briefcase", "building.columns",
    "calendar", "envelope", "graduationcap", "heart", "house", "lock.shield",
    "message", "person", "phone", "play.rectangle", "square.grid.2x2",
)
all_paths = theirs | {n: (24.0, [p]) for n, p in MORE.items()}
for name in sorted(all_paths.keys() - set(added)) + [n for n in added if n in all_paths]:
    side, paths = all_paths[name]
    # Map the full Android viewport into the host's one-em icon box.
    # Enlarging the paths beyond the glyph advance clips shields and circles.
    k = EM / side
    t = Transform(k, 0, 0, -k, 0, EM)
    whole = pathops.Path()
    for p in paths:
        one = pathops.Path(fillType=pathops.FillType.EVEN_ODD); parse_path(p, TransformPen(one.getPen(), t)); 
        whole = pathops.op(whole, one, pathops.PathOp.UNION, fix_winding=True)
    whole.simplify(fix_winding=True, keep_starting_points=False)
    b = BoundsPen(None); whole.draw(b)
    if b.bounds is None: sys.exit(f"{name}: nothing in it")
    if min(b.bounds) < -0.5 or max(b.bounds) > EM + 0.5:
        sys.exit(f"{name}: shape exceeds the icon box: {b.bounds}")
    pen = T2CharStringPen(EM, None); whole.draw(pen); glyphs[name] = pen.getCharString(); advance[name] = (EM, int(b.bounds[0])); names.append(name)
fb = FontBuilder(EM, isTTF=False)
fb.setupGlyphOrder(names); fb.setupCharacterMap({0xE000 + i: n for i, n in enumerate(names[1:])})
fb.setupCFF("VultiSymbols", {"FullName": "Vulti Symbols"}, glyphs, {}); fb.setupHorizontalMetrics(advance)
fb.setupHorizontalHeader(ascent=EM, descent=0); fb.setupNameTable({"familyName": "Vulti Symbols", "styleName": "Regular"})
fb.setupOS2(sTypoAscender=EM, sTypoDescender=0, usWinAscent=EM, usWinDescent=0, sCapHeight=EM, version=4)
fb.setupPost(); fb.setupHead(unitsPerEm=EM, created=0, modified=0); fb.font.recalcTimestamp = False
# Every symbol that the screens name with a dot, and those of one word that stand where a symbol does.
screens = src.parents[3] / "blood/ui_app" if len(sys.argv) < 4 else Path(sys.argv[3])
said = "\n".join(f.read_text() for f in screens.rglob("*.blood") if "tests" not in f.parts and "on_mac" not in f.parts)
asked = set(re.findall(r'app\.look\.symbol\(mut v, "[^"]*", "([^"]+)"', said)) | set(re.findall(r'(?:do_row|told_row|told_press)\((?:s, )?mut v, (?:"[^"]*", )?"([a-z0-9.]+)", ', said)) | {w for w in re.findall(r'"([a-z0-9]+(?:\.[a-z0-9]+)+)"', said) if w.split(".")[-1] in ("circle", "fill", "square", "raised", "viewfinder", "number", "extension", "size", "slash", "stars")}
# Menu rows and illustration paths can pass the name indirectly. Only require
# a measured symbol if a screen actually uses its name outside the table.
metrics = screens / "screens/signs.blood"
if metrics.is_file():
    measured = set(re.findall(r'\("([a-z0-9.]+)", \[', metrics.read_text()))
    for screen in metrics.parent.glob("*.blood"):
        if screen != metrics:
            asked.update(measured.intersection(re.findall(r'"([a-z0-9.]+)"', screen.read_text())))
# Choice helpers select icons in match arms rather than naming them at the call site.
for body in re.findall(r"(?ms)^fn \w+_symbol\([^\n]*?-> str \{(.*?)^\}", said):
    asked.update(re.findall(r'=> "([a-z0-9.]+)"', body))
lacks = sorted(asked - set(names) - {"b", "end", "on", "tech"})   # keys of rows, not symbols
if lacks: sys.exit(f"the screens name symbols that are not here: {lacks}")
fb.save(out)
print(len(names) - 1, "symbols,", out.stat().st_size, "bytes")
