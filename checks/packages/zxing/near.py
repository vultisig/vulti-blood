# near.py FOUND OUT SEED COUNT: pictures near one that stopped the port (a fuzzer's `modules` input, checks/fuzz/found):
# some of its squares turned over, other sizes; the first is itself. Their grids often run to infinity.
import os, sys
import numpy as np
d = np.fromfile(sys.argv[1], "u1"); out = sys.argv[2]; g = np.random.default_rng(int(sys.argv[3])); os.makedirs(out, exist_ok=True); names = []
w = 1 + int(d[1]) % 180; bits = np.unpackbits(d[3:], bitorder="little"); h = min(len(bits) // w, 180); m = bits[:w * h].reshape(h, w)
for n in range(int(sys.argv[4])):
    a = m.copy(); big = 1 + int(d[2]) % 4 if n == 0 else int(g.integers(1, 5)); k = 0 if n == 0 else int(g.choice([1, 2, 4, 8, 30])); a[g.integers(0, h, k), g.integers(0, w, k)] ^= 1
    if n % 3 == 2: a = np.roll(a, g.integers(-3, 4, 2), (0, 1))
    if n % 7 == 3: a = a.T
    a = 255 - 255 * np.kron(np.pad(a, 4), np.ones((big, big), "u1")); f = f"{out}/{n:05d}.raw"; names.append(f)
    open(f, "wb").write(np.array(a.shape[::-1], "<i4").tobytes() + np.repeat(a.ravel(), 4).astype("u1").tobytes())
open(out + "/list", "w").write("\n".join(names) + "\n")
