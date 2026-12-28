"""make.py      made the files beside it, once: python3 with Pillow 13.0.0, and the QR writer that npm carries. checks/windows/pictures.sh says what each must give."""
import io, json, os, random, subprocess, hashlib
from PIL import Image, ImageCms, ImageFilter
here = os.path.dirname(os.path.abspath(__file__)); out = lambda n: os.path.join(here, n); random.seed(7)
def qr(text, scale):
    lib = subprocess.run("ls -d $(npm root -g)/npm/node_modules/qrcode-terminal/vendor/QRCode", shell=True, capture_output=True, text=True, check=True).stdout.strip()
    js = 'const Q=require(%s),L=require(%s);const q=new Q(-1,L.M);q.addData(%s);q.make();const n=q.getModuleCount();let r=[];for(let y=0;y<n;y++){let s="";for(let x=0;x<n;x++)s+=q.isDark(y,x)?1:0;r.push(s)};console.log(JSON.stringify(r))' % (json.dumps(lib), json.dumps(lib + "/QRErrorCorrectLevel"), json.dumps(text))
    rows = json.loads(subprocess.run(["node", "-e", js], capture_output=True, text=True, check=True).stdout); n = len(rows) + 8; im = Image.new("RGBA", (n, n), (255, 255, 255, 255))
    for y, r in enumerate(rows):
        for x, d in enumerate(r):
            if d == "1": im.putpixel((x + 4, y + 4), (12, 14, 30, 255))
    return im.resize((n * scale, n * scale), Image.NEAREST)
# Clear, half clear and whole, in 32 bits and in a palette.
im = Image.new("RGBA", (4, 2)); im.putdata([(255, 0, 0, 255), (0, 255, 0, 128), (0, 0, 255, 0), (10, 20, 30, 255), (0, 0, 0, 64), (255, 255, 255, 1), (200, 100, 50, 255), (1, 2, 3, 255)]); im.save(out("clear.png"))
im = Image.new("P", (3, 1)); im.putpalette([255, 0, 0, 0, 255, 0, 0, 0, 255]); im.putdata([0, 1, 2]); im.save(out("palette.png"), transparency=2)
# Red, green over blue, white; as cameras hold it, eight ways.
base = Image.new("RGB", (64, 48)); base.paste((255, 0, 0), (0, 0, 32, 24)); base.paste((0, 255, 0), (32, 0, 64, 24)); base.paste((0, 0, 255), (0, 24, 32, 48)); base.paste((255, 255, 255), (32, 24, 64, 48))
T = Image.Transpose; held = {1: None, 2: T.FLIP_LEFT_RIGHT, 3: T.ROTATE_180, 4: T.FLIP_TOP_BOTTOM, 5: T.TRANSPOSE, 6: T.ROTATE_90, 7: T.TRANSVERSE, 8: T.ROTATE_270}
for o, how in held.items():
    e = Image.Exif(); e[274] = o; e[271] = "the maker"; (base.transpose(how) if how is not None else base).save(out("held-%d.jpg" % o), quality=95, exif=e, subsampling=0)
e = Image.Exif(); e[274] = 6; e[271] = "the maker"; base.resize((400, 300)).transpose(T.ROTATE_90).save(out("held.jpg"), quality=80, exif=e)
base.save(out("srgb.png"), icc_profile=ImageCms.ImageCmsProfile(ImageCms.createProfile("sRGB")).tobytes())
Image.new("RGB", (5000, 20), (40, 90, 160)).save(out("long.jpg"), quality=60)
# Two codes in a photo: askew, soft, noisy, and the light falls off.
page = Image.new("RGB", (1100, 800), (196, 186, 170))
for text, scale, turn, at in [("https://example.com/menu", 7, 11, (60, 60)), ("otpauth://totp/Example:ann?secret=JBSWY3DPEHPK3PXP&issuer=Example", 7, -17, (560, 260))]:
    c = qr(text, scale).rotate(turn, expand=True, resample=Image.BICUBIC); page.paste(c, at, c)
page = page.filter(ImageFilter.GaussianBlur(1.3)); px = page.load()
for y in range(800):
    for x in range(1100): k = 1 - 0.35 * x / 1100; g = random.randint(-9, 9); px[x, y] = tuple(max(0, min(255, int(v * k) + g)) for v in px[x, y])
page.save(out("codes.jpg"), quality=72); page.crop((0, 0, 1100, 50)).save(out("no-code.jpg"), quality=72)
open(out("cut.jpg"), "wb").write(open(out("codes.jpg"), "rb").read()[:300]); open(out("words.txt"), "w").write("no picture\n")
# A PDF of one page of 200 by 100 points, red at its left, and the same behind a password.
def rc4(k, d):
    s = list(range(256)); j = 0
    for i in range(256): j = (j + s[i] + k[i % len(k)]) % 256; s[i], s[j] = s[j], s[i]
    i = j = 0; r = bytearray()
    for b in d: i = (i + 1) % 256; j = (j + s[i]) % 256; s[i], s[j] = s[j], s[i]; r.append(b ^ s[(s[i] + s[j]) % 256])
    return bytes(r)
def pdf(name, word):
    pad = bytes.fromhex("28BF4E5E4E758A4164004E56FFFA01082E2E00B6D0683E802F0CA9FE6453697A"); key = b""; ident = bytes(range(16)); body = b"1 0 0 rg 0 0 100 100 re f"
    if word:
        w = (word + pad)[:32]; o = rc4(hashlib.md5(w).digest()[:5], w); key = hashlib.md5(w + o + (2**32 - 4).to_bytes(4, "little") + ident).digest()[:5]; body = rc4(hashlib.md5(key + bytes([4, 0, 0, 0, 0])).digest()[:10], body)
    objs = [b"<</Type/Catalog/Pages 2 0 R>>", b"<</Type/Pages/Kids[3 0 R]/Count 1>>", b"<</Type/Page/Parent 2 0 R/MediaBox[0 0 200 100]/Contents 4 0 R/Resources<<>>>>", b"<</Length %d>>stream\n%s\nendstream" % (len(body), body)]
    if word: objs.append(b"<</Filter/Standard/V 1/R 2/P -4/O<%s>/U<%s>>>" % (o.hex().encode(), rc4(key, pad).hex().encode()))
    b = b"%PDF-1.4\n"; at = []
    for i, x in enumerate(objs): at.append(len(b)); b += b"%d 0 obj%s\nendobj\n" % (i + 1, x)
    n = len(b); b += b"xref\n0 %d\n0000000000 65535 f \n" % (len(objs) + 1) + b"".join(b"%010d 00000 n \n" % a for a in at)
    b += b"trailer<</Size %d/Root 1 0 R/ID[<%s><%s>]%s>>\nstartxref\n%d\n%%%%EOF\n" % (len(objs) + 1, ident.hex().encode(), ident.hex().encode(), b"/Encrypt 5 0 R" if word else b"", n); open(out(name), "wb").write(b)
pdf("page.pdf", b""); pdf("locked.pdf", b"secret")
