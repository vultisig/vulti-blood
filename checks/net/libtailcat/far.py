"""A relay far away: far.py GO.so BLOOD.so RELAY_JSON DELAY_MS KB PAIR ...   Each side's connection to the relay is held back by
DELAY_MS each way, in order and without loss, so there and back between the two takes 4 times that. One pair a process is best.
KB `app`: the sizes of a pairing instead (reports/handoff/mac/relay-again.md): 10 kB, five messages of 2 kB, then 25 kB at once.
KB `one`: the same, then 250 kB, each timed one way, from the write to the last byte read at the other end; and at once 25 and 250 kB back."""
import collections
import socket

import live
from live import *

relay, delay, size = json.load(open(sys.argv[3])), float(sys.argv[4]) / 1000, 0 if sys.argv[5] in ("app", "one") else int(sys.argv[5]) * 1000


SIZES = [(10_000, 0), (10_000, 2000), (25_000, 0), (250_000, 0)]


def one_way(a, x, b, y):
    """From x on library a to y on b: the times. The other end says each time that it has it, with a byte."""
    out = []
    for n, part in SIZES:
        data, done = os.urandom(n), []

        def read():
            s, d, why = b.read_all(y, NONE, n)
            done.append((time.monotonic(), s == OK and d == data))

        t = threading.Thread(target=read)
        t.start()
        began = time.monotonic()
        for i in range(0, n, part or n):
            a.write_all(x, NONE, data[i:i + (part or n)])
        t.join()
        out.append(done[0][0] - began if done[0][1] else -1)
        b.write_all(y, NONE, b"k")
        a.read_all(x, NONE, 1)
    return out


def proxy():
    l = socket.create_server(("127.0.0.1", 0), backlog=64)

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
            with more:
                q.append((time.monotonic() + delay, d))
                more.notify()
            if not d:
                return

    def run():
        while True:
            a, _ = l.accept()
            b = socket.create_connection(("127.0.0.1", relay["derp_tls_port"]))
            for s in (a, b):
                s.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
            for x, y in ((a, b), (b, a)):
                threading.Thread(target=carry, args=(x, y), daemon=True).start()

    threading.Thread(target=run, daemon=True).start()
    return l.getsockname()[1]


port = proxy()
libs = {"go": Lib(sys.argv[1]), "blood": Lib(sys.argv[2])}
for p in sys.argv[6:]:
    sl, cl = (libs[x] for x in p.split("-"))
    s, address = server(sl, port)
    ln = U64(need(sl.handle("server_listen", s, NONE, 47823, 1)))
    if sys.argv[5] != "one":
        threading.Thread(target=echoes, args=(sl, ln), daemon=True).start()
    time.sleep(5)
    c = U64(need(cl.handle("client_new", J({"address": address}))))
    began = time.monotonic()
    h = need(cl.handle("client_dial", c, cl.token(20), 47823, 1))
    up = time.monotonic() - began
    if sys.argv[5] == "one":
        there = need(sl.handle("listener_accept", ln, NONE))
        for way, r in (("there", one_way(cl, h, sl, there)), ("back", one_way(sl, there, cl, h))):
            print(f"{p:12} {way:5} 10 kB {r[0]:6.3f}  5 x 2 kB {r[1]:6.3f}  25 kB {r[2]:6.3f}  250 kB {r[3]:6.3f} s, one way", flush=True)
        continue
    if not size:
        first = there_and_back(cl, h, 10_000)
        five = there_and_back(cl, h, 10_000, 2000)
        t = there_and_back(cl, h, 25_000)
        print(f"{p:12} 10 kB {first:5.2f} s, five of 2 kB {five:5.2f} s, then 25 kB {t:5.2f} s, there and back", flush=True)
        continue
    t = [there_and_back(cl, h, size) for _ in range(3)]
    ping = cl.number("client_ping", c, cl.token(5))[1]
    print(f"{p:12} up {up:5.2f} s, {size // 1000} kB there and back {' '.join(f'{x:6.2f}' if x else 'failed' for x in t)} s, ping {ping} ms", flush=True)
os._exit(live.bad > 0)
