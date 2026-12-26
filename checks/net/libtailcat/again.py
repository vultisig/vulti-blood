"""What is left behind after many peers: again.py BLOOD RELAY_JSON [ROUNDS]. A client that dials nobody's relay, a server and a client
that talk, tokens and handles, all closed again; then the threads, the descriptors and the memory of the process."""
import json
import os
import sys

import live
from live import *


def now():
    s = open("/proc/self/status").read()
    return int(re.search(r"Threads:\s+(\d+)", s)[1]), len(os.listdir("/proc/self/fd")), int(re.search(r"VmRSS:\s+(\d+)", s)[1])


def round_(l, port):
    s, address = server(l, port)
    ln = U64(need(l.handle("server_listen", s, NONE, 47823, 1)))
    c = U64(need(l.handle("client_new", J({"address": address}))))
    h = need(l.handle("client_dial", c, l.token(10), 47823, 1))
    g = need(l.handle("listener_accept", ln, l.token(5)))
    need(l.write_all(h, NONE, b"x" * 100_000))
    assert l.read_all(g, NONE, 100_000)[1] == b"x" * 100_000
    for _ in range(20):
        t = l.token(1)
        l.close(t)
    # The peers alone: what hangs on them goes with them.
    need(l.close(c)), need(l.close(s))
    assert l.close(h)[0] == l.close(g)[0] == l.close(ln)[0] == CLOSED


l = Lib(sys.argv[1])
port = json.load(open(sys.argv[2]))["derp_tls_port"]
n = int(sys.argv[3]) if len(sys.argv) > 3 else 60
for i in range(20):
    print(i, now(), flush=True)
    round_(l, port)
a = now()
for _ in range(n):
    round_(l, port)
b = now()
ok(f"{n} rounds: threads, descriptors and memory (kB) before {a} and after {b}", a[0] == b[0] and a[1] == b[1] and b[2] - a[2] < 64 * n)

# A listener's handle goes with its server: more of them than the library has room for at once.
began, made = time.monotonic(), 0
for _ in range(1000):
    s, _a = server(l, 9)
    for _ in range(100):
        r = l.handle("server_listen", s, NONE, 0, 1)
        if r[0] != OK:
            break
        made += 1
    need(l.close(s))
ok("100000 listeners, their servers alone closed", made == 100_000, f"{made}, {time.monotonic() - began:.1f} s, {now()}")
os._exit(live.bad > 0)
