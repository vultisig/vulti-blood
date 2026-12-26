"""A new client for each dial, as the app does, and no pause of a timeout among them: often.py LIB.so RELAY_JSON
The relay is near and everything goes through it, so more than 150 ms is a timeout of TCP's (200)."""
import live
from live import *

l, relay = Lib(sys.argv[1]), json.load(open(sys.argv[2]))
C.CDLL(None).setenv(b"TS_DEBUG_NEVER_DIRECT_UDP", b"1", 1)
s, address = server(l, relay["derp_tls_port"])
ln = U64(need(l.handle("server_listen", s, NONE, 47823, 1)))


def serve(h):
    """Takes 8 bytes, how much comes and how much is to go, and does both at once."""
    b = l.read_all(h, NONE, 8)[1]
    n, m = int.from_bytes(b[:4], "big"), int.from_bytes(b[4:], "big")
    t = threading.Thread(target=lambda: l.write_all(h, NONE, bytes(m)))
    t.start()
    l.read_all(h, NONE, n)
    t.join()
    l.write_all(h, NONE, b"done")
    l.read(h, NONE, 1)
    l.close(h)


def accepts():
    while True:
        st, h = l.handle("listener_accept", ln, NONE)
        if st != OK:
            return
        threading.Thread(target=serve, args=(h,), daemon=True).start()


threading.Thread(target=accepts, daemon=True).start()


def once(n, m):
    c = U64(need(l.handle("client_new", J({"address": address}))))
    st, h = l.handle("client_dial", c, l.token(5), 47823, 1)
    if st != OK:
        l.close(c)
        return None
    began = time.monotonic()
    t = threading.Thread(target=lambda: l.write_all(h, NONE, n.to_bytes(4, "big") + m.to_bytes(4, "big") + bytes(n)))
    t.start()
    r = l.read_all(h, l.token(20), m + 4)
    t.join()
    took = (time.monotonic() - began) * 1000
    l.close(h), l.close(c)
    return took if r[0] == OK else None


dials = 0
for n, m, times in ((300_000, 0, 60), (0, 300_000, 60), (300_000, 300_000, 60), (1_500_000, 1_500_000, 20)):
    t = [once(n, m) for _ in range(times)]
    good = sorted(x for x in t if x is not None)
    dials += times
    slow = sum(x > 150 for x in good)
    # One in 20 is let pass: Go has some as well.
    ok(f"{n // 1000} kB there, {m // 1000} back, {times} clients one after the other", len(good) == times and slow <= times // 20,
       f"{times - len(good)} failed, {slow} waited for a timeout, median {good[len(good) // 2] if good else 0:.0f} ms, worst {good[-1] if good else 0:.0f}")
    if len(good) < times:
        break
print("all as expected" if not live.bad else "FAILED")
os._exit(live.bad > 0)
