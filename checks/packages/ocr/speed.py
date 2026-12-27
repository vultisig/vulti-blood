# speed.py APP LIB PHOTOS: the port against the real ONNX Runtime, turn about
# in one process, on as many threads as BLOOD_THREADS says for both.
# The networks alone; then whole photos: for the original only its networks'
# time is counted (the same boxes, one word after another, as the app does
# it), nothing for its Kotlin; for the port everything.
import glob, os, sys, time
import numpy as np, onnxruntime as ort
from port import Port
app = sys.argv[1]; q = Port(sys.argv[2], app); n = int(os.environ["BLOOD_THREADS"]); o = ort.SessionOptions(); o.intra_op_num_threads = n
s = {k: ort.InferenceSession(bytes(m), o, providers=["CPUExecutionProvider"]) for k, m in (("find", q.find), ("read", q.read))}; g = np.random.default_rng(1)
def orig(k, x): a = time.perf_counter(); s[k].run(None, {"x": x}); return 1e3 * (time.perf_counter() - a)
def say(what, b, a): b, a = np.array(b), np.array(a); print(f"{n} threads, {what}: port {np.median(b):.1f} ms, original {np.median(a):.1f} ms, ratio {np.median(b / a):.2f} (middle half {np.percentile(b / a, 25):.2f} to {np.percentile(b / a, 75):.2f})", flush=True)
for k, m, h, w, r in (("find", q.find, 608, 960, 9), ("find", q.find, 960, 736, 7), ("read", q.read, 48, 64, 40), ("read", q.read, 48, 160, 30), ("read", q.read, 48, 320, 20), ("read", q.read, 48, 960, 8)):
    x = np.ascontiguousarray(g.standard_normal((1, 3, h, w)), "f4"); a, b = [], []
    for _ in range(r): b.append(np.median(q.timed(m, x, 4)[1:])); a.append(np.median([orig(k, x) for _ in range(4)][1:]))
    say(f"{k} {w} x {h}", b, a)
a, b, c = [], [], []
for f in sorted(glob.glob(sys.argv[3] + "/*.raw"))[:16]:
    v = np.fromfile(f, "u1"); w, h = (int(i) for i in v[:8].view("<i4")); px = v[8:]; z = 960 / max(w, h); nw, nh = (max(32, int(i * z) // 32 * 32) for i in (w, h))
    from PIL import Image
    x = np.ascontiguousarray(np.asarray(Image.fromarray(px.reshape(h, w, 4)[:, :, :3]).resize((nw, nh)), "f4").transpose(2, 0, 1)[None] / 127.5 - 1)
    p = s["find"].run(None, {"x": x})[0]; bx = q.boxes(np.ascontiguousarray(p.ravel()), nw, nh).reshape(-1, 4) * [w / nw, h / nh, w / nw, h / nh]
    ws = [min(max(int((min(w, c) - max(0, d)) * 48 / (min(h, e) - max(0, f2))), 1), 1600) for d, f2, c, e in bx if min(w, c) - max(0, d) >= 4 and min(h, e) - max(0, f2) >= 4]; xs = [np.ones((1, 3, 48, i), "f4") for i in ws]
    ta, tb = [], []
    for _ in range(3): t = q.lines_timed(px, w, h, 1); c.append(t[0]); tb.append(t[1]); ta.append(orig("find", x) + sum(orig("read", i) for i in xs))
    a.append(np.median(ta)); b.append(np.median(tb))
say(f"whole photos ({len(a)})", b, a)
t = []
for _ in range(9): z = time.perf_counter(); [ort.InferenceSession(bytes(m), o, providers=["CPUExecutionProvider"]) for m in (q.find, q.read)]; t.append(1e3 * (time.perf_counter() - z))
say("reading both model files, once in the app's life", c[:9], t)
