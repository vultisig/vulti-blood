#!/usr/bin/env python3
"""checks/brand.py [--list] [FILE...]    is every icon and logo a person can see the gold shield of the released app, and is no red of Vulti Blood's left (decision 110)?

The icons are the released app's own (release/icons.py): a gradient #f0c180 -> #7d581d, the shield #fff8f2, its keyhole #563b0f.
A raster file (png, ico, icns): the average colour over its opaque pixels must be gold. A vector file (svg, an Android vector or adaptive icon): every fill colour must be
one of those. With no FILE: every file of FILES below, which is the list of what a build shows; any image under the tree whose name says icon, logo, launcher, favicon,
tray or shield and which is not in that list is a fault too; the app's own gold (screens/tones.blood) is that of the extension's popup; and none of the colours that
Vulti Blood's red look was made of stands in any source. No library is needed: PNG, ICO and ICNS are read here. Exit 1 with a line per fault."""
import json, re, struct, sys, zlib
from pathlib import Path

root = Path(__file__).resolve().parents[1]
# What a build shows, and where (the platform's packaging script takes it from here).
FILES = {
    "mac/ui-shell/AppIcon.icns": "Mac: the app's icon (Finder, Dock, the dmg), and its extensions'",
    "ios/ui_shell/Assets.xcassets/AppIcon.appiconset/icon-1024.png": "iPhone: the app's icon, and its extensions'",
    "android/ui_shell/res/drawable/ic_launcher_background.xml": "Android: the launcher icon's ground",
    "android/ui_shell/res/drawable/ic_launcher_foreground.xml": "Android: the launcher icon's shield",
    "android/ui_shell/res/drawable/ic_launcher_monochrome.xml": "Android: the themed icon (one colour, which the system tints)",
    "windows/pkg/vulti.ico": "Windows: the program, the taskbar, the installer and the MSI",
    "linux/pkg/files/vultiblood.png": "Linux: the applications menu (.deb, .rpm, AppImage), 512",
    "linux/pkg/files/icons/vultiblood-16.png": "Linux: the applications menu, 16",
    "linux/pkg/files/icons/vultiblood-24.png": "Linux: the applications menu, 24",
    "linux/pkg/files/icons/vultiblood-32.png": "Linux: the applications menu, 32",
    "linux/pkg/files/icons/vultiblood-48.png": "Linux: the applications menu, 48",
    "linux/pkg/files/icons/vultiblood-64.png": "Linux: the applications menu, 64",
    "linux/pkg/files/icons/vultiblood-128.png": "Linux: the applications menu, 128",
    "linux/pkg/files/icons/vultiblood-256.png": "Linux: the applications menu, 256",
    "linux/pkg/files/icons/vultiblood.svg": "Linux: the applications menu, any size",
    "web-demo/host/icon.svg": "wasm: the page's icon",
    "web-demo/host/icon-192.png": "wasm: the page's manifest",
    "web-demo/host/icon-512.png": "wasm: the page's manifest",
    "site/logo.png": "the site and the README",
    "docs/store/assets/play/icon-512.png": "Google Play's listing",
    "docs/store/assets/chrome-web-store/icon-128.png": "the Chrome Web Store's listing",
    "blood/ext/browser/icons/icon-16.png": "browser extension: the toolbar",
    "blood/ext/browser/icons/icon-32.png": "browser extension",
    "blood/ext/browser/icons/icon-48.png": "browser extension",
    "blood/ext/browser/icons/icon-128.png": "browser extension: the stores and the extensions page",
}
MONOCHROME = {"android/ui_shell/res/drawable/ic_launcher_monochrome.xml"}   # one colour by Android's rule; the system gives it its tint
NAMED = re.compile(r"(icon|logo|launcher|favicon|tray|shield|brand)", re.I)
IMAGE = (".png", ".ico", ".icns", ".svg", ".webp", ".jpg", ".jpeg", ".gif")


def gold(r, g, b): return r > 110 and 75 < g < r - 20 and b < g - 20
def of_the_gold(r, g, b):
    """Gold; the shield's cream (#fff8f2); its brown keyhole (#563b0f) and nothing else."""
    return gold(r, g, b) or (r >= 250 and g >= 240 and b >= 225 and r >= g >= b) or (r, g, b) == (0x56, 0x3B, 0x0F)


