# draw.py make SEED COUNT FILE | draw.py check LIB FILE ANSWERS | draw.py time LIB FILE JAVA: texts made
# into QR codes by the app's two ways, on every level: the same modules, or none by both.
import os, random, struct, sys, time, collections
import numpy as np
def make(seed, count, path):
    r = random.Random(seed); o = open(path, "wb"); some = lambda n, of: "".join(r.choice(of) for _ in range(n)); HEX = "0123456789ABCDEF"; AL = HEX + "GHIJKLMNOPQRSTUVWXYZ $%*+-./:"; low = "abcdefghijklmnopqrstuvwxyz"
    KANA = "日本語漢字かなカナ、。東京都〜−∥￠亜腕弌熙　α"
    def bmp(): return chr(r.choice([r.randrange(0x4e00, 0xa000), r.randrange(0x4e00, 0xa000), r.randrange(0x3000, 0x3100), r.randrange(0x80, 0x500), r.randrange(0x2000, 0x2700), r.randrange(0xff00, 0xffff), r.randrange(0x80, 0xd800), r.randrange(0xe000, 0x10000)]))
    for i in range(count):
        n = r.choice([1, 2, 3, r.randrange(1, 40), r.randrange(1, 40), r.randrange(1, 300), r.randrange(1, 1200), r.randrange(1, 4500)] if i % 20 == 0 else [1, 2, 3, 7, r.randrange(1, 40), r.randrange(1, 90), r.randrange(1, 260)]); k = r.randrange(11)
        t = "VULTI1:" + some(n, HEX) if k == 0 else "otpauth://totp/Made:up?secret=" + some(32, "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567") + "&issuer=" + some(n % 30, low) if k == 1 else "WIFI:T:WPA;S:" + some(1 + n % 20, low + KANA + "é ") + ";P:" + some(1 + n % 30, low + AL + "!") + ";;" if k == 2 \
            else some(n, "0123456789") if k == 3 else some(n, AL) if k == 4 else some(n, KANA) if k == 5 else some(n, low + AL + "éü€") if k == 6 else "".join(some(r.randrange(1, 9), r.choice([HEX[:10], AL, low, KANA, "éüñ", "абв"])) for _ in range(1 + n // 5)) if k in (7, 8) else "".join(bmp() for _ in range(min(n, 60))) if k == 9 else some(n % 40 + 1, low + "😀𝄞漢" + HEX)
        if r.random() < 0.002: t = ""
        b = t.encode(); o.write(struct.pack("<3i", r.randrange(4), int(r.random() < 0.35), len(b)) + b)
def load(path):
    a = open(path, "rb").read(); i = 0
    while i < len(a): l, w, n = struct.unpack("<3i", a[i:i + 12]); yield l, w, a[i + 12:i + 12 + n]; i += 12 + n
def check(lib, path, answers):
    from port import Port
    q = Port(lib); b = open(answers, "rb").read(); j = 0; same = collections.Counter(); wrong = 0; high = []
    for l, w, t in load(path):
        n = struct.unpack(">i", b[j:j + 4])[0]; j += 4; want = (n, b[j:j + n * n]); j += n * n; got = q.draw(t, l, w)
        if w == 0 and n == 0 and got[0] and any(c >= 0xf0 for c in t): # ZXing refuses these; the port draws them, and ZXing has to read them.
            m = np.pad(255 - 255 * np.frombuffer(got[1], "u1").reshape(got[0], -1), 4, constant_values=255).repeat(4, 0).repeat(4, 1); f = f"{path}.high/{len(high)}.raw"; os.makedirs(path + ".high", exist_ok=True)
            open(f, "wb").write(np.array(m.shape[::-1], "<i4").tobytes() + np.repeat(m.ravel(), 4).astype("u1").tobytes()); high.append((f, t))
        elif got == want: same[("as shown", "pairing")[w], "drawn" if n else "none"] += 1
        else:
            wrong += 1
            if wrong < 6: print("DIFFERENT", "MLHQ"[l], w, t[:80], len(t), "sides", want[0], got[0], "modules", sum(x != y for x, y in zip(*[v[1] for v in (want, got)])))
    if high: open(path + ".high/list", "w").write("\n".join(f for f, _ in high) + "\n"); open(path + ".high/texts", "wb").write(b"".join(struct.pack("<i", len(t)) + t for _, t in high))
    print("the same:", "; ".join(f"{a} {e} {n}" for (a, e), n in sorted(same.items())), "; DIFFERENT", wrong, f"; {len(high)} with characters past U+FFFF drawn by the port alone"); return bool(wrong)
def high(path):
    a, b = open(path + ".high/texts", "rb").read(), open(path + ".high/answers", "rb").read(); i = j = ok = n = 0
    while i < len(a):
        t = a[i + 4:i + 4 + struct.unpack("<i", a[i:i + 4])[0]]; i += 4 + len(t); said = []
        for _ in range(6): k = struct.unpack(">i", b[j:j + 4])[0]; j += 4; said.append(b[j:j + max(k, 0)]); j += max(k, 0)
        n += 1; ok += t in (said[0], said[2])
    print(f"of those, ZXing reads {ok} of {n} back as they were"); return ok != n
def times(lib, path, java):
    from port import Port
    q = Port(lib); m = []
    for l, w, t in load(path):
        d = []
        for _ in range(9): s = time.perf_counter_ns(); q.draw(t, l, w); d.append(time.perf_counter_ns() - s)
        m.append(sorted(d)[4])
    m = np.array(m, "f8"); t = np.array(open(java).read().split(), "f8"); r = m / t; print(f"drawing: all {m.sum() / t.sum():.2f} of the original's time ({m.sum() / 1e6:.1f} ms, {t.sum() / 1e6:.1f} ms), middle {np.median(r):.2f}, slower on {(r > 1).sum()} of {len(r)}"); return bool(m.sum() > t.sum())
if sys.argv[1] == "make": make(int(sys.argv[2]), int(sys.argv[3]), sys.argv[4])
else: sys.exit({"check": check, "time": times, "high": high}[sys.argv[1]](*sys.argv[2:]))
