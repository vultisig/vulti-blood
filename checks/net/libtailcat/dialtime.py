"""Where the time of a dial goes: dialtime.py GO.so BLOOD.so RELAY_JSON ROUNDS MS ...   (./live.sh ... dialtime ROUNDS MS ...)
MS: a round trip between a device and the relay; so there and back between two devices takes twice that. Relay alone. The server speaks first, as in
automatic sync. For each pairing, the rounds in turns, medians in ms, and in round trips to the relay:
With START=1 instead: what a server costs that has just begun: a client dials it as soon as server_start has returned, and again a second later.
With BULK=N instead (N of the sizes) what an open connection carries, one way, from the first byte written to the other side's word that it has all, in ms:
  up, down of 100 B, 100 KB, 1 MB and 16 MB, the first of them right after the dial; and small: ten writes of 100 B at once, then their answer; the same after a second of rest.
  dial    client_new to a connection     word   to the server's first 100 bytes    ask    100 bytes there and 100 back on it    again   a new client, at once"""
import collections
import socket
import statistics

import live
from live import *

libs = {"go": Lib(sys.argv[1]), "blood": Lib(sys.argv[2])}
relay = json.load(open(sys.argv[3]))
rounds, all_ms = int(sys.argv[4]), [int(x) for x in sys.argv[5:]]


dead = set()  # connections whose bytes are swallowed, though they stay open
alive = []


def hole():
    """Every connection there is now falls silent, and nobody is told."""
    dead.update(alive)


def proxy(delay, at="127.0.0.1", port=0, to="127.0.0.1"):
    l = socket.create_server((at, port), backlog=256)

    def carry(a, b):
        q, more = collections.deque(), threading.Condition()

        def out():
            while True:
                with more:
                    while not q:
                        more.wait()
                    at, d = q.popleft()
                time.sleep(max(0, at - time.monotonic()))
                try:
                    b.sendall(d) if d else b.shutdown(socket.SHUT_WR)
                except OSError:
                    return
                if not d:
                    return

        threading.Thread(target=out, daemon=True).start()
        while True:
            try:
                d = a.recv(65536)
            except OSError:
                d = b""
            if a in dead or b in dead:
                if not d:
                    return
                continue
            with more:
                q.append((time.monotonic() + delay, d))
                more.notify()
            if not d:
                return

    def one(a):
        # TCP's own handshake is a round trip too.
        time.sleep(2 * delay)
        b = socket.create_connection((to, relay["derp_tls_port"]))
        for s in (a, b):
            s.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
        alive.extend((a, b))
        for x, y in ((a, b), (b, a)):
            threading.Thread(target=carry, args=(x, y), daemon=True).start()

    def run():
        while True:
            threading.Thread(target=one, args=(l.accept()[0],), daemon=True).start()

    threading.Thread(target=run, daemon=True).start()
    return l.getsockname()[1]


def host(l, ln):
    while True:
        s, h = l.handle("listener_accept", ln, NONE)
        if s != OK:
            return

        def talk(h=h):
            l.write_all(h, NONE, b"o" * 100)
            echo(l, h)

        threading.Thread(target=talk, daemon=True).start()


def once(cl, address):
    t = [time.monotonic()]
    c = U64(need(cl.handle("client_new", J({"address": address}))))
    h = need(cl.handle("client_dial", c, cl.token(20), 47824, 1))
    t.append(time.monotonic())
    cl.read_all(h, NONE, 100)
    t.append(time.monotonic())
    cl.write_all(h, NONE, b"a" * 100)
    cl.read_all(h, NONE, 100)
    t.append(time.monotonic())
    cl.close(h)
    cl.close(c)
    return t[1] - t[0], t[2] - t[0], t[3] - t[2]


SIZES = (100, 100_000, 1_000_000, 16_000_000)[:int(os.environ.get("BULK") or 4)]


def carrier(l, ln):
    """u SIZE: takes that many and says so with one byte. d SIZE: sends that many."""
    def talk(h):
        while True:
            s, b, _ = l.read_all(h, NONE, 9)
            if s != OK or len(b) < 9:
                return
            n = int.from_bytes(b[1:], "big")
            if b[:1] == b"u":
                if l.read_all(h, NONE, n)[0] != OK or l.write_all(h, NONE, b"k")[0] != OK:
                    return
            elif l.write_all(h, NONE, b"d" * n)[0] != OK:
                return

    while True:
        s, h = l.handle("listener_accept", ln, NONE)
        if s != OK:
            return
        threading.Thread(target=talk, args=(h,), daemon=True).start()