def png(b):
    """RGBA rows of an 8-bit PNG that is not interlaced: [(r, g, b, a), ...]."""
    if b[:8] != b"\x89PNG\r\n\x1a\n": raise ValueError("no PNG")
    at, data, pal, trns = 8, b"", None, None
    while at < len(b):
        n, kind = struct.unpack(">I4s", b[at:at + 8]); body = b[at + 8:at + 8 + n]; at += 12 + n
        if kind == b"IHDR": w, h, depth, colour, _, _, lace = struct.unpack(">IIBBBBB", body)
        elif kind == b"PLTE": pal = body
        elif kind == b"tRNS": trns = body
        elif kind == b"IDAT": data += body
    if depth != 8 or lace: raise ValueError(f"a PNG of depth {depth}, interlace {lace}: not read here")
    ch = {0: 1, 2: 3, 3: 1, 4: 2, 6: 4}[colour]; raw = zlib.decompress(data); stride = w * ch; prev = bytearray(stride); out = []
    for y in range(h):
        f = raw[y * (stride + 1)]; line = bytearray(raw[y * (stride + 1) + 1:(y + 1) * (stride + 1)])
        for i in range(stride):
            a = line[i - ch] if i >= ch else 0; up = prev[i]; c = prev[i - ch] if i >= ch else 0
            if f == 1: line[i] = (line[i] + a) & 255
            elif f == 2: line[i] = (line[i] + up) & 255
            elif f == 3: line[i] = (line[i] + (a + up) // 2) & 255
            elif f == 4:
                p = a + up - c; pa, pb, pc = abs(p - a), abs(p - up), abs(p - c)
                line[i] = (line[i] + (a if pa <= pb and pa <= pc else up if pb <= pc else c)) & 255
        prev = line
        for x in range(w):
            p = line[x * ch:(x + 1) * ch]
            if colour == 6: out.append(tuple(p))
            elif colour == 2: out.append((p[0], p[1], p[2], 255))
            elif colour == 0: out.append((p[0], p[0], p[0], 255))
            elif colour == 4: out.append((p[0], p[0], p[0], p[1]))
            else: out.append((pal[p[0] * 3], pal[p[0] * 3 + 1], pal[p[0] * 3 + 2], trns[p[0]] if trns and p[0] < len(trns) else 255))
    return out


def ico(b):
    """Every picture of a .ico: PNG ones as PNG, the others as 32-bit BMP."""
    _, kind, n = struct.unpack("<HHH", b[:6]); pictures = []
    for i in range(n):
        w, h, _, _, _, bits, size, at = struct.unpack("<BBBBHHII", b[6 + 16 * i:22 + 16 * i]); body = b[at:at + size]
        if body[:8] == b"\x89PNG\r\n\x1a\n": pictures.append(png(body)); continue
        head, bw, bh, _, depth = struct.unpack("<IiiHH", body[:16])
        if depth != 32: raise ValueError(f"an icon picture of {depth} bits: not read here")
        px = body[head:head + bw * (bh // 2) * 4]
        pictures.append([(px[j + 2], px[j + 1], px[j], px[j + 3]) for j in range(0, len(px), 4)])
    return pictures


def icns(b):
    at, pictures = 8, []
    while at < len(b):
        kind, n = struct.unpack(">4sI", b[at:at + 8]); body = b[at + 8:at + n]; at += n
        if body[:8] == b"\x89PNG\r\n\x1a\n": pictures.append(png(body))
    if not pictures: raise ValueError("an .icns with no PNG in it")
    return pictures


def average(px):
    solid = [p for p in px if p[3] >= 128]
    if not solid: raise ValueError("no opaque pixel")
    return tuple(sum(p[i] for p in solid) // len(solid) for i in range(3))


def colours(text):
    """Every colour a vector file fills or strokes with: #rgb, #rrggbb, #aarrggbb (Android)."""
    out = []
    for m in re.finditer(r'(?:fill|stroke|stop-color|fillColor|strokeColor|startColor|endColor|centerColor|color)\s*[=:]\s*"?\s*#([0-9a-fA-F]{3,8})\b', text):
        h = m.group(1)
        if len(h) == 3: h = "".join(c * 2 for c in h)
        if len(h) == 8: h = h[2:]
        if len(h) == 6: out.append((m.group(0), tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))))
    return out


def look(path, rel):
    """The faults of one file, as lines."""
    b = path.read_bytes(); low = path.suffix.lower()
    try:
        if low in (".png", ".ico", ".icns"):
            pictures = [png(b)] if low == ".png" else ico(b) if low == ".ico" else icns(b)
            bad = []
            for n, px in enumerate(pictures):
                r, g, bl = average(px)
                if not gold(r, g, bl): bad.append(f"{rel}: picture {n + 1} of {len(pictures)} is on average rgb({r},{g},{bl}), not gold")
            return bad
        if low in (".svg", ".xml", ".json"):
            found = colours(b.decode())
            if not found: return [f"{rel}: no fill colour found in it"]
            if rel in MONOCHROME: return []
            bad = [f"{rel}: {said} is rgb{c}, not of the gold set" for said, c in found if not of_the_gold(*c)]
            if not any(gold(*c) for _, c in found) and not any(c[0] >= 240 for _, c in found): bad.append(f"{rel}: neither the gold nor the shield's white is in it")
            return bad
        return [f"{rel}: a kind of file this check cannot read"]
    except (ValueError, KeyError, struct.error, zlib.error, IndexError) as e:
        return [f"{rel}: cannot be read: {e}"]


TONES = "blood/ui_app/screens/tones.blood"
# What the red look was made of, until decision 110: the app's own colours and the icon's. A vault's colour may be red still: that is the released app's, another.
RED = ("B3122A", "FF4A55", "7A1020", "FFB3B3", "120809", "FEF5F6", "FFF7F7", "26000A", "F23047", "B31229", "D01F33", "AF1328", "C20021", "FF2C4B", "FF4F59")
SOURCE = (".blood", ".html", ".css", ".js", ".cjs", ".mjs", ".json", ".webmanifest", ".svg", ".xml", ".m", ".h", ".c", ".swift", ".kt", ".java", ".py", ".sh", ".gradle", ".nsi", ".yml")


def ink():
    """The app's own gold: the row that a first vault has, light and dark; and the popup's accents, which are the same."""
    rows = [re.findall(r"\[0x([0-9A-F]{6}), ", t) for t in (root / TONES).read_text().split("pub const ")[1:3]]
    if [len(r) for r in rows] != [8, 8]: return [f"{TONES}: not two tables of eight"]
    accents = [r[5].lower() for r in rows]
    faults = [f"{TONES}: the gold row's primary 0x{h} is not gold" for h in accents if not of_the_gold(*(int(h[i:i + 2], 16) for i in (0, 2, 4)))]
    said = re.findall(r"--accent: #(\w{6})", (root / "blood/ext/browser/popup.html").read_text())
    return faults + ([] if said == accents else [f"the extension's popup: its accents are {said}, and the app's {accents}"])


def left(files):
    """A colour of the red look, as a source writes one: 0x…, #…, or %23… in an address."""
    faults = []; find = re.compile(r"(?:0x|0xFF|#|#FF|%23)(" + "|".join(RED) + r")(?![0-9A-Fa-f])", re.I)
    for f in files:
        if f.endswith(SOURCE) and f not in ("checks/brand.py", "checks/brand-broken.py", "checks/worn-broken.py") and not f.startswith(("reports/", "vectors/", "verification/")) and (root / f).is_file():
            t = (root / f).read_text(errors="replace"); u = t.upper()
            if not any(c in u for c in RED): continue
            for n, line in enumerate(t.split("\n"), 1): faults += [f"{f}:{n}: {m[0]} is the red look's" for m in find.finditer(line)]
    return faults


def main(a):
    if a[:1] == ["--list"]:
        for f, what in FILES.items(): print(f"{f}\t{what}")
        return 0
    faults = []
    if a:
        for f in a: faults += look(Path(f), f)
    else:
        for f in FILES:
            if not (root / f).is_file(): faults.append(f"{f}: on the list and not there")
            else: faults += look(root / f, f)
        faults += ink()
        import subprocess
        tracked = subprocess.run(["git", "-C", str(root), "ls-files"], capture_output=True, text=True).stdout.split("\n") or []
        if tracked == [""]: tracked = sorted(str(p.relative_to(root)) for p in root.rglob("*") if p.is_file())     # a copy without its git
        faults += left(tracked)
        for f in tracked:
            if f.startswith("reports/") or f.startswith("checks/") or "/shots/" in f or f in FILES: continue
            if f.lower().endswith(IMAGE) and NAMED.search(f): faults.append(f"{f}: an icon or logo that is not on checks/brand.py's list")
    for x in faults: print("brand: " + x)
    print(f"brand: {len(a) or len(FILES)} files, {len(faults)} faults")
    return 1 if faults else 0


if __name__ == "__main__": sys.exit(main(sys.argv[1:]))
