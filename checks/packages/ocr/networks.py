# networks.py APP LIB SEED COUNT: both networks' numbers against the real ONNX
# Runtime's, on noise, on photos' own pixels and on flat pictures, in many sizes.
# The limit for `find`: the original is up to 1.7e-4 from ITSELF when it reads the
# same network from det.onnx in place of det.ort (reports/packages/ocr.md).
import sys
import numpy as np, onnxruntime as ort
from port import Port
app, seed, count = sys.argv[1], int(sys.argv[3]), int(sys.argv[4]); q = Port(sys.argv[2], app); g = np.random.default_rng(seed)
o = ort.SessionOptions(); o.intra_op_num_threads = 2; s = {k: ort.InferenceSession(bytes(m), o, providers=["CPUExecutionProvider"]) for k, m in (("find", q.find), ("read", q.read))}
import io; from PIL import Image
pic = Image.open(app + "/android/vault/src/androidTest/assets/sample.jpg"); bad = 0
for name, model, far in (("find", q.find, 5e-4), ("read", q.read, 1e-4)):
    most = 0.0; mean = []; numbers = 0; top = 0
    for n in range(count):
        w, h = (int(g.integers(1, 31)) * 32, int(g.integers(1, 31)) * 32) if name == "find" else (int(g.choice([1, 2, 3, 7, 8, 9, 16, 33, int(g.integers(1, 1601))])), 48)
        kind = n % 3
        if kind == 0: x = g.standard_normal((1, 3, h, w))
        elif kind == 1:
            a, b = g.integers(0, 900), g.integers(0, 500); x = np.asarray(pic.crop((a, b, a + g.integers(8, 960 - a + 1), b + g.integers(8, 600 - b + 1))).resize((w, h)), "f4").transpose(2, 0, 1)[None] / 127.5 - 1
        else: x = np.full((1, 3, h, w), g.uniform(-3, 3))
        x = np.ascontiguousarray(x, "f4")
        try: want = s[name].run(None, {"x": x})[0]
        except Exception: want = None
        got = q.network(model, x)
        if want is None or isinstance(got, int): bad += (want is None) != isinstance(got, int); numbers += 0; continue
        if got.size != want.size: bad += 1; print(name, w, h, "sizes", got.shape, want.shape); continue
        d = np.abs(got.ravel() - want.ravel()); numbers += d.size
        if d.size: most = max(most, d.max()); mean.append(d.mean())
        if name == "read" and want.size: top += int((got.reshape(want.shape).argmax(2) != want.argmax(2)).sum())
        if d.size and not d.max() < far: bad += 1; print(name, w, h, kind, "far", d.max())
    print(f"{name}: {count} inputs, {numbers} numbers, largest distance {most:.2e}, mean {np.mean(mean):.1e}" + (f", another best letter {top} times" if name == "read" else "") + f"; wrong {bad}", flush=True)
sys.exit(bool(bad))
