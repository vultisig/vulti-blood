"""The last words after a stall: stalled.py GO.so BLOOD.so RELAY_JSON COUNT WAIT_MS   (./live.sh ... stalled COUNT WAIT_MS)
Go's client by the relay alone. The relay's connections stand still for a second, as on a machine that is too busy, so what the client sent times out and its window is one
segment. Then it sends WORDS=5 short ones at once, ends its connection, and WAIT_MS later itself. Of those that Go's server got and ours: how many got all."""
import collections
import socket

import live
from live import *

libs = {"go": Lib(sys.argv[1]), "blood": Lib(sys.argv[2])}
relay = json.load(open(sys.argv[3]))
count, wait = int(sys.argv[4]), int(sys.argv[5]) / 1000
WORDS = int(os.environ.get("WORDS", 5))
running = threading.Event()
running.set()


def proxy():
    l = socket.create_server(("127.0.0.1", 0), backlog=256)

    def carry(a, b):
        try:
            while d := a.recv(65536):
                running.wait()
                b.sendall(d)
        except OSError:
            pass
        for s in (a, b):
            try:
                s.shutdown(socket.SHUT_RDWR)
            except OSError:
                pass

    def run():
        while True:
            a = l.accept()[0]
            b = socket.create_connection(("127.0.0.1", relay["derp_tls_port"]))
            for x, y in ((a, b), (b, a)):
                x.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
                threading.Thread(target=carry, args=(x, y), daemon=True).start()

    threading.Thread(target=run, daemon=True).start()
    return l.getsockname()[1]


port, got, address = proxy(), {}, {}
for n, l in libs.items():
    s, address[n] = server(l, port)
    ln = U64(need(l.handle("server_listen", s, NONE, 47824, 1)))
    got[n] = {}

    def one(h, l=l, n=n):
        k = int(l.read_all(h, NONE, 100)[1][:10])
        l.write_all(h, NONE, b"k")
        got[n][k] = len(l.read_all(h, l.token(8), 100 + 100 * WORDS)[1])

    def taken(l=l, ln=ln, one=one):
        while True:
            threading.Thread(target=one, args=(need(l.handle("listener_accept", ln, NONE)),), daemon=True).start()

    threading.Thread(target=taken, daemon=True).start()
go, ways, done = libs["go"], [(n, k) for k in range(count) for n in libs], []
PAR = 8
for at in range(0, len(ways), PAR):
    ready, ended = threading.Barrier(PAR + 1), []

    def client(n, k):
        c = U64(need(go.handle("client_new", J({"address": address[n]}))))
        h = need(go.handle("client_dial", c, go.token(20), 47824, 1))
        go.write_all(h, NONE, b"%010d" % k + b"a" * 90)
        go.read_all(h, NONE, 1)
        ready.wait()
        time.sleep(0.1)
        go.write_all(h, NONE, b"b" * 100)
        ready.wait()
        for _ in range(WORDS):
            go.write_all(h, NONE, b"c" * 100)
        go.plain("conn_close_write", U64(h), NONE)
        time.sleep(wait)
        go.close(h), go.close(c)

    some = ways[at:at + PAR]
    some += [some[0]] * 0
    ready = threading.Barrier(len(some) + 1)
    ts = [threading.Thread(target=client, args=x) for x in some]
    [t.start() for t in ts]
    ready.wait()
    running.clear()
    time.sleep(1.1)
    running.set()
    time.sleep(float(os.environ.get("AFTER", 0.002)))
    ready.wait()
    [t.join() for t in ts]
time.sleep(9)
for n in libs:
    v = [got[n].get(k, -1) for k in range(count)]
    print(f"to {n:5}'s server: {v.count(100 + 100 * WORDS):4} of {count} got all; the others lack {sorted(collections.Counter((100 + 100 * WORDS - x) // 100 for x in v if x != 100 + 100 * WORDS).items())} words", flush=True)
os._exit(0)
