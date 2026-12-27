# pictures.py CODES OUT SEED: each drawn code put into a picture: turned, tilted, mirrored, blurred,
# noisy, dim, torn, with others beside it; and some pictures of nothing.
import struct, sys
import numpy as np
from PIL import Image, ImageFilter
b = open(sys.argv[1], "rb").read(); out = sys.argv[2]; g = np.random.default_rng(int(sys.argv[3])); i = 0; codes = []
while i < len(b):
    k, w, h = struct.unpack(">3i", b[i:i + 12]); i += 12; codes.append((k, np.frombuffer(b[i:i + w * h], "u1").reshape(h, w))); i += w * h
R = lambda a, z: float(g.uniform(a, z)); names = []
def put(im, code, box):
    k, m = code; x, y, w, h = box; clean = g.random() < 0.25
    a = Image.fromarray(np.where(np.pad(m, 0), 0, 255).astype("u1")); f = min(w / a.width, h / a.height)
    if clean: f = max(int(f), 1)
    if k == 0 and g.random() < 0.06: a = a.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    W, H = max(int(a.width * f), 1), max(int(a.height * f), 1); a = a.resize((W, H), Image.Resampling.NEAREST if clean or g.random() < 0.5 else Image.Resampling.BILINEAR)
    a = Image.merge("LA", (a, Image.new("L", a.size, 255))); q = max(int(4 * f), 2); b2 = Image.new("LA", (W + 2 * q, H + 2 * q), (255, 255)); b2.paste(a, (q, q)); a = b2
    if not clean:
        if k == 0 or g.random() < 0.5: a = a.rotate(R(-180, 180) if k == 0 and g.random() < 0.5 else R(-4, 4), Image.Resampling.BILINEAR, expand=True)
        if g.random() < 0.3:
            s = 0.08 * min(a.size); c = [(R(0, s), R(0, s)), (R(0, s), a.height - R(0, s)), (a.width - R(0, s), a.height - R(0, s)), (a.width - R(0, s), R(0, s))]
            a = a.transform(a.size, Image.Transform.QUAD, [v for p in c for v in p], Image.Resampling.BILINEAR)
    if g.random() < 0.2: a = a.rotate(90 * int(g.integers(1, 4)), expand=True)
    if g.random() < 0.9 and (a.width > w or a.height > h): f = min(w / a.width, h / a.height); a = a.resize((max(int(a.width * f), 1), max(int(a.height * f), 1)), Image.Resampling.BILINEAR)
    L, A = a.split(); im.paste(L, (x, y), A); return clean
for n in range(len(codes)):
    k, m = codes[n]; blank = g.random() < 0.04
    if k == 0: s = m.shape[0] * (R(1.2, 8) if g.random() < 0.9 else R(8, 25)); W, H = (int(max(s, 30) * R(1.05, 1.7) + 10) for _ in "xy")
    else: f = R(1.1, 4.5); W, H = int(m.shape[1] * f * 1.15 + 20), int(m.shape[0] * f * R(1.1, 2) + 20)
    W, H = min(W, 1500), min(H, 1500)
    im = Image.new("L", (W, H), int(g.choice([255, 255, 230, 200, 128]))); clean = False
    if not blank:
        clean = put(im, codes[n], (int(R(0, W * 0.05)), int(R(0, H * 0.05)), int(W * 0.95), int(H * 0.9)))
        if g.random() < 0.12:
            c = Image.new("L", (min(2 * W, 1800), H), 255); c.paste(im, (0, 0)); o = codes[int(g.integers(len(codes)))]; put(c, o, (W, 0, W, H)); im = c; clean = False
    a = np.asarray(im).astype("f4"); H, W = a.shape
    if blank and g.random() < 0.5: a = g.integers(0, 256, a.shape).astype("f4") if g.random() < 0.5 else np.kron(g.integers(0, 2, (H // 6 + 1, W // 6 + 1)), np.ones((6, 6)))[:H, :W] * 255.0
    if not clean:
        if g.random() < 0.4: a = np.asarray(Image.fromarray(a.clip(0, 255).astype("u1")).filter(ImageFilter.GaussianBlur(R(0.3, 2)))).astype("f4")
        if g.random() < 0.5: a = a + g.normal(0, R(1, 45), a.shape)
        if g.random() < 0.3: a = a * np.linspace(R(0.3, 1), R(0.3, 1), W)[None, :]
        if g.random() < 0.2: a = a * R(0.2, 0.9) + R(0, 40)
        if g.random() < 0.08: a = a / 255 * R(8, 60) + R(0, 150) # little between black and white
        if g.random() < 0.15: x, y = int(R(0, W)), int(R(0, H)); a[y:y + int(R(2, H * 0.2)), x:x + int(R(2, W * 0.25))] = R(0, 255)
        if g.random() < 0.04: a = 255 - a
        if g.random() < 0.05: a = a[:int(g.integers(1, H + 1)), :int(g.integers(1, W + 1))]
    a = a.clip(0, 255).astype("u1"); H, W = a.shape; c = np.stack([a, a, a, a], 2)
    if g.random() < 0.2: c = (c * np.array([R(0.6, 1), R(0.6, 1), R(0.6, 1), 1])).astype("u1")
    f = f"{out}/{n:05d}.raw"; open(f, "wb").write(np.array([W, H], "<i4").tobytes() + np.ascontiguousarray(c).tobytes()); names.append(f)
open(out + "/list", "w").write("\n".join(names) + "\n")
