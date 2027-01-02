#!/usr/bin/env python3
"""release/icons.py VULTI [--check]    the icons of every platform, from a checkout of the released app at v26.9 (release/pins, VULTI_SRC): its own files where it has them.
They are committed, so no build needs this. --check: says which of the tree's are not what it gives, by their points, and writes nothing. Needs Pillow.

Mac          an .icns of the ten pictures of its catalogue        Windows, Android, extension, iPhone    its files as they are
Linux        its 512, and the smaller sizes made of that; an SVG drawn in the colours of its Android icon
the page     the iPhone's picture at 512 and 192, and the same SVG without a margin"""
import io, re, struct, sys
from pathlib import Path
from PIL import Image, ImageChops

root = Path(__file__).resolve().parents[1]
SHIELD = "M50 10L84 22V46C84 68 70 84 50 92C30 84 16 68 16 46V22Z"; HOLE = "M46 50.93A8 8 0 1 1 54 50.93L56.5 68H43.5Z"
TOP, FOOT, CREAM, BROWN = "#f0c180", "#7d581d", "#fff8f2", "#563b0f"


def svg(size, margin, k, dy=50):
    side = size - 2 * margin; at = f"translate({size / 2 - 50 * k:g} {size / 2 - dy * k:g}) scale({k:g})"; round_ = f' rx="{side * .22:g}"' if margin else ""
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{size}" height="{size}" viewBox="0 0 {size} {size}">\n'
            f'<defs><linearGradient id="g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{TOP}"/><stop offset="1" stop-color="{FOOT}"/></linearGradient></defs>\n'
            f'<rect x="{margin}" y="{margin}" width="{side}" height="{side}"{round_} fill="url(#g)"/>\n'
            f'<path transform="{at}" fill="{CREAM}" d="{SHIELD}"/>\n<path transform="{at}" fill="{BROWN}" d="{HOLE}"/>\n</svg>\n').encode()


def made(app):
    """{the tree's file: its bytes}"""
    def small(f, n, mode="RGBa"):
        o = io.BytesIO(); Image.open(f).convert(mode).resize((n, n), Image.LANCZOS).convert("RGBA" if mode == "RGBa" else mode).save(o, "PNG", optimize=True); return o.getvalue()
    phone = app / "apple/Phone/Assets.xcassets/AppIcon.appiconset/icon-1024.png"; linux = app / "desktop/src/main/resources/icon/vulti.png"
    got = {"ios/ui_shell/Assets.xcassets/AppIcon.appiconset/icon-1024.png": phone.read_bytes(), "windows/pkg/vulti.ico": (app / "desktop/packaging/windows/vulti.ico").read_bytes()}
    for p in ("background", "foreground", "monochrome"): got[f"android/ui_shell/res/drawable/ic_launcher_{p}.xml"] = (app / f"android/vault/src/main/res/drawable/ic_launcher_{p}.xml").read_bytes()
    for n in (16, 32, 48, 128): got[f"blood/ext/browser/icons/icon-{n}.png"] = (app / f"extension/icons/icon-{n}.png").read_bytes()
    d = app / "apple/Mac/Assets.xcassets/AppIcon.appiconset"; parts = b""
    for kind, f in (("icp4", "16x16"), ("icp5", "32x32"), ("ic07", "128x128"), ("ic08", "256x256"), ("ic09", "512x512"), ("ic11", "16x16@2x"), ("ic12", "32x32@2x"), ("ic13", "128x128@2x"), ("ic14", "256x256@2x"), ("ic10", "512x512@2x")):
        b = (d / f"icon_{f}.png").read_bytes(); parts += kind.encode() + struct.pack(">I", len(b) + 8) + b
    got["mac/ui-shell/AppIcon.icns"] = b"icns" + struct.pack(">I", len(parts) + 8) + parts
    got["linux/pkg/files/vultiblood.png"] = linux.read_bytes()
    for n in (16, 24, 32, 48, 64, 128, 256): got[f"linux/pkg/files/icons/vultiblood-{n}.png"] = small(linux, n)
    got["linux/pkg/files/icons/vultiblood.svg"] = svg(512, 50, 2.8016, 51)
    for n in (192, 512): got[f"web-demo/host/icon-{n}.png"] = small(phone, n, "RGB")
    got["web-demo/host/icon.svg"] = svg(1024, 0, 6.912)
    return got


def same(a, b):
    if a == b: return True
    try: x, y = (Image.open(io.BytesIO(i)).convert("RGBA") for i in (a, b))
    except OSError: return False
    # The sums of another Pillow may round one step off.
    return x.size == y.size and max(h for _, h in ImageChops.difference(x, y).getextrema()) <= 1


if __name__ == "__main__":
    if len(sys.argv) not in (2, 3) or sys.argv[2:] not in ([], ["--check"]): sys.exit(__doc__)
    got = made(Path(sys.argv[1])); bad = 0
    for f, b in got.items():
        if not sys.argv[2:]: (root / f).write_bytes(b)
        elif not (root / f).is_file() or not same((root / f).read_bytes(), b): print(f"icons: {f} is not the released app's"); bad += 1
    print(f"icons: {len(got)} files, {bad} faults"); sys.exit(bad > 0)
