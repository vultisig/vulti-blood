"""C interface: shot.py GO BLOOD RELAY.json|region OUT ROUNDS GAP DELAY_MS TRACE PAIR...
TRACE=1: every connection to the relay goes through a proxy in this process that notes time and TLS record sizes (nothing of the content), DELAY_MS each way is added.
RELAY: {"go":region,"blood":region} for the relay on this Mac, or one region (public)."""
import sys, os, socket, threading, time, json, collections
sys.path.insert(0, os.environ["LT"])
import live
from live import *
live.bad = 0
go, blood, rel, out, rounds, gap, delay, trace = sys.argv[1], sys.argv[2], json.load(open(sys.argv[3])), sys.argv[4], int(sys.argv[5]), float(sys.argv[6]), float(sys.argv[7])/1000, sys.argv[8] == "1"
rel = rel if "go" in rel else {"go": rel, "blood": rel}
libs = {"go": Lib(go), "blood": Lib(blood)}
for x in os.environ.get("EXTRA", "").split():
    k, p = x.split("="); libs[k] = Lib(p); rel[k] = rel["blood"]
T0 = time.monotonic(); L = threading.Lock(); f = open(out, "a"); conns = 0
def note(*a):
    with L: f.write("\t".join([f"{(time.monotonic()-T0)*1000:9.1f}"] + [str(x) for x in a]) + "\n"); f.flush()
class Rec:
    """TLS records' types and lengths, no content."""
    def __init__(s, who, d): s.b = b""; s.need = 0; s.who, s.d = who, d
    def feed(s, x):
        r = []; s.b += x
        while len(s.b) >= 5:
            n = int.from_bytes(s.b[3:5], "big")
            if len(s.b) < 5 + n: break
            r.append(f"{s.b[0]}:{n}"); s.b = s.b[5+n:]
        note("rec", s.who, s.d, len(x), " ".join(r) + (" +" if s.b else ""))
def proxy(who, host, port):
    l = socket.create_server(("127.0.0.1", 0), backlog=16)
    def carry(a, b, d, k):
        q = collections.deque(); more = threading.Condition(); rec = Rec(f"{who}#{k}", d)
        def go_():
            while True:
                with more:
                    while not q: more.wait()
                    at, x = q.popleft()
                time.sleep(max(0, at - time.monotonic()))
                try: b.sendall(x) if x else b.shutdown(socket.SHUT_WR)
                except OSError: return
                if not x: return
        threading.Thread(target=go_, daemon=True).start()
        while True:
            try: x = a.recv(65536)
            except OSError: x = b""
            if x: rec.feed(x)
            else: note("end", f"{who}#{k}", d)
            with more: q.append((time.monotonic() + delay, x)); more.notify()
            if not x: return
    def run():
        k = 0
        while True:
            a, _ = l.accept(); k += 1; t = time.monotonic(); note("accept", f"{who}#{k}")
            b = socket.create_connection((host, port)); note("tcp", f"{who}#{k}", f"{(time.monotonic()-t)*1000:.0f} ms")
            for s in (a, b): s.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
            threading.Thread(target=carry, args=(a, b, ">", k), daemon=True).start(); threading.Thread(target=carry, args=(b, a, "<", k), daemon=True).start()
    threading.Thread(target=run, daemon=True).start()
    return l.getsockname()[1]
def region(k, who):
    r = json.loads(json.dumps(rel[k]))
    if trace:
        n = r["Nodes"][0]; n["DERPPort"] = proxy(who, n["IPv4"], n.get("DERPPort", 443) or 443); n["IPv4"] = "127.0.0.1"; n["IPv6"] = "none"; r["Nodes"] = [n]
    return r
srv = {}
def serve(k, tag=""):
    global conns
    t = time.monotonic(); s, a = server(libs[k], region(k, f"S-{k}{tag}")); conns += 1
    note("call", f"S-{k}{tag}", "server_start back", f"{(time.monotonic()-t)*1000:.0f}")
    ln = U64(need(libs[k].handle("server_listen", s, NONE, 47823, 1)))
    threading.Thread(target=echoes, args=(libs[k], ln), daemon=True).start()
    return s, a
def back(l, h, n):
    data = os.urandom(n); t = time.monotonic(); first = []
    def rd():
        got = 0
        while got < n:
            s, b, e = l.read(h, NONE, 65536)
            if s != OK: return
            if not first: first.append(time.monotonic() - t)
            got += len(b)
        first.append(time.monotonic() - t)
    th = threading.Thread(target=rd); th.start(); l.write_all(h, NONE, data); th.join(60)
    return [x * 1000 for x in first]
pairs = sys.argv[9:]
for k in {p.split("-")[0] for p in pairs}: srv[k] = serve(k)
time.sleep(4)
print("pair\trun\tload\tnew\tdial\t1kB\t100kB first\t100kB all\t1kB again\tclose", flush=True)
for r in range(rounds):
    for p in pairs:
        time.sleep(gap); sk, ck = p.split("-"); l = libs[ck]; load = os.getloadavg()[0]; addr = srv[sk][1]
        note("==", p, r); t0 = time.monotonic()
        c = U64(need(l.handle("client_new", J({"address": addr})))); conns += 1; t1 = time.monotonic(); note("call", p, "client_new back")
        d = l.handle("client_dial", c, l.token(25), 47823, 1); t2 = time.monotonic(); note("call", p, "dial back", d[0])
        if d[0] != OK: print(p, r, "dial failed", d, flush=True); l.close(c); continue
        h = d[1]; a = back(l, h, 1000); note("call", p, "1kB back"); b = back(l, h, 100_000); note("call", p, "100kB back"); e = back(l, h, 1000); note("call", p, "1kB back again")
        t3 = time.monotonic(); l.close(h); l.close(c); t4 = time.monotonic()
        print(f"{p}\t{r}\t{load:.1f}\t{(t1-t0)*1000:.0f}\t{(t2-t1)*1000:.0f}\t{a[-1]:.0f}\t{b[0]:.0f}\t{b[-1]:.0f}\t{e[-1]:.0f}\t{(t4-t3)*1000:.0f}", flush=True)
for k, (s, a) in srv.items(): libs[k].close(s)
print("connections to the relay (at least):", conns); f.close(); os._exit(0)
