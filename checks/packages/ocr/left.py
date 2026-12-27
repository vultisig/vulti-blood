# left.py APP LIB PHOTO: after a photo is read, is what was read, or a run of
# its pixels, still anywhere in the process's memory? (The caller's own photo
# and answer are wiped first.) LEFT=1 looks for the caller's, left unwiped:
# the search must find those.
import os, re, sys
import numpy as np
from port import Port
q = Port(sys.argv[2], sys.argv[1]); b = np.fromfile(sys.argv[3], "u1"); w, h = (int(v) for v in b[:8].view("<i4")); px = b[8:].copy()
hide = lambda a: bytes(np.frombuffer(bytes(a), "u1") ^ 0x5a)
rows = np.random.default_rng(1).integers(0, h, 40); marks = []
for y in rows:
    r = px[4 * w * y:4 * w * (y + 1)].reshape(w, 4)[:, :3]; s = int(np.abs(np.diff(r.astype(int), axis=0)).sum(1)[:w - 12].argmax()); marks.append(hide(np.ascontiguousarray(r[s:s + 12]).tobytes()))
n = q.lines(px, w, h); lines = [hide(l) for l in n.split(b"\n") if len(l) > 7]; del n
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
