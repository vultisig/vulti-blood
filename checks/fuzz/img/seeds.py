#!/usr/bin/env python3
"""Small pictures of every kind the decoders read, made here with Pillow, and the toolkit's own fixtures: seeds.py CORPUS [pkg/image]"""
import io, os, struct, sys, glob
from PIL import Image
out = sys.argv[1]; n = {}
def put(t, b):
    os.makedirs(f"{out}/{t}", exist_ok=True); n[t] = n.get(t, 0) + 1; open(f"{out}/{t}/hand-{n[t]:03}", "wb").write(b)
def both(t, b):
    if t in ("png", "gif"): put("rows", struct.pack("<HH", n.get(t, 0) * 5, n.get(t, 0) * 3) + b)
    if t == "jpeg":
        for i in range(4): put("cut", struct.pack("<BHH", i, len(b) * (3 + i) // 8, len(b) - 9 - 40 * i) + b)
        i = b.find(b"\xff\xda") + 2
        while (i := b.find(b"\xff\xda", i) + 3) > 2: put("cut", struct.pack("<BHH", 3, i - 2, i) + b); put("cut", struct.pack("<BHH", 3, i, i + 9) + b)
    put(t, b); put("photo", struct.pack("<H", 40 + 90 * (n[t] % 7)) + b)
    if len(b) < 3000: put("image", b)
def saved(im, kind, **k):
    f = io.BytesIO(); im.save(f, kind, **k); return f.getvalue()
def drawn(mode, w, h):
    im = Image.new("RGBA", (w, h)); im.putdata([((x * 37) & 255, (y * 59) & 255, (x * y) & 255, 255 if (x + y) % 5 else (x * 11) & 255) for y in range(h) for x in range(w)])
    return im.convert(mode, **({"palette": Image.Palette.ADAPTIVE, "colors": 5} if mode == "P" else {}))
def exif(turn):
    e = Image.Exif(); e[0x112] = turn; return e.tobytes()
for mode in ("RGB", "RGBA", "L", "LA", "P", "1", "I;16"):
    for w, h in ((17, 13), (1, 1), (33, 5)):
        im = Image.new("I;16", (w, h), 0x1234) if mode == "I;16" else drawn(mode, w, h)
        both("png", saved(im, "PNG"))
p = drawn("P", 20, 20); both("png", saved(p, "PNG", transparency=2)); both("png", saved(drawn("RGB", 9, 9), "PNG", transparency=(37, 59, 1), exif=exif(6)))
ihdr = lambda w, h, d, c, i: struct.pack(">IIBBBBB", w, h, d, c, 0, 0, i)
import zlib
chunk = lambda k, b: struct.pack(">I", len(b)) + k + b + struct.pack(">I", zlib.crc32(k + b))
for d, c, i in ((1, 0, 1), (2, 3, 1), (4, 0, 0), (8, 6, 1), (16, 2, 1), (16, 6, 0), (16, 4, 1)):
    bits = d * {0: 1, 2: 3, 3: 1, 4: 2, 6: 4}[c]; raw = b""
    for x0, y0, dx, dy in (((0, 0, 8, 8), (4, 0, 8, 8), (0, 4, 4, 8), (2, 0, 4, 4), (0, 2, 2, 4), (1, 0, 2, 2), (0, 1, 1, 2)) if i else ((0, 0, 1, 1),)):
        w, h = (11 - x0 + dx - 1) // dx, (9 - y0 + dy - 1) // dy
        if w > 0 and h > 0: raw += b"".join(bytes([y % 5]) + bytes((y * 7 + x) & 255 for x in range((w * bits + 7) // 8)) for y in range(h))
    both("png", b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr(11, 9, d, c, i)) + (chunk(b"PLTE", bytes(range(12))) if c == 3 else b"") + chunk(b"IDAT", zlib.compress(raw)[:20]) + chunk(b"IDAT", zlib.compress(raw)[20:]) + chunk(b"IEND", b""))
for mode in ("RGB", "L", "CMYK"):
    im = drawn("RGB", 37, 21).convert(mode)
    for k in ({}, {"progressive": True}, {"quality": 30, "restart_marker_blocks": 2}, {"optimize": True, "exif": exif(8)}): both("jpeg", saved(im, "JPEG", **k))
for s in (0, 1, 2): both("jpeg", saved(drawn("RGB", 40, 40), "JPEG", subsampling=s, quality=90))
for im in (drawn("RGB", 21, 17), drawn("RGBA", 21, 17), drawn("RGB", 1, 1), drawn("P", 30, 9).convert("RGB")):
    for k in ({"lossless": True}, {"quality": 50}, {"quality": 5, "method": 6}, {"lossless": True, "exact": True, "exif": exif(3)}): both("webp", saved(im, "WEBP", **k))
both("webp", saved(drawn("RGBA", 12, 12), "WEBP", save_all=True, append_images=[drawn("RGB", 12, 12)], duration=5))
for im in (drawn("P", 19, 23), drawn("1", 9, 9), drawn("RGB", 16, 16)):
    both("gif", saved(im, "GIF")); both("gif", saved(im, "GIF", interlace=1, transparency=1)); both("gif", saved(im, "GIF", save_all=True, append_images=[drawn("P", *im.size)], loop=0, disposal=2))
bmps = [saved(drawn(m, 10, 7), "BMP") for m in ("RGB", "RGBA", "L", "1", "P")]
for b in bmps + [saved(drawn("RGB", 5, 4), "PPM"), saved(drawn("L", 5, 4), "PPM"), saved(drawn("1", 9, 4), "PPM"), b"P3 2 1 15 1 2 3 4 5 6", b"P2 #a\n2 1 9 1 2", b"P7\nWIDTH 1\nHEIGHT 1\nDEPTH 4\nMAXVAL 255\nTUPLTYPE RGB_ALPHA\nENDHDR\nabcd",
    b"qoif" + struct.pack(">IIBB", 4, 2, 4, 0) + b"\xfe\1\2\3\xff\4\5\6\7\x40\x85\x55\xc2" + bytes(7) + b"\1"]: put("image", b); put("photo", b"\x20\0" + b)
tiff = lambda e, n: (b"II*\0" if e == "<" else b"MM\0*") + struct.pack(e + "IH", 8, n) + b"".join(struct.pack(e + "HHIHH", t, 3, 1, 5, 0) for t in (0x100, 0x111, 0x112)[:n]) + bytes(4)
for e in "<>":
    for n_ in (2, 3):
        x = tiff(e, n_)
        put("photo", b"\x20\0\xff\xd8\xff\xe1" + struct.pack(">H", len(x) + 8) + b"Exif\0\0" + x + b"\xff\xd9"); put("photo", b"\x20\0\x89PNG\r\n\x1a\n" + chunk(b"eXIf", x) + chunk(b"IEND", b"")); put("photo", b"\x20\0RIFF" + struct.pack("<I", 12 + len(x)) + b"WEBPEXIF" + struct.pack("<I", len(x)) + x)
for i, b in enumerate(bmps): put("rows", struct.pack("<HH", 3 + i, 9) + b)
for b in bmps: put("board", b"\1" + b); put("board", b"\0" + b)
v5 = bytearray(saved(drawn("RGB", 3, 3), "BMP")); body = v5[54:]; head = struct.pack("<IiiHHIIiiII", 124, 3, 3, 1, 32, 3, 36, 0, 0, 0, 0) + struct.pack("<IIII", 0xff0000, 0xff00, 0xff, 0xff000000) + bytes(68)
put("board", b"\0" + bytes(14) + head + bytes(36)); put("board", b"\0" + bytes(14) + struct.pack("<IiiHHIIiiII", 40, 2, 2, 1, 16, 3, 8, 0, 0, 0, 0) + bytes(12) + bytes(8))
for e in ("II*\0", "MM\0*"): put("board", b"\2" + e.encode() + struct.pack("<I" if e[0] == "I" else ">I", 8) + struct.pack("<H" if e[0] == "I" else ">H", 1) + bytes(20))
put("board", b"\2" + b"".join(struct.pack("<I", len(l)) + l for l in (b"ANN EXAMPLE", b"4111 1111", "Zoë".encode())))
for f in sorted(glob.glob(f"{sys.argv[2]}/fixtures/**/*.*", recursive=True)) if len(sys.argv) > 2 else []:
    if "/rows/" in f: put("rows", struct.pack("<HH", 18, 14) + open(f, "rb").read())
    b = open(f, "rb").read(); t = {"jpg": "jpeg", "webp": "webp", "gif": "gif"}.get(f.rsplit(".", 1)[1])
    if t and len(b) < 16000: both(t, b)
print(" ".join(f"{t}:{c}" for t, c in sorted(n.items())))
