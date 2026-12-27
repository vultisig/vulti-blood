# left.py APP LIB PHOTO: after a photo is read, is what was read, or a run of
# its pixels, still anywhere in the process's memory? (The caller's own photo
# and answer are wiped first.) LEFT=1 looks for the caller's, left unwiped:
# the search must find those.
import os, re, sys
import numpy as np
from port import Port, p
q = Port(sys.argv[2], sys.argv[1]); b = np.fromfile(sys.argv[3], "u1"); w, h = (int(v) for v in b[:8].view("<i4")); px = b[8:].copy()
rows = np.random.default_rng(1).integers(0, h // 2 * 2, 24); marks = []
# Python leaves its own copies in freed memory, so none is made in the clear.
for y in rows:
    r = px[4 * w * y:4 * w * (y + 1)].reshape(w, 4)[:, :3] ^ 0x5a; s = int(np.abs(np.diff(r.astype(int), axis=0)).sum(1)[:w - 12].argmax()); marks.append(r[s:s + 12].tobytes())
if w % 2 == 0 and h % 2 == 0 and max(w, h) > 1920: # The first smaller copy: means of two by two (worked in 16 bits).
    for y in rows // 2:
        f = lambda k: px[4 * w * (2 * y + k):4 * w * (2 * y + k + 1)].reshape(w, 4)[:, :3].astype("u2"); a = f(0) + f(1); r = (((a[::2] + a[1::2] + 2) >> 2) ^ 0x5a).astype("u1")
        s = int(np.abs(np.diff(r.astype(int), axis=0)).sum(1)[:w // 2 - 12].argmax()); marks.append(r[s:s + 12].tobytes())
n = q._lines(*p(q.find), *p(q.read), *p(q.dict), *p(px), w, h, *p(q.out)); ends = [-1, *np.flatnonzero(q.out[:n] == 10), n]
lines = [(q.out[a + 1:b] ^ 0x5a).tobytes() for a, b in zip(ends, ends[1:]) if b - a > 8]
lines += [l[16:] for l in lines if len(l) > 24] # The allocator writes over a freed block's first sixteen bytes.
keep = os.environ.get("LEFT"); rgb = np.ascontiguousarray(px.reshape(-1, 4)[:, :3]) if keep else None
if not keep: q.out[:] = 0
b[:] = 0; px[:] = 0
import gc; gc.collect(); found = [0, 0]; mem = open("/proc/self/mem", "rb", 0)
for l in open("/proc/self/maps"):
    a, z = (int(v, 16) for v in l.split()[0].split("-"))
    if "rw" not in l.split()[1] or "[v" in l: continue
    while a < z:
        mem.seek(a); d = np.frombuffer(mem.read(min(z - a, 1 << 26)), "u1") ^ 0x5a; t = d.tobytes(); a += len(t) or z
        # Held only turned about, so that the search does not find itself.
        for k, ms in enumerate((lines, marks)): found[k] += sum(m in t for m in ms)
print(f"of {len(lines)} lines read, {found[0]} found; of {len(marks)} runs of pixels, {found[1]} found"); sys.exit(any(found) != bool(keep))
