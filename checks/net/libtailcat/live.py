"""Server and client, each by either library, through a relay over TLS: live.py REAL BLOOD RELAY_JSON [PAIR ...]
RELAY_JSON is what `tailcat-peer serve` wrote, SSL_CERT_FILE its root; or a region of a relay map, and then little is sent. PAIR is go-blood (server-client) and so on."""
import hashlib
import json
import os
import re
import sys
import threading
import time

from tc import *

J = lambda o: json.dumps(o).encode()
bad = 0


def ok(what, good, more=""):
    global bad
    if not good:
        bad += 1
    print(f"{'ok     ' if good else 'FAILED '} {what} {more}", flush=True)


def region(port):
    if isinstance(port, dict):
        return port
    return {"RegionID": 900, "RegionCode": "test", "RegionName": "Test", "Nodes": [
        {"Name": "900a", "RegionID": 900, "HostName": "127.0.0.1", "IPv4": "127.0.0.1", "IPv6": "none", "STUNPort": -1, "DERPPort": port}]}


def need(r):
    assert r[0] == OK, r
    return r[1]


def server(l, port, **more):
    s = U64(need(l.handle("server_new", J({"region": region(port), **more}))))
    need(l.plain("server_start", s, l.token(10)))
    return s, json.loads(need(l.text("info", s, NONE)))["address"]


def echo(l, h):
    """Sends back what comes until the end of it, then ends too."""
    while True:
        s, b, t = l.read(h, NONE, 65536)
        if s != OK:
            break
        if l.write_all(h, NONE, b)[0] != OK:
            break
    l.plain("conn_close_write", U64(h), NONE)
    l.close(h)


def echoes(l, ln):
    while True:
        s, h = l.handle("listener_accept", ln, NONE)
        if s != OK:
            return
        threading.Thread(target=echo, args=(l, h), daemon=True).start()


