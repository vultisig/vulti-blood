#!/usr/bin/env python3
"""The browser extension's icons: the red Vulti Blood shield, drawn from the Mac app's icon (../AppIcon.icon: the shield's path, the red from top to bottom).

  icons.py make          writes blood/ext/browser/icons/icon-{16,32,48,128}.png
  icons.py check FOLDER  fails unless each .png under FOLDER is red (gold in a build under the released name): the mean of its opaque points has r > 150, g < 110, b < 120. FOLDER: an extension, or a bundle with one
  icons.py same          fails unless the files are what `make` draws

A shield by itself, its keyhole light, since a toolbar's icon is 16 points wide. Python alone: no picture library, and the same bytes everywhere."""
import json, math, re, struct, subprocess, sys, zlib
from pathlib import Path

here = Path(__file__).resolve().parent; icon = here.parent / "AppIcon.icon"; to = here.parents[2] / "blood/ext/browser/icons"
SIZES, FINE = (16, 32, 48, 128), 8

def outlines(d):
    """Each outline of an SVG path (M L H V C A Z, absolute) as points."""
    t = re.findall(r"[A-Za-z]|-?\d*\.?\d+", d); i, x, y, c, all = 0, 0.0, 0.0, "", []
    def take(n):
        nonlocal i
        v = [float(s) for s in t[i:i + n]]; i += n; return v
    while i < len(t):
        if t[i].isalpha(): c = t[i]; i += 1
        if c == "Z": continue
        if c == "M": x, y = take(2); all.append([(x, y)]); c = "L"; continue
        if c == "L": x, y = take(2)
        elif c == "H": x, = take(1)
        elif c == "V": y, = take(1)
        elif c == "C":
            a, b, e, f, g, h = take(6)
            for k in range(1, 48): s = k / 48; r = 1 - s; all[-1].append((r**3 * x + 3 * r * r * s * a + 3 * r * s * s * e + s**3 * g, r**3 * y + 3 * r * r * s * b + 3 * r * s * s * f + s**3 * h))
            x, y = g, h
        elif c == "A":
            r, r2, turn, large, sweep, g, h = take(7)
            if r != r2 or turn: sys.exit("icons: only a circle's arc is known")
            dx, dy = (x - g) / 2, (y - h) / 2; q = math.sqrt(max(0.0, r * r / (dx * dx + dy * dy) - 1)) * (-1 if large == sweep else 1)
            cx, cy = q * dy + (x + g) / 2, -q * dx + (y + h) / 2; a, b = math.atan2(y - cy, x - cx), math.atan2(h - cy, g - cx)
            if sweep and b < a: b += 2 * math.pi
            if not sweep and b > a: b -= 2 * math.pi
            all[-1] += [(cx + r * math.cos(a + (b - a) * k / 48), cy + r * math.sin(a + (b - a) * k / 48)) for k in range(1, 48)]
            x, y = g, h
        else: sys.exit(f"icons: {c} in the path is not known")
        all[-1].append((x, y))
    return all

