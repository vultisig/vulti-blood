# lines.py APP LIB PHOTOS: the port against what lines.sh had the app write.
import glob, sys
import numpy as np
from port import Port
q = Port(sys.argv[2], sys.argv[1]); same = lines = empty = 0; wrong = []
for f in sorted(glob.glob(sys.argv[3] + "/*.raw")):
    b = np.frombuffer(open(f, "rb").read(), "u1"); w, h = (int(v) for v in b[:8].view("<i4"))
    a = q.lines(b[8:], w, h); k = open(f + ".kotlin", "rb").read()
    if a == k: same += 1; lines += len(k.split(b"\n")) if k else 0; empty += not k
    else: wrong.append((f, k, a))
for f, k, a in wrong[:5]: print("DIFFERENT", f, "\n  app ", k, "\n  port", a)
print(f"photos the same {same}, with {lines} lines, {empty} of them with none; different {len(wrong)}")
sys.exit(bool(wrong))
