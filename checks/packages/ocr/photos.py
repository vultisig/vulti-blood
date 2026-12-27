# Made-up cards, licences and passport pages: random names and numbers, no
# real person's. photos.py OUT SEED COUNT [SAMPLE.jpg]
import glob, random, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont
out, seed, count = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
r = random.Random(seed); g = np.random.default_rng(seed)
# A fifth argument is a folder of .ttf files to use in place of this machine's.
fonts = sorted(glob.glob(sys.argv[5] + "/*.ttf")) if len(sys.argv) > 5 else sorted(f for f in glob.glob("/usr/share/fonts/truetype/*/*.ttf") if any(k in f for k in ("DejaVuSans", "FreeSans", "FreeMono", "Liberation")) and "Math" not in f)
AZ = "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
name = lambda: "".join(r.choice(AZ) for _ in range(r.randint(3, 9)))
num = lambda n: "".join(r.choice("0123456789") for _ in range(n))
def lines():
    k = r.randrange(4)
    if k == 0: return [name() + " BANK", " ".join(num(4) for _ in range(4)), f"VALID THRU {num(2)}/{num(2)}", f"{name()} {name()}"]
    if k == 1: return ["DRIVER LICENCE", f"{name()} {name()}", f"{r.randint(1, 99)} {name().title()} St", f"DOB {num(2)}/{num(2)}/19{num(2)}", f"EXP {num(2)}/{num(2)}/20{num(2)}", num(9)]
    if k == 2: return ["PASSPORT", (f"P<UTO{name()}<<{name()}" + "<" * 44)[:44], (num(9) + "UTO" + num(7) + "F" + num(7) + "<" * 44)[:43] + num(1)]
    return [f"{name().title()}: {num(r.randint(2, 8))}-{r.choice(AZ)}" for _ in range(r.randint(1, 9))]
def save(im, n):
    a = np.asarray(im.convert("RGBA")); open(f"{out}/{n:04d}.raw", "wb").write(np.array(im.size, "<i4").tobytes() + a.tobytes())
for n in range(count):
    if n == 0 and len(sys.argv) > 4: save(Image.open(sys.argv[4]), n); continue
    w = r.choice([420, 640, 960, 1200, 1600, 2000, 3200]); h = int(w * r.uniform(0.4, 1.3)); h = min(h, 3200)
    c = [r.randint(120, 255) for _ in range(3)] if r.random() < 0.7 else [r.randint(0, 90) for _ in range(3)]
    ink = tuple(r.randint(0, 60) if sum(c) > 380 else r.randint(200, 255) for _ in range(3))
    im = Image.new("RGB", (w, h), tuple(c)); d = ImageDraw.Draw(im); f = r.choice(fonts); y = h * r.uniform(0.03, 0.15)
    for t in lines():
        size = max(int(w * r.uniform(0.025, 0.07)), 9); x = w * r.uniform(0.02, 0.1); font = ImageFont.truetype(f, size)
        size = min(size, int(size * (w - 2 * x) / max(d.textlength(t, font=font), 1))); d.text((x, y), t, ink, font=ImageFont.truetype(f, max(size, 6))); y += size * r.uniform(1.3, 2.4)
    if r.random() < 0.6: im = im.rotate(r.uniform(-5, 5), Image.Resampling.BICUBIC, fillcolor=tuple(c))
    if r.random() < 0.4: im = im.filter(ImageFilter.GaussianBlur(r.uniform(0.3, 2.0) * w / 1000))
    a = np.asarray(im).astype("f4")
    if r.random() < 0.6: a = a + g.normal(0, r.uniform(1, 18), a.shape)
    if r.random() < 0.4: a = a * np.linspace(r.uniform(0.5, 1), r.uniform(0.5, 1), w)[None, :, None]
    save(Image.fromarray(a.clip(0, 255).astype("u1")), n)
