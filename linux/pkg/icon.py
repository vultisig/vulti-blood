#!/usr/bin/env python3
"""icon.py [--check]     the Linux app's icon in every size of the hicolor theme, drawn from the source of truth, mac/ui-shell/AppIcon.icon: its ground's two
reds and its shield. The files are committed, so a build needs none of this; --check draws them again and compares the pixels. Needs Pillow.
From 48 pixels up it is a rounded square with room about it, as the desktops' own; below that it fills the picture and the shield is larger."""
import json, re, sys
from pathlib import Path
from PIL import Image, ImageChops, ImageDraw
here = Path(__file__).resolve().parent; source = here.parents[1] / "mac/ui-shell/AppIcon.icon"; SIZES = (16, 24, 32, 48, 64, 128, 256, 512)
def name(n): return here / "files" / ("vultiblood.png" if n == 512 else f"icons/vultiblood-{n}.png")
def of(srgb): return tuple(round(float(x) * 255) for x in srgb.split(":")[1].split(",")[:3])
ground = json.loads((source / "icon.json").read_text())["fill-specializations"][0]["value"]["linear-gradient"]; TOP, FOOT = of(ground[0]), of(ground[1])
svg = (source / "Assets/shield.svg").read_text(); WHITE = tuple(int(re.search(r'fill="#(\w{6})"', svg).group(1)[i:i + 2], 16) for i in (0, 2, 4))
if ' d="M50 10L84 22V46C84 68 70 84 50 92C30 84 16 68 16 46V22Z M46 50.93A8 8 0 1 1 54 50.93L56.5 68H43.5Z"' not in svg: sys.exit("icon.py: the shield is another one now: draw it here too")
def curve(a, b, c, d): return [tuple((1 - t) ** 3 * a[i] + 3 * (1 - t) ** 2 * t * b[i] + 3 * (1 - t) * t * t * c[i] + t ** 3 * d[i] for i in (0, 1)) for t in (k / 64 for k in range(65))]
SHIELD = [(50, 10), (84, 22)] + curve((84, 46), (84, 68), (70, 84), (50, 92)) + curve((50, 92), (30, 84), (16, 68), (16, 46)) + [(16, 22)]
def draw(n):
    s = 8 if n > 128 else 16; w = n * s; small = n < 48; m = 0 if small else w * 50 / 512; side = w - 2 * m; r = side * .22; k = side * (.0082 if small else .0068)
    column = Image.new("RGB", (1, w)); at = lambda y: min(max((y - m) / side, 0), 1)
    for y in range(w): column.putpixel((0, y), tuple(round(TOP[i] + (FOOT[i] - TOP[i]) * at(y)) for i in range(3)))
    pic = column.resize((w, w)); d = ImageDraw.Draw(pic); p = lambda q: (w / 2 + (q[0] - 50) * k, w / 2 + (q[1] - 51) * k)
    d.polygon([p(q) for q in SHIELD], fill=WHITE); d.ellipse([p((42, 36)), p((58, 52))], fill=FOOT); d.polygon([p(q) for q in ((46, 50.93), (54, 50.93), (56.5, 68), (43.5, 68))], fill=FOOT)
    mask = Image.new("L", (w, w)); ImageDraw.Draw(mask).rounded_rectangle([m, m, w - m - 1, w - m - 1], r, fill=255)
    out = pic.resize((n, n), Image.BOX).convert("RGBA"); out.putalpha(mask.resize((n, n), Image.BOX)); return out
bad = 0
for n in SIZES:
    f = name(n); new = draw(n)
    if sys.argv[1:] == ["--check"]:
        # The sums of another Pillow may round one step off.
        there = Image.open(f).convert("RGBA"); far = max(b for _, b in ImageChops.difference(there, new).getextrema()) if there.size == new.size else 255
        if far > 1: print(f"icon: {f} is not what AppIcon.icon gives"); bad = 1
    else: f.parent.mkdir(exist_ok=True); new.save(f, optimize=True)
print(f"icon: {len(SIZES)} sizes, {bad} faults"); sys.exit(bad)
