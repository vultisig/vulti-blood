# hostile.py LIB SEED COUNT: sizes that lie, empty and odd buffers, noise and half-codes: never a trap,
# never bytes past what was given (both ends of every buffer touch an unreadable page).
import ctypes as C, mmap, sys
import numpy as np
from port import Port
q = Port(sys.argv[1]); g = np.random.default_rng(int(sys.argv[2])); libc = C.CDLL(None); libc.mprotect.argtypes = [C.c_void_p, C.c_size_t, C.c_int]
SIZE = 1 << 23; m = mmap.mmap(-1, SIZE + 8192); base = C.addressof(C.c_char.from_buffer(m)); a = np.frombuffer(m, "u1"); libc.mprotect(base, 4096, 0); libc.mprotect(base + 4096 + SIZE, 4096, 0)
n = {}; BIG = [0, 1, 2, 3, 16384, 16385, 2 ** 31, 2 ** 32, 2 ** 62, 2 ** 63, 2 ** 64 - 1]
for i in range(int(sys.argv[3])):
    k = int(g.integers(0, 6)); w, h = (int(v) for v in g.integers(1, 260 if i % 3 else 60, 2)); each = 1 if k == 0 else 4; s = w + (int(g.integers(0, 9)) if k == 0 else 0); size = s * h * each
    d = a[4096 + SIZE - size:4096 + SIZE] if i % 2 else a[4096:4096 + size]; t = g.random(); kind = "noise"
    if t < 0.3: d[:] = g.integers(0, 256, size)
    elif t < 0.6:
        u = int(g.integers(1, 9)); f = np.kron(g.integers(0, 2, (h // u + 1, w // u + 1)), np.ones((u, u), "u1"))[:h, :w].astype("u1")
        for _ in range(int(g.integers(0, 6))): # corner squares, start patterns
            y, x = (int(v) for v in g.integers(0, 200, 2)); p = np.pad(np.pad(np.ones((3, 3), "u1"), 1), 1, constant_values=1) if g.random() < 0.6 else np.tile(np.repeat([1, 0, 1, 0, 1, 0, 1, 0], [8, 1, 1, 1, 1, 1, 1, 3]).astype("u1"), (60, 1)); p = np.kron(p, np.ones((u, u), "u1")); r = f[y:y + p.shape[0], x:x + p.shape[1]]; r[:] = p[:r.shape[0], :r.shape[1]]
        f = 255 - 255 * f; full = np.zeros((h, s), "u1"); full[:, :w] = f; d[:] = full.ravel() if k == 0 else np.repeat(f.ravel(), 4); kind = "patterns"
    elif t < 0.7: d[:] = int(g.integers(0, 256)); kind = "one colour"
    else: kind = "sizes that lie"; w, h, s = (int(g.choice(BIG)) if g.random() < 0.5 else v + int(g.integers(-2, 3)) if v > 2 else v for v in (w, h, s)); size = int(g.integers(0, size + 1)) if g.random() < 0.5 else size
    r = q._read(k, d.ctypes.data, size, s, w, h, q.out.ctypes.data, int(g.choice([0, 1, 20, 65536]))); q._t(0); n[kind] = n.get(kind, 0) + 1
    if i % 4 == 0:
        c = int(g.integers(0, 300)); words = g.integers(0, 1000 if i % 8 else 929, c).astype("u4"); miss = g.integers(0, 320, int(g.integers(0, 9))).astype("u8")
        for r in (lambda: q.qr_text(g.integers(0, 256, c).astype("u1"), int(g.choice([0, 1, 40, 41, 2 ** 40]))), lambda: q.pdf_text(words, int(g.choice([0, 1, 2, 8, c, 512, 2 ** 40])), miss), lambda: (lambda t, o: q._draw(t.ctypes.data, t.size, int(g.integers(0, 6)), int(g.integers(0, 3)), q.out.ctypes.data, o))(g.integers(0, 256 if i % 8 else 128, c * (1 if i % 16 else 12)).astype("u1"), int(g.choice([0, 400, 65536]))), lambda: q.qr_mend(words & 511 if i % 8 else words & 255, int(g.choice([0, 1, 10, c, 2 ** 40])))): r(); q._t(0); n["data"] = n.get("data", 0) + 1
print("no trap:", "; ".join(f"{k} {v}" for k, v in sorted(n.items())))
