#!/usr/bin/env python3
"""Two PNG pictures, pixel by pixel: the box that holds every differing pixel, and how many differ. ON A MAC (`sips`).

  watch/same-picture-local.py <a.png> <b.png> [more pairs ...]

Prints for each pair `same`, or `differ: N pixels in x0,y0..x1,y1 of WxH` (the watch's clock is at the top right).
"""
import struct, subprocess, sys, tempfile, os


def pixels(png):
    with tempfile.TemporaryDirectory() as d:
        bmp = os.path.join(d, "p.bmp")
        subprocess.run(["sips", "-s", "format", "bmp", png, "--out", bmp], check=True, capture_output=True)
        b = open(bmp, "rb").read()
    off, = struct.unpack_from("<I", b, 10); w, h = struct.unpack_from("<ii", b, 18); bpp, = struct.unpack_from("<H", b, 28)
    step, row = bpp // 8, ((bpp * w + 31) // 32) * 4
    rows = [[b[off + y * row + x * step: off + y * row + x * step + 3] for x in range(w)] for y in range(abs(h))]
    return w, abs(h), rows if h < 0 else rows[::-1]


args = sys.argv[1:]
for a, b in zip(args[::2], args[1::2]):
    (w, h, p), (w2, h2, q) = pixels(a), pixels(b)
    if (w, h) != (w2, h2): print(f"{os.path.basename(a)} / {os.path.basename(b)}: sizes differ: {w}x{h}, {w2}x{h2}"); continue
    d = [(x, y) for y in range(h) for x in range(w) if p[y][x] != q[y][x]]
    if not d: print(f"{os.path.basename(a)} / {os.path.basename(b)}: same ({w}x{h})")
    else:
        xs, ys = [x for x, _ in d], [y for _, y in d]
        print(f"{os.path.basename(a)} / {os.path.basename(b)}: differ: {len(d)} pixels in {min(xs)},{min(ys)}..{max(xs)},{max(ys)} of {w}x{h}")
