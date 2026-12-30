#!/usr/bin/env python3
"""secrets.py IROH_CHECK IROH_RELAY: how often a node's private key is in the program's memory: while it runs, after it has ended, and with a
relay that is lost and dialled anew. Run it by loopback.sh as root. The key is one of this test, and none of its bytes are printed."""
import os, re, sys, time
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from node import *
Blood.program, Relay.program = (os.path.abspath(p) for p in sys.argv[1:3])
def there(pid, what):
    n, where = 0, []
    maps = [l.split() for l in open(f"/proc/{pid}/maps")]
    with open(f"/proc/{pid}/mem", "rb") as m:
        for l in maps:
            if l[1][0] != "r" or l[-1] in ("[vvar]", "[vsyscall]"): continue
            a, b = (int(x, 16) for x in l[0].split("-"))
            try: m.seek(a); d = m.read(b - a)
            except OSError: continue
            k = d.count(what)
            if k: n += k; where.append(l[-1] if len(l) > 5 else "anonymous")
    return n, where
key = os.urandom(32); r = Relay(4400); time.sleep(0.4); bad = 0
a, b = Blood([r.url], key="new"), Blood([r.url], key="new")
n = a("start " + key.hex()); a.node = n; to = b.address(); a.address()
for _ in range(5): c, d = a.dial(to), b.accept(0); a.end(c); b.end(d)
runs = there(a.p.pid, key); r.down(); time.sleep(1); r.up(); time.sleep(4)
again = there(a.p.pid, key)
c, d = a.dial(to), b.accept(0); a.end(c); b.end(d); more = there(a.p.pid, key)
a.end(n); time.sleep(2.5); left = there(a.p.pid, key)
print("the key itself: runs, 5 dials:", runs, " after a lost relay:", again, " another dial:", more, " ended:", left, flush=True)
os._exit(1 if left[0] else 0)
