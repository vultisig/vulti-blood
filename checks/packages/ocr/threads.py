# threads.py APP LIB: the same bits on any number of threads.
import hashlib, os, subprocess, sys
if len(sys.argv) == 4:
    import numpy as np
    from port import Port
    q = Port(sys.argv[2], sys.argv[1]); g = np.random.default_rng(5); h = hashlib.sha256()
    for m, sizes in ((q.find, [(608, 960), (32, 960), (352, 352), (960, 64)]), (q.read, [(48, 320), (48, 7), (48, 1600)])):
        for a, b in sizes: h.update(q.network(m, g.standard_normal((1, 3, a, b))).tobytes())
    print(h.hexdigest()); sys.exit()
a = [subprocess.run([sys.executable, *sys.argv, "x"], env={**os.environ, "BLOOD_THREADS": str(t)}, capture_output=True, text=True).stdout for t in (1, 2, 3, 4, 7)]
print("threads 1, 2, 3, 4, 7:", "the same bits" if len(set(a)) == 1 and len(a[0]) == 65 else f"DIFFERENT {a}"); sys.exit(len(set(a)) != 1)
