"""onepub.py LIB REGION.json SIDE OUT: one server and one client of the same library through one relay, relay only; 10 kB, five of 2 kB, 25 kB, 250 kB one way ("there" alone), each timed as far.py's one_way times it. After checks/net/libtailcat/far.py."""
import json, os, sys, threading, time
sys.path.insert(0, os.environ["LIVE"])
from tc import *
J = lambda o: json.dumps(o).encode()
def need(r):
    assert r[0] == OK, r
    return r[1]
assert os.environ.get("TS_DEBUG_NEVER_DIRECT_UDP") == "1"
l = Lib(sys.argv[1]); region = json.load(open(sys.argv[2])); side = sys.argv[3]
s = U64(need(l.handle("server_new", J({"region": region})))); need(l.plain("server_start", s, l.token(15)))
address = json.loads(need(l.text("info", s, NONE)))["address"]
ln = U64(need(l.handle("server_listen", s, NONE, 47001, 1))); time.sleep(3)
c = U64(need(l.handle("client_new", J({"address": address})))); began = time.monotonic()
h = need(l.handle("client_dial", c, l.token(25), 47001, 1)); up = time.monotonic() - began
y = need(l.handle("listener_accept", ln, l.token(10))); out = []
for n, part in ((10_000, 0), (10_000, 2000), (25_000, 0), (250_000, 0)):
    data, done = os.urandom(n), []
    def read():
        st, d, why = l.read_all(y, l.token(40), n); done.append((time.monotonic(), st == OK and d == data))
    t = threading.Thread(target=read); t.start(); began = time.monotonic()
    for i in range(0, n, part or n): l.write_all(h, l.token(40), data[i:i + (part or n)])
    t.join(); out.append(done[0][0] - began if done[0][1] else -1)
    l.write_all(y, NONE, b"k"); l.read_all(h, l.token(20), 1)
ping = l.number("client_ping", c, l.token(5)); info = l.text("client_disco_ping", c, l.token(5))
try: d = json.loads(info[1]); how = f"endpoint {'none' if not d['endpoint'] else 'DIRECT'}, relay {d['derp_region_code']}"
except Exception: how = f"no path said ({info[0]})"
line = f"{side:6} dial {up:.3f} s; one way: 10 kB {out[0]:.3f}, 5 x 2 kB {out[1]:.3f}, 25 kB {out[2]:.3f}, 250 kB {out[3]:.3f} s; ping {ping[1]} ms; {how}"
print(line, flush=True); open(sys.argv[4], "a").write(line + "\n"); os._exit(0)
