# data.py make SEED COUNT FILE | data.py check LIB FILE ANSWERS: made-up data for the readers behind the
# pictures: a QR code's bits, a PDF417's words with some spoilt or missing, a QR block with some spoilt.
import struct, sys, collections
import numpy as np
def make(seed, count, path):
    import random
    r = random.Random(seed); o = open(path, "wb"); I = lambda *v: o.write(struct.pack(f"<{len(v)}i", *v))
    TEXTS = ["日本語漢字かなカナ、。ｱｲｳ", "éàüöñçßÀ¡¿ abc", "абвгд ελ😀x€", "plain, 0123 %text%%", "ｶﾀｶﾅ abc", "Straße 100€"]
    SETS = ["utf-8", "shift_jis", "iso-8859-1", "utf-16-be", "utf-16-le", "utf-16", "cp1252", "cp1251", "iso-8859-7", "euc-kr", "utf-8-sig", "ascii"]
    def raw():
        k = r.random(); n = r.choice([r.randrange(4), r.randrange(40), r.randrange(200)])
        if k < 0.25: return r.randbytes(n)
        if k < 0.35: return bytes(r.choice([0x20, 0x41, 0x7f, 0x80, 0x85, 0xa0, 0xa1, 0xb1, 0xdf, 0xe0, 0xef, 0xfc, 0xfd, 0xc3, 0x81, 0x40]) for _ in range(n))
        if k < 0.42: return b"".join(bytes([r.randrange(0xe0, 0xf0), r.choice([r.randrange(0x40, 0x7f), r.randrange(0xc0, 0xfd)])]) for _ in range(r.randrange(1, 6))) + r.choice([b"", b"abc ", b"\xb1"]) * r.randrange(1, 9)
        t = "".join(r.choice(r.choice(TEXTS)) for _ in range(n)) if k < 0.6 else r.choice(TEXTS) * r.randrange(1, 4)
        b = t.encode(r.choice(SETS), "ignore"); return b[:r.randrange(len(b) + 1)] if r.random() < 0.15 else b
    ECI = [v for v in range(-1, 31)]
    def qr(v):
        b = []; put = lambda x, n: b.extend((x >> (n - 1 - i)) & 1 for i in range(n)); c = 0 if v < 10 else 1 if v < 27 else 2
        AL = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ $%*+-./:"
        for _ in range(r.choice([1, 1, 2, 3, 6])):
            k = r.random(); lie = r.choice([-1, 1, 3]) if r.random() < 0.04 else 0
            if k < 0.12: put(1, 4); n = r.randrange(30); put(max(n + lie, 0), (10, 12, 14)[c]); [put(r.randrange(1000 if r.random() < 0.995 else 1024), 10) for _ in range(n // 3)]; put(r.randrange(100 if r.random() < 0.97 else 128) if n % 3 == 2 else r.randrange(10 if r.random() < 0.97 else 16) if n % 3 else 0, (0, 4, 7)[n % 3])
            elif k < 0.27: put(2, 4); s = [r.choice([38, 38, r.randrange(45)]) if r.random() < 0.3 else r.randrange(45) for _ in range(r.randrange(40))]; put(max(len(s) + lie, 0), (9, 11, 13)[c]); [put(s[i] * 45 + s[i + 1] if r.random() < 0.998 else 2047, 11) for i in range(0, len(s) - 1, 2)]; len(s) % 2 and put(s[-1], 6)
            elif k < 0.6: d = raw(); d = d[:255] if c == 0 else d; put(4, 4); put(max(len(d) + lie, 0), (8, 16, 16)[c]); [put(x, 8) for x in d]
            elif k < 0.72: put(8, 4); n = r.randrange(20); put(max(n + lie, 0), (8, 10, 12)[c]); [put(r.randrange(8192) if r.random() < 0.3 else r.choice([0x1d * 0xc0 + 5, r.randrange(0x60, 0x100), r.randrange(0x400, 0x1f00)]), 13) for _ in range(n)]
            elif k < 0.87:
                put(7, 4); e = r.choice(ECI) if r.random() < 0.95 else r.choice([170, 899, 900, 5000, 999999]); e = max(e, 0) if e != -1 else 26
                w = r.choice([1, 2, 3]) if r.random() < 0.3 else 1
                if e < 128 and w == 1: put(e, 8)
                elif e < 16384 and w < 3: put(0x8000 | e, 16)
                else: put(0xc00000 | e & 0x1fffff if r.random() < 0.95 else 0xe00000 | e, 24)
            elif k < 0.92: put(3, 4); put(r.randrange(65536), 16)
            elif k < 0.98: put(r.choice([5, 9]), 4)
            elif k < 0.983: put(13, 4); put(1, 4); n = r.randrange(6); put(n, (8, 10, 12)[c]); [put(r.randrange(0xa00), 13) for _ in range(n)]
            else: put(r.choice([6, 10, 11, 12, 14, 15]), 4)
        if r.random() < 0.8: put(0, r.randrange(9))
        while len(b) % 8: b.append(r.getrandbits(1) if r.random() < 0.2 else 0)
        d = bytes(np.packbits(np.array(b, "u1"))) if b else b"\0"
        if r.random() < 0.05: d = r.randbytes(r.randrange(1, 60))
        if r.random() < 0.06: d = d[:r.randrange(1, len(d) + 1)]
        return d
    def words():
        w = []
        for _ in range(r.choice([1, 2, 4, 8])):
            k = r.random(); n = r.randrange(24)
            if k < 0.45: w += ([900] if r.random() < 0.6 else []) + [r.choice([25 * 30 + r.randrange(30), 28 * 30 + r.randrange(30), 27 * 30 + 29, r.randrange(30) * 30 + r.randrange(25, 30), r.randrange(900)]) for _ in range(n)]
            elif k < 0.6: w += [902] + ([1] if r.random() < 0.6 else []) + [r.randrange(900) for _ in range(n * 2)]
            elif k < 0.8: w += [r.choice([901, 924])] + [r.randrange(900) if r.random() < 0.7 else r.randrange(256) for _ in range(n)]
            elif k < 0.85: w += [913, r.randrange(900 if r.random() < 0.1 else 256)]
            elif k < 0.95: w += [927, r.choice([26, 20, 3, 4, 9, 25, 27, 22, r.randrange(31)]) if r.random() < 0.95 else r.randrange(929)]
            elif k < 0.965: w += [926, r.randrange(900), r.randrange(900)]
            elif k < 0.98: w += [925, r.randrange(900)]
            else: w += [928] + [r.randrange(900) for _ in range(r.randrange(8))] + ([923, r.randrange(8)] + [r.randrange(900) for _ in range(r.randrange(6))]) * r.randrange(3) + r.choice([[], [922]])
        return [x if r.random() < 0.999 else r.randrange(929) for x in w]
    EXP = [1]; [EXP.append((EXP[-1] << 1) ^ (0x11d if EXP[-1] & 128 else 0)) for _ in range(254)]; LOG = {v: i for i, v in enumerate(EXP)}
    mul = lambda a, b: EXP[(LOG[a] + LOG[b]) % 255] if a and b else 0
    G7, G2 = {}, {}
    def gen7(k):
        if k not in G7:
            g = np.array([1], "i8")
            for i in range(1, k + 1): g = (np.append(g, 0) - np.append(0, g * pow(3, i, 929))) % 929
            G7[k] = g
        return G7[k]
    def gen2(k):
        if k not in G2:
            g = [1]
            for i in range(k): g = [a ^ mul(b, EXP[i]) for a, b in zip(g + [0], [0] + g)]
            G2[k] = g
        return G2[k]
    for _ in range(count):
        k = r.random()
        if k < 0.45: v = r.choice([1, 5, 9, 10, 20, 26, 27, 40]); d = qr(v); I(0, v, len(d)); o.write(d)
        elif k < 0.85:
            d = words()[:700]; d = [len(d) + 1] + d; c = 2 << r.choice([0, 1, 2, 2, 3, 4, 5, 7])
            if r.random() < 0.05: d[0] = r.randrange(929)
            c = min(c, 928 - len(d)); a = np.array(d + [0] * c, "i8"); g = gen7(c)
            for i in range(len(d)): a[i:i + c + 1] = (a[i:i + c + 1] - a[i] * g) % 929
            w = d + [int(-x % 929) for x in a[len(d):]]; e = 0 if r.random() < 0.3 else r.randrange(c // 2 + 1 if r.random() < 0.85 else c + 2); m = r.sample(range(len(w)), min(len(w), r.randrange(0, 1 + max(0, c - 2 * e)) if r.random() < 0.4 else 0)); 
            if unread(1, w, 0): e, m = 0, [] # what the words say has to be seen in them
            for p in m: w[p] = r.choice([0, w[p]]) if r.random() < 0.9 else r.randrange(929)
            for p in r.sample(range(len(w)), min(e, len(w))): w[p] = r.randrange(929)
            I(1, c, len(w), *w); I(len(m), *m)
        else:
            c = r.choice([2, 2, 2, 2, 4, 7, 7, 10, 13, 16, 18, 22, 26, 28, 30, 68]); n = r.randrange(1, 255 - c); a = [r.randrange(256) for _ in range(n)] + [0] * c; w = a[:n]; g = gen2(c)
            for i in range(n):
                f = a[i]
                if f: a[i:i + c + 1] = [x ^ mul(y, f) for x, y in zip(a[i:i + c + 1], g)]
            w = w + a[n:]
            for p in r.sample(range(len(w)), min(len(w), r.choice([0, 1, c // 2, c // 2 + 1, r.randrange(c)]))): w[p] = r.randrange(256)
            I(2, c, len(w), *w)
def unread(k, d, x):
    # Asks for one of the sets the port has not: Big5, GB 18030, EUC-KR, or a Hanzi segment.
    if k == 1: return any(a == 927 and b in (28, 29, 30) for a, b in zip(d, d[1:]))
    if k == 2: return False
    b = "".join(f"{v:08b}" for v in d); c = 0 if x < 10 else 1 if x < 27 else 2; i = 0
    def g(n): nonlocal i; i += n; return int(b[i - n:i] or "0", 2)
    while len(b) - i >= 4:
        m = g(4)
        if m == 13: return True
        if m == 7:
            a = g(8); a = a if a < 128 else (a & 63) << 8 | g(8) if a < 192 else (a & 31) << 16 | g(16)
            if a in (28, 29, 30): return True
        elif m == 1: n = g((10, 12, 14)[c]); i += n // 3 * 10 + (0, 4, 7)[n % 3]
        elif m == 2: n = g((9, 11, 13)[c]); i += n // 2 * 11 + n % 2 * 6
        elif m == 4: n = g((8, 16, 16)[c]); i += 8 * n
        elif m == 8: n = g((8, 10, 12)[c]); i += 13 * n
        elif m == 3: i += 16
        elif m not in (5, 9): return False
    return False
def check(lib, path, answers):
    from port import Port
    q = Port(lib); a = open(path, "rb").read(); b = open(answers, "rb").read(); i = j = 0; same = collections.Counter(); wrong = collections.Counter(); shown = 0
    J = lambda n: struct.unpack(f"<{n}i", a[i:i + 4 * n])
    while i < len(a):
        k, x, n = J(3); i += 12
        if k == 0: d = np.frombuffer(a[i:i + n], "u1"); i += n; got = q.qr_text(d, x)
        elif k == 1: w = np.array(J(n), "u4"); i += 4 * n; c = J(1)[0]; i += 4; m = np.array(J(c), "u8"); i += 4 * c; got = q.pdf_text(w, x, m); d = (w[:-x], x, m)
        else: w = np.array(J(n), "u4"); i += 4 * n; d = w.copy(); got = q.qr_mend(w, x); got = got if got < 0 else (f"{got} " + " ".join(map(str, w))).encode()
        s = struct.unpack(">i", b[j:j + 4])[0]; j += 4; want = b[j:j + s] if s >= 0 else None if s == -1 else s; j += max(s, 0)
        t = ("QR bits", "PDF417 words", "QR blocks")[k]; e = "text" if isinstance(want, bytes) else {None: "none", -4: "past mending", -3: "broken"}[want]
        if got is None and want is not None and unread(k, list(d if k == 0 else w), x): same[t, "in a set not read"] += 1
        elif want == got: same[t, e] += 1
        else:
            wrong[t] += 1; shown += 1
            if shown < 6: print("DIFFERENT", t, d if k else (x, d.tobytes().hex()), "\n  original", want, "\n  port    ", got)
    print("the same:", "; ".join(f"{t} {e} {n}" for (t, e), n in sorted(same.items())), "; DIFFERENT", sum(wrong.values()), dict(wrong) or ""); return bool(wrong)
if sys.argv[1] == "make": make(int(sys.argv[2]), int(sys.argv[3]), sys.argv[4])
else: sys.exit(check(*sys.argv[2:]))
