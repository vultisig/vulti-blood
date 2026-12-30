#!/usr/bin/env python3
"""Small files that say they are large, at the app's own limit (32 million points): time and memory of one reading. bombs.py IMG-APP (img built with FZ_CAPS=app)"""
import io, os, struct, subprocess, sys, tempfile, time, zlib, resource
from PIL import Image
Image.MAX_IMAGE_PIXELS = None
chunk = lambda k, b: struct.pack(">I", len(b)) + k + b + struct.pack(">I", zlib.crc32(k + b))
def png(w, h, d, c, i, raw): return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, d, c, 0, 0, i)) + (chunk(b"PLTE", bytes(6)) if c == 3 else b"") + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b"")
def saved(im, k, **a): f = io.BytesIO(); im.save(f, k, **a); return f.getvalue()
big = Image.new("RGB", (5600, 5600), (9, 99, 200)); grey = Image.new("L", (5600, 5600), 7)
scans = saved(Image.new("RGB", (2000, 2000)), "JPEG", progressive=True); body = scans[:-2]; sos = body.rfind(b"\xff\xda")
all = {
 "png 5600x5600 one colour": saved(big, "PNG"), "png 1 bit": png(5600, 5600, 1, 3, 0, bytes(701 * 5600)), "png interlaced": png(5600, 5600, 8, 0, 1, bytes(5600 * 5600 + 2 * 5600)), "png 16 bit": png(5600, 5600, 16, 6, 0, bytes(5600 * (1 + 8 * 5600))),
 "png over the limit": png(60000, 60000, 1, 0, 0, bytes(100)), "png with 200 MB behind 1x1": png(1, 1, 8, 0, 0, bytes(200_000_000)), "png whose data ends at once": png(5600, 5600, 8, 6, 0, bytes(10)),
 "jpeg": saved(big, "JPEG", quality=1), "jpeg progressive": saved(big, "JPEG", progressive=True), "jpeg, its last scan 2000 times": body + body[sos:] * 2000 + b"\xff\xd9", "jpeg whose data ends at once": saved(big, "JPEG")[:700],
 "webp lossless": saved(big, "WEBP", lossless=True), "webp": saved(big, "WEBP", quality=1), "gif": saved(grey, "GIF"), "gif, 3000 pictures": saved(grey.resize((1500, 1500)), "GIF", save_all=True, append_images=[Image.new("L", (1500, 1500), k & 255) for k in range(60)]),
 "bmp whose data ends at once": saved(big, "BMP")[:200], "ppm": b"P6 5600 5600 255\n" + bytes(10), "qoi of runs": b"qoif" + struct.pack(">IIBB", 5600, 5600, 4, 0) + b"\xfd" * (5600 * 5600 // 62 + 1) + bytes(7) + b"\1",
}
t = tempfile.mkdtemp()
for k, b in all.items():
    f = f"{t}/x"; open(f, "wb").write(b"\xbb\2" + b); at = time.time()
    p = subprocess.run(["/usr/bin/env", "python3", "-c", "import resource,subprocess,sys;r=subprocess.run(sys.argv[1:],capture_output=True);print(r.returncode,resource.getrusage(resource.RUSAGE_CHILDREN).ru_maxrss//1024,(r.stderr[-300:] if r.returncode else ''))", sys.argv[1], "-rss_limit_mb=0", "-timeout=100", f], capture_output=True, text=True, env={**os.environ, "FZ": "photo"})
    print(f"{len(b):>10,} bytes  {time.time() - at:6.2f} s  {p.stdout.strip():>12} MB  {k}")
