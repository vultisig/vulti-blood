#!/usr/bin/env python3
"""Two folders of the watch's screens, picture by picture, pixel by pixel, outside the clock. ON A MAC (`sips`).

  watch/same-screens-local.py <folder a> <folder b> [--clock x0,y0,x1,y1] [--all]

For every <name>.png of either folder: `same` (every pixel), `clock` (pixels differ, all of them inside the clock's box),
or DIFFERENT (with the box that holds the differing pixels). A picture that only one folder has is DIFFERENT.
Exit 0 only if no pair is DIFFERENT. The clock's box is the top right corner of a 416x496 screen, 280,28..415,74 unless
given; the box that in fact held all the clock's differences is printed, to be read against it.
It also says, from folder a, how many different pictures each state has over the languages and which languages show a
state exactly as English does: the first shows that the pictures can differ at all, the second is where a missing
translation would hide (a name is <language>-<state>.png, as watch/shots-words-local.sh writes them).
It differs from watch/same-picture-local.py in taking folders, leaving the clock out and failing by its exit code.
"""
import hashlib, os, struct, subprocess, sys, tempfile

a = [x for x in sys.argv[1:] if not x.startswith("--")]
box = (280, 28, 415, 74)
if "--clock" in sys.argv: box = tuple(int(v) for v in sys.argv[sys.argv.index("--clock") + 1].split(",")); a.remove(sys.argv[sys.argv.index("--clock") + 1])
if len(a) != 2: sys.exit(__doc__)
A, B = a


def rows(png):
    """Width, height, the rows top to bottom as bytes of 3 a pixel."""
    with tempfile.TemporaryDirectory() as d:
        bmp = os.path.join(d, "p.bmp")
        subprocess.run(["sips", "-s", "format", "bmp", png, "--out", bmp], check=True, capture_output=True)
        b = open(bmp, "rb").read()
    off, = struct.unpack_from("<I", b, 10); w, h = struct.unpack_from("<ii", b, 18); bpp, = struct.unpack_from("<H", b, 28)
    step, row = bpp // 8, ((bpp * w + 31) // 32) * 4
    out = []
    for y in range(abs(h)):
        r = b[off + y * row: off + y * row + w * step]
        out.append(r if step == 3 else b"".join(r[x * step: x * step + 3] for x in range(w)))
    return w, abs(h), out if h < 0 else out[::-1]


def masked(w, h, r):
    x0, y0, x1, y1 = box
    return hashlib.sha256(b"".join(row if not y0 <= y <= y1 else row[:x0 * 3] + row[(x1 + 1) * 3:] for y, row in enumerate(r))).hexdigest()


names = sorted({f for d in (A, B) for f in os.listdir(d) if f.endswith(".png")})
same = clock = different = 0
clock_box = None
shape = {}
for n in names:
    pa, pb = os.path.join(A, n), os.path.join(B, n)
    if not (os.path.isfile(pa) and os.path.isfile(pb)):
        different += 1; print(f"{n}: DIFFERENT: only in {A if os.path.isfile(pa) else B}"); continue
    (w, h, p), (w2, h2, q) = rows(pa), rows(pb)
    shape[n] = masked(w, h, p)
    if (w, h) != (w2, h2): different += 1; print(f"{n}: DIFFERENT: sizes {w}x{h}, {w2}x{h2}"); continue
    d = [(x, y) for y in range(h) if p[y] != q[y] for x in range(w) if p[y][x * 3:x * 3 + 3] != q[y][x * 3:x * 3 + 3]]
    if not d:
        same += 1
        if "--all" in sys.argv: print(f"{n}: same")
        continue
    xs, ys = [x for x, _ in d], [y for _, y in d]
    got = (min(xs), min(ys), max(xs), max(ys))
    if box[0] <= got[0] and box[1] <= got[1] and got[2] <= box[2] and got[3] <= box[3]:
        clock += 1
        clock_box = got if not clock_box else (min(clock_box[0], got[0]), min(clock_box[1], got[1]), max(clock_box[2], got[2]), max(clock_box[3], got[3]))
        if "--all" in sys.argv: print(f"{n}: clock ({len(d)} pixels in {got[0]},{got[1]}..{got[2]},{got[3]})")
    else:
        different += 1; print(f"{n}: DIFFERENT: {len(d)} pixels in {got[0]},{got[1]}..{got[2]},{got[3]} of {w}x{h}")

states = {}
for n, s in shape.items():
    lang, _, state = n[:-4].partition("-")
    if lang in ("pt", "zh"): lang, _, state = (lambda p: (p[0] + "-" + p[1], "", p[2]))(n[:-4].split("-", 2))
    states.setdefault(state, {})[lang] = s
for state, by in sorted(states.items()):
    as_en = sorted(l for l, s in by.items() if l != "en" and s == by.get("en"))
    print(f"state {state}: {len(set(by.values()))} different pictures over {len(by)} languages" + (f"; as English: {' '.join(as_en)}" if as_en else ""))
print(f"{len(names)} pairs: {same} the same in every pixel, {clock} the same outside the clock"
      + (f" (all their differences in {clock_box[0]},{clock_box[1]}..{clock_box[2]},{clock_box[3]}; the box left out is {box[0]},{box[1]}..{box[2]},{box[3]})" if clock_box else "")
      + f", {different} DIFFERENT")
sys.exit(1 if different or not names else 0)