def carried(cl, address):
    c = U64(need(cl.handle("client_new", J({"address": address}))))
    h = need(cl.handle("client_dial", c, cl.token(20), 47824, 1))
    out = []

    def one(op, n, parts=1):
        t = time.monotonic()
        head = op + n.to_bytes(8, "big")
        if op == b"u":
            data = head + b"u" * n
            step = -(-len(data) // parts)
            for i in range(0, len(data), step):
                need(cl.write_all(h, NONE, data[i:i + step]))
            assert cl.read_all(h, NONE, 1)[1] == b"k"
        else:
            need(cl.write_all(h, NONE, head))
            assert len(cl.read_all(h, NONE, n)[1]) == n
        out.append((time.monotonic() - t) * 1000)

    for n in SIZES:
        one(b"u", n), one(b"d", n)
    one(b"u", 1000, 10)
    time.sleep(1)
    one(b"u", 1000, 10)
    cl.close(h)
    cl.close(c)
    return out


for ms in all_ms if os.environ.get("BULK") else []:
    port = proxy(ms / 2000)
    hosts = {}
    for n, l in libs.items():
        s, a = server(l, port)
        ln = U64(need(l.handle("server_listen", s, NONE, 47824, 1)))
        threading.Thread(target=carrier, args=(l, ln), daemon=True).start()
        hosts[n] = a
    time.sleep(3)
    got = collections.defaultdict(list)
    for _ in range(rounds):
        for sn in libs:
            for cn in libs:
                got[sn, cn].append(carried(libs[cn], hosts[sn]))
                if rounds == 1:
                    print(sn, cn, [round(x) for x in got[sn, cn][-1]], flush=True)
    names = [f"{w}{n}" for n in ("100B", "100K", "1M", "16M") for w in ("up", "down")][:2 * len(SIZES)] + ["small", "rested"]
    for (sn, cn), r in got.items():
        print(f"{ms:4} ms  {cn:5} dials {sn:5}  " + "  ".join(f"{w} {statistics.median(x):.0f}" for w, x in zip(names, zip(*r))), flush=True)
for ms in all_ms if os.environ.get("START") else []:
    port = proxy(ms / 2000)
    got = collections.defaultdict(list)
    for _ in range(rounds):
        for sn, l in libs.items():
            s = U64(need(l.handle("server_new", J({"region": region(port)}))))
            need(l.plain("server_start", s, l.token(10)))
            identity = json.loads(need(l.text("info", s, NONE)))
            ln = U64(need(l.handle("server_listen", s, NONE, 47824, 1)))
            threading.Thread(target=host, args=(l, ln), daemon=True).start()
            dial = once(libs["go"], identity["address"])[0]
            time.sleep(1)
            warm = once(libs["go"], identity["address"])[0]
            got[sn].append((dial, warm))
            l.close(s)
    for sn, r in got.items():
        d, w = (statistics.median(x) * 1000 for x in zip(*r))
        print(f"{ms:4} ms  {sn:5} serves: dialled as it starts {d:.0f}, a second later {w:.0f}: the start costs {d - w:.0f}", flush=True)
if os.environ.get("BULK") or os.environ.get("START"):
    os._exit(0)

for ms in all_ms:
    port = proxy(ms / 2000)
    hosts = {}
    for n, l in libs.items():
        began = time.monotonic()
        s, a = server(l, port)
        up = time.monotonic() - began
        ln = U64(need(l.handle("server_listen", s, NONE, 47824, 1)))
        threading.Thread(target=host, args=(l, ln), daemon=True).start()
        hosts[n] = a
        print(f"{ms:4} ms  {n:5} server start returns after {up * 1000:.0f} ms", flush=True)
    time.sleep(3)
    got = collections.defaultdict(list)
    for _ in range(rounds):
        for sn in libs:
            for cn in libs:
                r = once(libs[cn], hosts[sn])
                got[sn, cn].append((*r, once(libs[cn], hosts[sn])[1]))
    for (sn, cn), r in got.items():
        m = [statistics.median(x) * 1000 for x in zip(*r)]
        print(f"{ms:4} ms  {cn:5} dials {sn:5}  " + "   ".join(f"{w} {x:6.0f} = {x / ms:4.1f}" for w, x in zip(("dial", "word", "ask", "again"), m)), flush=True)
os._exit(0)
