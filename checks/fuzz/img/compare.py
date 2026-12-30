#!/usr/bin/env python3
"""What Blood made of each picture beside Pillow (libpng, libjpeg-turbo, libwebp): FZ=png FZ_PICTURES=D img -runs=0 CORPUS; compare.py D [examples' folder]
Exact kinds must be the same to the bit; JPEG and lossy WebP by their mean distance."""
import io, os, sys, struct, collections, shutil, warnings
from PIL import Image, ImageFile
warnings.simplefilter("ignore"); Image.MAX_IMAGE_PIXELS = None
d = sys.argv[1]; keep = sys.argv[2] if len(sys.argv) > 2 else None; tally = collections.Counter(); far = []
def said(why, f):
    if not tally[why] and keep: os.makedirs(keep, exist_ok=True); shutil.copy(f, f"{keep}/{why.replace(' ', '-').replace(':', '')[:60]}")
    tally[why] += 1
for n in sorted(x for x in os.listdir(d) if not x.endswith(".rgba")):
    f = f"{d}/{n}"; b = open(f, "rb").read(); mine = open(f + ".rgba", "rb").read()
    try:
        im = Image.open(io.BytesIO(b)); kind = im.format; mode = im.mode; im.load(); im.verify if 0 else None
        theirs = im.convert("RGBA")
        if mode.startswith("I;16") or mode == "I": theirs = Image.merge("RGBA", [Image.frombytes("L", im.size, bytes(v >> 8 for v in im.convert("I").getdata()))] * 3 + [Image.new("L", im.size, 255)])
    except Exception as e: theirs, kind = None, (b[:4].decode("latin1") if not isinstance(b, int) else "") ; why = type(e).__name__
    if theirs is None: said(f"{'none reads' if not mine else 'only Blood reads'}", f); continue
    if not mine: said(f"{kind}: only Pillow reads", f); continue
    w, h = struct.unpack("<II", mine[:8]); t = theirs.tobytes(); m = mine[8:]
    if (w, h) != theirs.size: said(f"{kind}: another size", f); continue
    # Where nothing shows, the colour is nobody's business.
    diff = most = 0
    if m != t:
        for i in range(0, len(m), 4):
            if m[i + 3] == t[i + 3] == 0: continue
            for c in range(4): x = abs(m[i + c] - t[i + c]); diff += x; most = max(most, x)
    if most == 0: said(f"{kind}: the same", f)
    elif kind == "JPEG" or (kind == "WEBP" and b"VP8 " in b[:64] + b): mean = diff / len(m); said(f"{kind}: mean distance {'under 1' if mean < 1 else 'under 4' if mean < 4 else 'MORE'}", f)
    else: said(f"{kind} {mode}: OTHER PIXELS (most {'1' if most == 1 else 'many'})", f)
for k, c in sorted(tally.items()): print(f"{c:6}  {k}")