def covered(lines, n, scale, dx, dy):
    """How much of each of n x n points lies in the outline."""
    out = [[0.0] * n for _ in range(n)]
    for j in range(n * FINE):
        v = (j + 0.5) / FINE; cuts = []
        for (x0, y0), (x1, y1) in zip(lines, lines[1:] + lines[:1]):
            a, b = y0 * scale + dy, y1 * scale + dy
            if (a <= v) != (b <= v): cuts.append((x0 + (x1 - x0) * (v - a) / (b - a)) * scale + dx)
        cuts.sort()
        for l, r in zip(cuts[::2], cuts[1::2]):
            for i in range(max(0, int(l)), min(n, int(r) + 1)): out[j // FINE][i] += max(0.0, min(r, i + 1) - max(l, i)) / FINE
    return out

def draw(n):
    svg = (icon / "Assets/shield.svg").read_text(); shield, hole = outlines(re.search(r' d="([^"]+)"', svg).group(1))
    light = [int(re.search(r'fill="#([0-9a-fA-F]{6})"', svg).group(1)[k:k + 2], 16) for k in (0, 2, 4)]
    top, foot = [[float(v) * 255 for v in s.split(":")[1].split(",")[:3]] for s in json.loads((icon / "icon.json").read_text())["fill-specializations"][0]["value"]["linear-gradient"]]
    xs, ys = [p[0] for p in shield], [p[1] for p in shield]; high = 0.875 * n; scale = high / (max(ys) - min(ys)); dx, dy = n / 2 - scale * (min(xs) + max(xs)) / 2, n / 2 - scale * (min(ys) + max(ys)) / 2
    a, b = covered(shield, n, scale, dx, dy), covered(hole, n, scale, dx, dy); raw = b""
    for j in range(n):
        s = min(1.0, max(0.0, (j + 0.5 - (n - high) / 2) / high)); red = [top[k] + (foot[k] - top[k]) * s for k in range(3)]; raw += b"\0"
        for i in range(n): h = min(1.0, b[j][i]); raw += bytes([*(round(red[k] * (1 - h) + light[k] * h) for k in range(3)), round(255 * min(1.0, a[j][i]))])
    part = lambda name, d: struct.pack(">I", len(d)) + name + d + struct.pack(">I", zlib.crc32(name + d))
    return b"\x89PNG\r\n\x1a\n" + part(b"IHDR", struct.pack(">IIBBBBB", n, n, 8, 6, 0, 0, 0)) + part(b"IDAT", zlib.compress(raw, 9)) + part(b"IEND", b"")

def points(b):
    """The size and the RGBA points of a PNG of 8 bits, RGB or RGBA, not interlaced: all that is ever here."""
    if b[:8] != b"\x89PNG\r\n\x1a\n": raise ValueError("no PNG")
    i, data, head = 8, b"", None
    while i < len(b):
        n, name = struct.unpack(">I4s", b[i:i + 8]); d = b[i + 8:i + 8 + n]; i += 12 + n
        if name == b"IHDR": head = struct.unpack(">IIBBBBB", d)
        if name == b"IDAT": data += d
    w, h, bits, kind, _, _, laced = head
    if bits != 8 or kind not in (2, 6) or laced: raise ValueError("another kind of PNG")
    z, step, raw, last, out = 4 if kind == 6 else 3, 0, zlib.decompress(data), None, []
    step = w * z; last = bytearray(step)
    for y in range(h):
        f, row = raw[y * (step + 1)], bytearray(raw[y * (step + 1) + 1:(y + 1) * (step + 1)])
        for k in range(step):
            l, u, c = row[k - z] if k >= z else 0, last[k], last[k - z] if k >= z else 0
            if f == 1: row[k] = (row[k] + l) & 255
            elif f == 2: row[k] = (row[k] + u) & 255
            elif f == 3: row[k] = (row[k] + (l + u) // 2) & 255
            elif f == 4: p = l + u - c; q = min((abs(p - l), 0, l), (abs(p - u), 1, u), (abs(p - c), 2, c))[2]; row[k] = (row[k] + q) & 255
        out += [tuple(row[k:k + 3]) + ((row[k + 3],) if z == 4 else (255,)) for k in range(0, step, z)]; last = row
    return (w, h), out

def check(folder):
    # Under the released name the icons are the released app's gold ones (release/look.py).
    look = subprocess.run([sys.executable, "-B", str(here.parents[2] / "release/look.py"), "--say"], capture_output=True, text=True, check=True).stdout.strip()
    all, bad = sorted(Path(folder).rglob("*.png")), []
    for f in all:
        try: p = [x for x in points(f.read_bytes())[1] if x[3] > 250]
        except (ValueError, TypeError, zlib.error) as e: bad.append(f"{f.name}: {e}"); continue
        r, g, b = (sum(x[k] for x in p) / max(1, len(p)) for k in range(3))
        if not (r > 150 and g < 110 and b < 120 if look == "red" else r > 150 and 120 < g < r - 20 and b < g - 20): bad.append(f"{f.name} is not {look}: its mean is {r:.0f} {g:.0f} {b:.0f}")
    if len(all) < 4: bad.append(f"{len(all)} icons, and four are wanted")
    if bad: sys.exit("icons: " + "; ".join(bad))

if __name__ == "__main__":
    if sys.argv[1:] == ["make"]:
        for n in SIZES: (to / f"icon-{n}.png").write_bytes(draw(n))
    elif sys.argv[1:] == ["same"]:
        # The points, not the bytes: another zlib packs them otherwise.
        bad = [n for n in SIZES if points((to / f"icon-{n}.png").read_bytes()) != points(draw(n))]
        if bad: sys.exit(f"icons: not what icons.py draws: {bad}")
    elif len(sys.argv) == 3 and sys.argv[1] == "check": check(sys.argv[2])
    else: sys.exit("icons: make | same | check FOLDER")
