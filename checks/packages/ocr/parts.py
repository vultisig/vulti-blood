# parts.py APP OUT SEED COUNT [LIB]: the parts between the networks (boxes, letters,
# lines) on random cases, against the app's own functions.
import os, struct, subprocess, sys
import numpy as np
from port import Port
app, out, seed, count = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4])
q = Port(sys.argv[5] if len(sys.argv) > 5 else out + "/libocr.so", app); g = np.random.default_rng(seed); f = f"{out}/parts-{seed}"
known = b"\n".join([b"blank"] + bytes(q.dict).rstrip(b"\n").split(b"\n") + [b" "]); words = [b"A", b"VISA", b"4111", b"08/29", b"<<", b"x y", "é".encode(), b""]
cases, raw = [], bytearray()
i4 = lambda *v: struct.pack(f"<{len(v)}i", *v)
for _ in range(count):
    k = int(g.integers(3))
    if k == 0:
        w, h = (int(v) for v in g.integers(1, 90, 2)); m = np.zeros((h, w), "f4")
        for _ in range(int(g.integers(0, 9))):
            x, y = int(g.integers(w)), int(g.integers(h)); m[y:y + int(g.integers(1, 12)), x:x + int(g.integers(1, 40))] = g.choice([0.3, 0.30000004, 0.45, 0.5, 0.55, 0.9, 1.0])
        if g.random() < 0.5: m = np.where(g.random(m.shape) < 0.15, g.random(m.shape), m)
        m = np.ascontiguousarray(m, "f4").ravel(); cases.append((0, m, w, h)); raw += i4(0, w, h) + m.tobytes()
    elif k == 1:
        t, c = int(g.integers(0, 60)), int(g.choice([1, 2, 5, 97, 99])); m = g.random((t, c)).astype("f4") ** 8
        if g.random() < 0.6 and t: m[:, 0] = np.where(g.random(t) < 0.5, 1, m[:, 0]); m[1::2] = np.where(g.random((len(m[1::2]), 1)) < 0.5, m[::2][:len(m[1::2])], m[1::2])
        if g.random() < 0.2: m = np.round(m * 4) / 4
        m = np.ascontiguousarray(m, "f4").ravel(); cases.append((1, m, t, c)); raw += i4(1, t, c) + m.tobytes() + i4(len(known)) + known
    else:
        n = int(g.integers(0, 14)); at = []; ts = []; raw += i4(2, n)
        for _ in range(n):
            y = float(g.choice([10, 12, 14, 18, 30, 31, 50])) + float(g.integers(0, 3)) / 2; hh = float(g.choice([4, 10, 12.5, 20])); v = [float(g.integers(0, 9) * 10), y, y + hh]; t = words[int(g.integers(len(words)))]
            at += v; ts.append(t); raw += struct.pack("<3f", *v) + i4(len(t)) + t
        cases.append((2, np.array(at, "f4"), ts))
open(f, "wb").write(raw)
subprocess.run(["java", "-cp", out + "/paddle.jar", "com.vulti.app.MainKt", "parts", f, f + ".kotlin"], check=True, stderr=subprocess.DEVNULL)
b = open(f + ".kotlin", "rb").read(); i = 0; same = [0, 0, 0]; wrong = [0, 0, 0]; found = 0
def u(): global i; i += 4; return struct.unpack(">i", b[i - 4:i])[0]
def text(): global i; n = u(); i += n; return b[i - n:i]
for c in cases:
    if c[0] == 0:
        n = u(); want = b[i:i + 16 * n]; i += 16 * n; r = q.boxes(c[1], c[2], c[3]); ok = not isinstance(r, int) and r.astype(">f4").tobytes() == want; found += n
    elif c[0] == 1:
        want = text(), b[i:i + 4]; i += 4; r = q.letters(c[1], c[2], c[3], known); ok = r[0] == want[0] and struct.pack(">f", r[1]) == want[1]
    else: want = text(); r = q.group(c[1], c[2]); ok = r == want
    if ok: same[c[0]] += 1
    else:
        wrong[c[0]] += 1
        if sum(wrong) < 4: print("DIFFERENT", c[0], c[2:], want, r)
print(f"seed {seed}: boxes the same {same[0]} (with {found} boxes), letters {same[1]}, lines {same[2]}; different {wrong}")
sys.exit(any(wrong))
