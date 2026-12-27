# speed.py OUT PICTURES [PIN]: each call's time on each picture, the port's
# against the original's after warming up, one after the other on one machine.
import subprocess, sys
import numpy as np
from port import Port
out, d = sys.argv[1:3]; KIND = ["camera", "Android picture", "desktop picture", "all codes", "licence", "key picture"]
java = subprocess.run(["java", "-Xmx2g", "-cp", f"{out}/zx.jar:{out}/original.jar", "com.vulti.checks.MainKt", "time", d + "/some"], capture_output=True, text=True, check=True).stdout
q = Port(out + "/libzxing.so"); ps = []
for f in open(d + "/some").read().split(): a = np.fromfile(f, "u1"); w, h = (int(v) for v in a[:8].view("<i4")); ps.append((a[8:].copy(), w, h))
bad = 0
for line in java.splitlines():
    k, *t = line.split(); t = np.array(t, "f8"); k = int(k); m = np.array([np.median(q.timed(k, *p, 15)) for p in ps]); r = m / t
    print(f"{KIND[k]}: all {m.sum() / t.sum():.2f} of the original's time ({m.sum() / 1e6:.1f} ms, {t.sum() / 1e6:.1f} ms); each picture: middle {np.median(r):.2f}, worst {r.max():.2f}, slower on {(r > 1).sum()} of {len(r)}"); s = np.argsort(-r)[:3]; print("  slowest:", *(f"{ps[i][1]}x{ps[i][2]} {m[i] / 1e3:.0f} us against {t[i] / 1e3:.0f}" for i in s), sep="; "); bad |= m.sum() > t.sum()
sys.exit(bool(bad))
