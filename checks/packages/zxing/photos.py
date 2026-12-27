# photos.py CODES OUT SEED: a few pictures of a phone's size (1080 and 2000 pixels, and 12 million),
# a code somewhere in a noisy, unevenly lit scene, or none; for speed.py and read.py.
import os, struct, sys
import numpy as np
from PIL import Image, ImageFilter
b = open(sys.argv[1], "rb").read(); out = sys.argv[2]; g = np.random.default_rng(int(sys.argv[3])); os.makedirs(out, exist_ok=True); i = 0; codes = ([], [])
while i < len(b): k, w, h = struct.unpack(">3i", b[i:i + 12]); i += 12; codes[k].append(np.frombuffer(b[i:i + w * h], "u1").reshape(h, w)); i += w * h
names = []
for n, (W, H, k) in enumerate([(1920, 1080, 0), (1920, 1080, 1), (1920, 1080, None), (2000, 1500, 0), (2000, 1500, 1), (2000, 1500, None), (4032, 3024, 0), (4032, 3024, 1)]):
    s = Image.fromarray(g.integers(40, 220, (H // 60, W // 60, 3)).astype("u1")).resize((W, H), Image.Resampling.BICUBIC)
    if k is not None:
        c = [m for m in codes[k] if (m.shape[0] < 60 if k == 0 else m.shape[1] < 400)]; m = c[int(g.integers(len(c)))]; q = 4
        a = Image.fromarray(255 - 235 * np.pad(m, q)).convert("RGB"); f = W * (0.3 if k == 0 else 0.6) / a.width
        a = a.resize((int(a.width * f), int(a.height * f)), Image.Resampling.NEAREST).convert("RGBA").rotate(3, Image.Resampling.BICUBIC, expand=True); s.paste(a, (int(W * 0.2), int(H * 0.2)), a)
    a = np.asarray(s.filter(ImageFilter.GaussianBlur(0.8))).astype("f4") * np.linspace(0.7, 1, W)[None, :, None] + g.normal(0, 4, (H, W, 1)); a = a.clip(0, 255).astype("u1")
    f = f"{out}/{n}.raw"; open(f, "wb").write(np.array([W, H], "<i4").tobytes() + np.dstack([a, np.full((H, W), 255, "u1")]).tobytes()); names.append(f)
for l in ("list", "some"): open(f"{out}/{l}", "w").write("\n".join(names) + "\n")
