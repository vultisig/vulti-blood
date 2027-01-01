"""One device of climb.py's: end.py LIB.so ROOT.pem. Commands and answers are JSON, a line each. By either library; it is server and client."""
import json
import os
import resource
import sys
import threading
import time

os.environ["SSL_CERT_FILE"] = os.path.abspath(sys.argv[2])
from tc import *

l = Lib(sys.argv[1])
NONE = U64(0)
J = lambda o: json.dumps(o).encode()
PORT = 47824
clock = time.monotonic


def need(r):
    assert r[0] == OK, r
    return r[1]


def talk(h):
    """100 bytes at once. Then a letter and a number: u takes so many and says k; d sends so many; r takes until the end and says how many; s sends for so many ms, then ends."""
    if l.write_all(h, NONE, b"o" * 100)[0] != OK:
        return
    while len(head := l.read_all(h, NONE, 9)[1]) == 9:
        n = int.from_bytes(head[1:], "big")
        op = head[:1]
        if op == b"u":
            l.read_all(h, NONE, n), l.write_all(h, NONE, b"k")
        elif op == b"d":
            l.write_all(h, NONE, b"d" * n)
        elif op == b"r":
            l.write_all(h, NONE, drain(h).to_bytes(8, "big"))
            break
        elif op == b"s":
            pour(h, n / 1000)
            break
    l.plain("conn_close_write", U64(h), NONE)
    l.read(h, l.token(5), 1)
    l.close(h)


def drain(h):
    n = 0
    while True:
        s, b, _ = l.read(h, NONE, 65536)
        if s != OK:
            return n
        n += len(b)


def pour(h, seconds):
    end, n, b = clock() + seconds, 0, b"z" * 65536
    while clock() < end and l.write_all(h, NONE, b)[0] == OK:
        n += len(b)
    l.plain("conn_close_write", U64(h), NONE)
    return n


def used():
    r = resource.getrusage(resource.RUSAGE_SELF)
    rss = int(next(x for x in open("/proc/self/status") if x.startswith("VmRSS")).split()[1])
    return {"cpu": r.ru_utime + r.ru_stime, "rss_kb": rss, "most_kb": r.ru_maxrss}


def net():
    """Bytes and packets that left this machine and came to it, by the way out; and the datagrams that a full socket lost."""
    out = [0, 0, 0, 0, 0]
    for x in os.listdir("/sys/class/net"):
        if x != "lo" and os.path.exists(f"/sys/class/net/{x}/device") or x == os.environ.get("CLIMB_NIC"):
            for i, w in enumerate(("tx_bytes", "rx_bytes", "tx_packets", "rx_packets")):
                out[i] += int(open(f"/sys/class/net/{x}/statistics/{w}").read())
    head, now = [x.split() for x in open("/proc/net/snmp") if x.startswith("Udp:")]
    out[4] = int(now[head.index("RcvbufErrors")]) + sum(int(x.split()[1]) for x in (open("/proc/net/snmp6") if os.path.exists("/proc/net/snmp6") else ()) if x.startswith("Udp6RcvbufErrors"))
    return out


c = h = None


def drop():
    global c, h
    for x in (h, c):
        if x:
            l.close(x)
    c = h = None


def serve(q):
    s = U64(need(l.handle("server_new", J({"region": q["region"]}))))
    need(l.plain("server_start", s, l.token(20)))
    ln = U64(need(l.handle("server_listen", s, NONE, PORT, 1)))

    def run():
        while True:
            st, x = l.handle("listener_accept", ln, NONE)
            if st != OK:
                return
            threading.Thread(target=talk, args=(x,), daemon=True).start()

    threading.Thread(target=run, daemon=True).start()
    return {"address": json.loads(need(l.text("info", s, NONE)))["address"]}


def dial(q):
    global c, h
    drop()
    t = clock()
    c = U64(need(l.handle("client_new", J({"address": q["address"]}))))
    s, h_ = l.handle("client_dial", c, l.token(q.get("most", 30)), PORT, 1)
    if s != OK:
        drop()
        return {"failed": str(h_)[:80], "after": clock() - t}
    h = h_
    t1 = clock()
    got = l.read_all(h, l.token(30), 100)[1]
    return {"dial": t1 - t, "word": clock() - t, "whole": len(got) == 100}


def path(q):
    """Until the way is direct: for at most so many seconds."""
    t = clock()
    while True:
        s, e = l.text("client_disco_ping", c, l.token(2))
        e = json.loads(e)["endpoint"] if s == OK else ""
        if e or clock() - t > q.get("most", 8):
            return {"way": "relay" if not e else "6" if e.startswith("[") else "4", "after": clock() - t}
        time.sleep(0.05)


def ask(q):
    out = []
    for _ in range(q.get("times", 5)):
        t = clock()
        need(l.write_all(h, NONE, b"u" + (100).to_bytes(8, "big") + b"a" * 100)[:1] + (0,)), need(l.read_all(h, l.token(30), 1))
        out.append(clock() - t)
        time.sleep(0.02)
    return {"ask": out}


def move(q):
    n, up = q["n"], q["way"] == "up"
    t = clock()
    l.write_all(h, NONE, (b"u" if up else b"d") + n.to_bytes(8, "big") + (b"u" * n if up else b""))
    s, got, why = l.read_all(h, l.token(q.get("most", 200)), 1 if up else n)
    return {"took": clock() - t, "whole": len(got) == (1 if up else n)}


def steady(q):
    """For so many seconds, whole ones counted at the taking side. It ends the connection."""
    ms = int(q["s"] * 1000)
    t = clock()
    if q["way"] == "up":
        l.write_all(h, NONE, b"r" + bytes(8))
        pour(h, q["s"])
        n = int.from_bytes(l.read_all(h, l.token(60), 8)[1], "big")
    else:
        l.write_all(h, NONE, b"s" + ms.to_bytes(8, "big"))
        n = drain(h)
    return {"bytes": n, "took": clock() - t}


does = {"serve": serve, "dial": dial, "path": path, "ask": ask, "move": move, "steady": steady, "used": lambda q: used() | {"net": net()}, "drop": lambda q: drop() or {}}
print(json.dumps({"up": True}), flush=True)
for line in sys.stdin:
    q = json.loads(line)
    try:
        a = does[q["op"]](q)
    except BaseException as e:
        a = {"failed": f"{type(e).__name__}: {e}"[:200]}
    print(json.dumps(a), flush=True)
os._exit(0)
