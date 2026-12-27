# read.py LIB PICTURES: the port against what the original wrote.
import struct, sys, collections
import numpy as np
from port import Port
q = Port(sys.argv[1]); b = open(sys.argv[2] + "/answers", "rb").read(); i = 0; same = collections.Counter(); found = collections.Counter(); wrong = []; other = 0
KIND = ["camera", "Android picture", "desktop picture", "all codes", "licence", "key picture"]
for f in open(sys.argv[2] + "/list").read().split():
    a = np.fromfile(f, "u1"); w, h = (int(v) for v in a[:8].view("<i4")); px = a[8:]
    for k in range(6):
        n = struct.unpack(">i", b[i:i + 4])[0]; i += 4
        if n == -9: other += 1; continue
        want = None if n < 0 else b[i:i + max(n, 0)]; i += max(n, 0); got = q.read(k, px, w, h)
        if got == want: same[k] += 1; found[k] += bool(want)
        else: wrong.append((f, k, want, got))
for f, k, want, got in wrong[:6]: print("DIFFERENT", f, KIND[k], "\n  original", want, "\n  port    ", got)
print("; ".join(f"{KIND[k]}: {same[k]} the same, {found[k]} with a text" for k in range(6)) + f"; {other} Android pictures where the original read a code of a kind not ported"+ f"; DIFFERENT {len(wrong)} {dict(collections.Counter(KIND[w[1]] for w in wrong)) if wrong else ''}"); sys.exit(bool(wrong))
