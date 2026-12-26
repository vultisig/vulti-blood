"""A relay far away: far.py GO.so BLOOD.so RELAY_JSON DELAY_MS KB PAIR ...   Each side's connection to the relay is held back by
DELAY_MS each way, in order and without loss, so there and back between the two takes 4 times that. One pair a process is best."""
import collections
import socket

import live
from live import *

relay, delay, size = json.load(open(sys.argv[3])), float(sys.argv[4]) / 1000, int(sys.argv[5]) * 1000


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
    threading.Thread(target=echoes, args=(sl, ln), daemon=True).start()
    time.sleep(5)
    c = U64(need(cl.handle("client_new", J({"address": address}))))
    began = time.monotonic()
    h = need(cl.handle("client_dial", c, cl.token(20), 47823, 1))
    up = time.monotonic() - began
    t = [there_and_back(cl, h, size) for _ in range(3)]
    ping = cl.number("client_ping", c, cl.token(5))[1]
    print(f"{p:12} up {up:5.2f} s, {size // 1000} kB there and back {' '.join(f'{x:6.2f}' if x else 'failed' for x in t)} s, ping {ping} ms", flush=True)
os._exit(live.bad > 0)
