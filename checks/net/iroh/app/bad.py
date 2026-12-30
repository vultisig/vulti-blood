#!/usr/bin/env python3
"""bad.py IROH_CHECK LIBVULTI_NET IROH_RELAY NETWORK [ROUNDS]: a session over a bad network to the relay, the port and the released app's library in all four
pairings. Both devices reach the relay by a front that makes the network bad; a lost TCP segment is to an app a stall, so stalls stand for loss. Run it by
loopback.sh in an empty folder; the networks may run beside each other. NETWORK:
  far    300 ms there and back to the relay        slow   1 Mbit/s and 100 ms        crawl  64 kbit/s and 200 ms
  lossy  60 ms, and 3 of 100 pieces stall for 0.2 to 0.9 s, with all behind them
  cut    every connection is reset after 1.5 to 4 s        hole   once, all connections go silent for good; new ones work. 0.3 s after
the start, and in each round 0.13 s later: the moment decides much. FROM: the first round's number."""
import os, random, socket, sys, threading, time
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from node import *
Blood.program, Released.lib, Relay.program = (os.path.abspath(p) for p in sys.argv[1:4])
what, rounds = sys.argv[4], int(sys.argv[5]) if len(sys.argv) > 5 else 3
#          one way s, bytes/s, stalls, cut, sizes there and back, seconds that are too long
NET = dict(far=(0.075, 0, 0, 0, 300_000, 30), slow=(0.025, 125_000, 0, 0, 150_000, 30), crawl=(0.05, 8_000, 0, 0, 10_000, 40), lossy=(0.015, 0, 0.03, 0, 300_000, 40),
           cut=(0.005, 60_000, 0, 1, 150_000, 40), hole=(0.005, 60_000, 0, 0, 100_000, 40))
delay, rate, stall, cut, size, late = NET[what]

class Front:
    """A port that is the relay's, badly."""
    def __init__(self, port):
        self.port, self.deaf, self.open = port, [], []
        self.l = socket.create_server(("127.0.0.1", port + 1000), backlog=64)
        threading.Thread(target=self.serve, daemon=True).start()
    def serve(self):
        while True:
            a = self.l.accept()[0]
            try: b = socket.create_connection(("127.0.0.1", self.port))
            except OSError: a.close(); continue
            silent = threading.Event(); self.open.append(silent)
            for s in (a, b): s.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1); s.setsockopt(socket.SOL_SOCKET, socket.SO_RCVBUF, 32768)
            for x, y in ((a, b), (b, a)): threading.Thread(target=self.carry, args=(x, y, silent), daemon=True).start()
            if cut: threading.Timer(random.uniform(1.5, 4), self.reset, (a, b)).start()
    def reset(self, a, b):
        for s in (a, b):
            try: s.setsockopt(socket.SOL_SOCKET, socket.SO_LINGER, struct.pack("ii", 1, 0)); s.shutdown(socket.SHUT_RDWR)
            except OSError: pass
            s.close()
    def carry(self, a, b, silent):
        import queue
        q = queue.Queue(maxsize=200)
        def out():
            free = 0
            while True:
                due, d = q.get()
                if stall and random.random() < stall: due = max(due, time.monotonic()) + random.uniform(0.2, 0.9)
                due = max(due, free); time.sleep(max(0, due - time.monotonic()))
                if rate: free = time.monotonic() + len(d) / rate
                if silent.is_set(): continue
                try: b.sendall(d) if d else b.shutdown(socket.SHUT_WR)
                except OSError: return
                if not d: return
        threading.Thread(target=out, daemon=True).start()
        while True:
            try: d = a.recv(1400)
            except OSError: d = b""
            q.put((time.monotonic() + delay, d))
            if not d: return
    def silence(self):
        for s in self.open: s.set()

import statistics, struct
def both(*calls):
    out = [None] * len(calls); ts = [threading.Thread(target=lambda i=i: out.__setitem__(i, calls[i]())) for i in range(len(calls))]
    [t.start() for t in ts]; [t.join() for t in ts]; return out
bad, port = 0, 4500
r = Relay(port); front = Front(port); r.down()
url = f"http://127.0.0.1:{port + 1000}/"
text = open(r.file).read().replace(r.url, url); open(r.file, "w").write(text); r.up(); time.sleep(0.5)
for A, B in ((Blood, Blood), (Blood, Released), (Released, Blood), (Released, Released)):
    ups, ts, wrong = [], [], []
    for i in range(rounds):
        random.seed(i)
        a, b = (X([url], **(dict(relay_only=True) if X is Released else {})) for X in (A, B)); to = b.address(20000); a.address(20000)
        t = time.time(); c, d = both(lambda: a.dial(to, 0, 20000), lambda: b.accept(0)); ups.append(time.time() - t)
        if not (c and d): wrong.append(f"no connection {getattr(a, 'why', '')}"); a.close(); b.close(); continue
        # Not one that is left from a round that was over before it.
        hole = threading.Timer(0.3 + 0.13 * (i + int(os.environ.get("FROM", 0))), front.silence)
        if what == "hole": hole.start()
        t = time.time(); x = both(lambda: a.write(c, size, 1), lambda: b.read(d, size, 1), lambda: b.write(d, size, 2), lambda: a.read(c, size, 2)); t = time.time() - t; ts.append(t); hole.cancel()
        if not (x[0] and x[2] and x[1].startswith("right") and x[3].startswith("right")) or t > late: wrong.append((x, round(t, 1)))
        a.close(); b.close()
    bad += len(wrong)
    print(f"{'BAD' if wrong else 'ok'}: {what}: {A.__name__} to {B.__name__}: {rounds - len(wrong)} of {rounds}; dial {statistics.median(ups):.2f} s ({max(ups):.2f}); {size // 1000} KB each way {statistics.median(ts or [0]):.2f} s ({min(ts or [0]):.2f} to {max(ts or [0]):.2f}) {wrong or ''}"[:420], flush=True)
r.down(); os._exit(min(bad, 99))
