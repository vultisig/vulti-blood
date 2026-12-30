#!/usr/bin/env python3
"""speed.py IROH_CHECK LIBVULTI_NET IROH_RELAY [ROUNDS]: how long 16 MiB take between two nodes through the real relay on this machine, the
connection apart; the median of the rounds, in ms. Run it by loopback.sh in an empty folder, with nothing beside it."""
import os, statistics, subprocess, sys, threading, time
sys.dont_write_bytecode = True
here = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, here)
import node
from node import *
Blood.program, Released.lib, Relay.program = (os.path.abspath(p) for p in sys.argv[1:4])
rounds, N = int(sys.argv[4]) if len(sys.argv) > 4 else 5, 16 << 20
data = pattern(N, 1); node.pattern = lambda n, seed, at=0: data
if not os.path.exists("certs"): os.mkdir("certs"); subprocess.run(["sh", here + "/../relay/certs.sh", "certs"], check=True)
def one(a, b, c, d):
    out = []; t = time.time()
    w = threading.Thread(target=lambda: a.write(c, N, 1)); w.start(); r = b.read(d, N, 1); t = time.time() - t; w.join()
    assert r.startswith("right"), r
    return t * 1000
for what, r, ca in (("http", Relay(4300), ""), ("https", Relay(4310, os.path.abspath("certs")), "certs/ca.pem")):
    time.sleep(0.4)
    for A, B in ((Blood, Blood), (Released, Released), (Blood, Released), (Released, Blood)):
        a, b = (X([r.url], ca, **(dict(relay_only=True) if X is Released else {})) for X in (A, B)); to = b.address(); a.address(); up, ts = [], []
        for _ in range(rounds):
            t = time.time(); c = a.dial(to); up.append((time.time() - t) * 1000); d = b.accept(0); ts.append(one(a, b, c, d)); a.end(c); b.end(d)
        a.close(); b.close()
        print(f"{what}: {A.__name__} to {B.__name__}: dial {statistics.median(up):.0f} ms, 16 MiB {statistics.median(ts):.0f} ms ({min(ts):.0f} to {max(ts):.0f})", flush=True)
    r.down()
os._exit(0)