def there_and_back(l, h, size, part=0):
    """The time it took, or None if other bytes came back. In writes of `part` bytes, or one."""
    data = os.urandom(65536) * (size // 65536 + 1)
    data = data[:size]
    got = []
    t = threading.Thread(target=lambda: got.append(l.read_all(h, NONE, size)))
    began = time.monotonic()
    t.start()
    for i in range(0, size, part or size):
        s, k, why = l.write_all(h, NONE, data[i:i + (part or size)])
    t.join()
    took = time.monotonic() - began
    if s != OK or got[0][0] != OK or hashlib.sha256(got[0][1]).digest() != hashlib.sha256(data).digest():
        print("       ", s, k, why, got[0][0], len(got[0][1]), got[0][2])
        return None
    return took


def pair(name, sl, cl, port):
    s, address = server(sl, port)
    lns = {p: U64(need(sl.handle("server_listen", s, NONE, p, 1))) for p in (47823, 47824)}
    for ln in lns.values():
        threading.Thread(target=echoes, args=(sl, ln), daemon=True).start()
    c = U64(need(cl.handle("client_new", J({"address": address}))))
    began = time.monotonic()
    r = cl.handle("client_dial", c, cl.token(15), 47823, 1)
    ok(f"{name}: dial", r[0] == OK, f"{time.monotonic() - began:.2f} s {'' if r[0] == OK else r}")
    h = r[1]
    i = json.loads(need(cl.text("info", U64(h), NONE)))
    ok(f"{name}: info", i["network"] == 1 and re.fullmatch(r"\[fd7a:.*\]:47823", i["remote_address"]) and re.fullmatch(r"\[fd7a:.*\]:\d+", i["local_address"]) and len(i) == 3)
    ok(f"{name}: nothing to read", cl.number("conn_readable", U64(h)) == (OK, 0, None) and cl.read(h, cl.token(0.2), 10)[0] == TIMEOUT)
    took = there_and_back(cl, h, 1 << 20)
    ok(f"{name}: 1 MiB there and back", took, took and f"{took:.2f} s")
    took = there_and_back(cl, h, 16 << 20)
    ok(f"{name}: 16 MiB there and back", took, took and f"{(32 << 20) * 8 / took / 1e6:.0f} Mbit/s, both ways together")
    need(cl.plain("conn_close_write", U64(h), NONE))
    ok(f"{name}: the end", cl.read(h, cl.token(5), 10) == (EOF, b"", "EOF") and cl.write(h, NONE, b"x")[0] == FAILURE and cl.number("conn_readable", U64(h))[1] == 1)
    ok(f"{name}: close", cl.close(h) == (OK, None) and cl.close(h)[0] == CLOSED and cl.read(h, NONE, 1)[0] == CLOSED)

    def many(k, out):
        r = cl.handle("client_dial", c, cl.token(10), 47823 + k % 2, 1)
        out.append(r[0] == OK and there_and_back(cl, r[1], 200_000) is not None and cl.close(r[1])[0] == OK)
    out = []
    ts = [threading.Thread(target=many, args=(k, out)) for k in range(16)]
    [t.start() for t in ts], [t.join() for t in ts]
    ok(f"{name}: 16 connections at once", out == [True] * 16)
    a, b = cl.number("client_ping", c, cl.token(5)), cl.text("client_disco_ping", c, cl.token(5))
    d = json.loads(b[1]) if b[0] == OK else {}
    ok(f"{name}: pings", a[0] == OK and sorted(d) == ["derp_region_code", "derp_region_id", "endpoint", "latency"] and 0 < d["latency"] < 1, f"{a[1]} ms, {b[1]}")
    r = cl.handle("client_dial", c, cl.token(5), 9, 1)
    ok(f"{name}: a port nobody listens to", r[0] == FAILURE and "refused" in r[1], r[1])

    # What a close does to the other end.
    h = need(cl.handle("client_dial", c, cl.token(5), 47824, 1))
    box = []
    t = threading.Thread(target=lambda: box.append(cl.read(h, NONE, 10)))
    t.start()
    time.sleep(0.2)
    r = cl.close(h)
    t.join(5)
    ok(f"{name}: a read whose connection is closed", r[0] == OK and box and box[0][0] == CLOSED, box)
    h = need(cl.handle("client_dial", c, cl.token(5), 47824, 1))
    t = cl.token()
    threading.Timer(0.3, lambda: cl.plain("token_cancel", t)).start()
    began = time.monotonic()
    r = cl.read(h, t, 10)
    took = time.monotonic() - began
    ok(f"{name}: a read that is cancelled", r[0] == CANCELLED and 0.25 < took < 0.4 and there_and_back(cl, h, 1000), f"{took:.2f} s, {r[2]}")
    need(cl.close(h))
    need(sl.close(lns[47824]))
    r = cl.handle("client_dial", c, cl.token(5), 47824, 1)
    ok(f"{name}: a listener that is closed", r[0] == FAILURE, r[1])
    ln = U64(need(sl.handle("server_listen", s, NONE, 47824, 1)))
    h = need(cl.handle("client_dial", c, cl.token(5), 47824, 1))
    need(cl.write_all(h, NONE, b"last words"))
    need(cl.close(h))
    g = need(sl.handle("listener_accept", ln, sl.token(5)))
    need(sl.close(ln))
    r = sl.read_all(g, sl.token(5), 100)
    ok(f"{name}: what was written before the close comes, though the listener is gone", r[:2] == (EOF, b"last words"), r)
    began = time.monotonic()
    ok(f"{name}: drain, closes", cl.plain("drain", c, cl.token(8))[0] in (OK, TIMEOUT) and cl.close(c)[0] == OK and sl.close(s)[0] == OK and sl.close(g)[0] == CLOSED,
       f"{time.monotonic() - began:.1f} s")


def route(name, sl, cl, port):
    """How long until the direct path is there, and what it carries."""
    s, address = server(sl, port)
    ln = U64(need(sl.handle("server_listen", s, NONE, 47823, 1)))
    threading.Thread(target=echoes, args=(sl, ln), daemon=True).start()
    c = U64(need(cl.handle("client_new", J({"address": address}))))
    h = need(cl.handle("client_dial", c, cl.token(15), 47823, 1))
    began, at = time.monotonic(), ""
    while time.monotonic() - began < 8 and not at:
        r = cl.text("client_disco_ping", c, cl.token(2))
        at = json.loads(r[1])["endpoint"] if r[0] == OK else ""
        there_and_back(cl, h, 1000)
        time.sleep(0.02)
    ok(f"{name}: a direct path", at != "", f"{at} after {time.monotonic() - began:.2f} s")
    took = there_and_back(cl, h, 32 << 20)
    ok(f"{name}: 32 MiB there and back", took, took and f"{(64 << 20) * 8 / took / 1e6:.0f} Mbit/s, both ways together")
    # Kept over a pause, and longer than a path is trusted without an answer.
    time.sleep(8)
    ok(f"{name}: still there after 8 s", there_and_back(cl, h, 1000) and json.loads(need(cl.text("client_disco_ping", c, cl.token(2))))["endpoint"] == at)
    ok(f"{name}: close", cl.close(c)[0] == OK and sl.close(s)[0] == OK)


def light(name, sl, cl, port):
    """Little enough for a public relay: 100 kB there and back, once on each port."""
    s, address = server(sl, port)
    lns = [U64(need(sl.handle("server_listen", s, NONE, p, 1))) for p in (47823, 47824)]
    for ln in lns:
        threading.Thread(target=echoes, args=(sl, ln), daemon=True).start()
    c = U64(need(cl.handle("client_new", J({"address": address}))))
    for p in (47823, 47824):
        began = time.monotonic()
        r = cl.handle("client_dial", c, cl.token(15), p, 1)
        up = time.monotonic() - began
        took = there_and_back(cl, r[1], 100_000) if r[0] == OK else None
        ok(f"{name}: port {p}", took, f"up in {up:.2f} s, 100 kB there and back in {took:.2f} s" if took else r)
        if r[0] == OK:
            cl.close(r[1])
    a = cl.number("client_ping", c, cl.token(5))
    ok(f"{name}: ping", a[0] == OK, f"{a[1]} ms")
    ok(f"{name}: close", cl.close(c)[0] == OK and sl.close(s)[0] == OK)


def alone(name, l, port, other):
    """What needs no pair, or a server that turns one away."""
    s, address = server(other, port, allowed_clients=["nodekey:" + "05" * 32])
    keys = json.loads(need(l.text("key_generate")))
    c = U64(need(l.handle("client_new", J({"address": address, "key": keys["private_key"]}))))
    began = time.monotonic()
    r = l.handle("client_dial", c, l.token(30), 47823, 1)
    took = time.monotonic() - began
    ok(f"{name}: a server that does not answer", r[0] == TIMEOUT and 9 < took < 12, f"{took:.1f} s, {r}")
    need(other.plain("server_allow_client", s, NONE, keys["public_key"].encode()))
    ln = U64(need(other.handle("server_listen", s, NONE, 47823, 1)))
    r = l.handle("client_dial", c, l.token(10), 47823, 1)
    ok(f"{name}: the same client again, now allowed", r[0] == OK, "" if r[0] == OK else r)
    l.close(c), other.close(s)


if __name__ == "__main__":
    # Less than macOS gives a thread that is not the main one: 512 KiB.
    threading.stack_size(256 << 10)
    def all_pairs():
        real, blood = Lib(sys.argv[1]), Lib(sys.argv[2])
        relay = json.load(open(sys.argv[3]))
        port = relay["derp_tls_port"] if "derp_tls_port" in relay else relay
        libs = {"go": real, "blood": blood}
        for p in sys.argv[4:] or ["blood-blood", "go-blood", "blood-go", "go-go"]:
            a, b = p.split("-")
            if "derp_tls_port" not in relay:
                light(f"{a} serves, {b} dials", libs[a], libs[b], port)
            elif a.startswith("direct:"):
                route(f"{a[7:]} serves, {b} dials", libs[a[7:]], libs[b], port)
            elif a == "alone":
                alone(b, libs[b], port, libs["go" if b == "blood" else "blood"])
            else:
                pair(f"{a} serves, {b} dials", libs[a], libs[b], port)
        done.append(1)

    done = []
    t = threading.Thread(target=all_pairs)
    t.start(), t.join()
    print("all as expected" if done and not bad else f"{bad} FAILED")
    os._exit(not done or bool(bad))
