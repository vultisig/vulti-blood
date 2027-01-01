#!/usr/bin/env python3
"""app.py IROH_CHECK LIBVULTI_NET IROH_RELAY [PART ...]: blood/net/iroh/app against the released app's library, through the real iroh-relay
1.7.0. Run it by ../../tailcat-peer/loopback.sh in an empty folder. One line for each check; the exit code is the number of bad ones."""
import os, subprocess, sys, threading, time
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from node import *

Blood.program, Released.lib, Relay.program = (os.path.abspath(p) for p in sys.argv[1:4])
bad = []
def ok(what, good, seen=""):
    print(("ok: " if good else "BAD: ") + what + ("" if good else f"   {seen}"), flush=True)
    if not good: bad.append(what)
def both(*calls):
    out = [None] * len(calls)
    def run(i): out[i] = calls[i]()
    ts = [threading.Thread(target=run, args=(i,)) for i in range(len(calls))]
    for t in ts: t.start()
    for t in ts: t.join()
    return out
def joined(a, b, kind=0, to=None):
    """A connection that `a` dials."""
    return both(lambda: a.dial(to or b.address(), kind), lambda: b.accept(kind))
PAIRS = ((Blood, Blood), (Blood, Released), (Released, Blood))
def names(a, b): return f"{a.__name__} dials {b.__name__}"
def on(relays, a, b, ca="", **k): return a(relays, ca), b(relays, ca)

def talk(what, relay, ca=""):
    for A, B in PAIRS:
        a, b = on([relay.url], A, B, ca)
        n = f"{what}, {names(A, B)}"
        for kind in (0, 1):
            c, d = joined(a, b, kind)
            ok(f"{n}, kind {kind}: connected", c and d, (c, d, getattr(a, "why", "")))
            if not (c and d): continue
            # The one who accepts speaks first.
            ok(f"{n}: by the relay, both say so", not a.direct(c) and not b.direct(d))
            r = both(lambda: b.write(d, 1, 9), lambda: a.read(c, 1, 9))
            ok(f"{n}: one byte from the accepter", r == [True, "right"] or r[0] and r[1].startswith("right"), r)
            r = both(lambda: a.write(c, 3_000_000, 1), lambda: b.read(d, 3_000_000, 1), lambda: b.write(d, 2_000_000, 2), lambda: a.read(c, 2_000_000, 2))
            ok(f"{n}: 3 MB and 2 MB at once", r[0] and r[2] and r[1].startswith("right") and r[3].startswith("right"), r)
            # The last bytes, the end, and hanging up at once: nothing is lost.
            r = both(lambda: (a.write(c, 200_000, 3), a.finish(c), a.end(c)), lambda: (b.read(d, 200_000, 3), b.eof(d)))
            ok(f"{n}: the last 200 KB and the end, hung up at once", r[1][0].startswith("right") and r[1][1] in ("end", "broken"), r)
            b.end(d)
        for x in (a, b):
            t, code = x.close()
            ok(f"{n}: closed in {t:.2f} s", code == 0 and t < 3, (t, code))

def plain(): r = Relay(4100); time.sleep(0.4); talk("http", r); r.down()
def tls():
    r = Relay(4110, certs()); time.sleep(0.4); talk("https", r, "certs/ca.pem"); r.down()
def certs():
    if not os.path.exists("certs"):
        os.mkdir("certs"); subprocess.run(["sh", os.path.join(os.path.dirname(os.path.abspath(__file__)), "../relay/certs.sh"), "certs"], check=True)
    return os.path.abspath("certs")

def judged():
    """The app judges the relay's certificates, as on an iPhone, which tells no roots: a stand-in (main.blood) that says what the file says."""
    import ssl
    c = certs(); wrong = c + "-other"; os.makedirs(wrong, exist_ok=True)
    for x in ("pem", "key"): open(f"{wrong}/good.{x}", "w").write(open(f"{c}/other.{x}").read())
    r, r2, w = Relay(4180, c), Relay(4181, c), Relay(4182, wrong); time.sleep(0.4)
    der = ssl.PEM_cert_to_DER_cert(open(f"{c}/good.pem").read()).hex()
    def node(judge, *relays):
        node.n += 1; f = f"judge{node.n}"; os.mkdir(f); open(f"{f}/answer", "w").write(judge); open(f"{f}/asked", "w").close()
        b = Blood([x.url for x in relays], cwd=f); b.asked = lambda: [l.split(" ") for l in open(f"{f}/asked").read().split("\n") if l]
        return b
    node.n = 0
    for name, A, B in (("two of ours", lambda: node("yes 0", r), lambda: node("yes 0", r)), ("with the released", lambda: node("yes 0", r), lambda: Released([r.url], f"{c}/ca.pem"))):
        a, b = A(), B(); t = time.time(); at = a.address(); t = time.time() - t
        ok(f"a yes, {name}: an address after {t * 1000:.0f} ms", at and t < 1.5, at)
        q = a.asked(); ok("  asked with this relay's own certificate and host, and nothing else", q and all(x == ["localhost", der] for x in q), [(x[0], len(x)) for x in q])
        x, y = joined(a, b); ok("  connected", x and y, (x, y))
        z = both(lambda: a.write(x, 200_000, 1), lambda: b.read(y, 200_000, 1), lambda: b.write(y, 200_000, 2), lambda: a.read(x, 200_000, 2)) if x and y else [0, "", 0, ""]
        ok("  200 KB each way", z[1].startswith("right") and z[3].startswith("right"), z)
        x, y = joined(b, a); ok("  and dialled the other way", x and y, (x, y))
        a.close(); b.close()
    a = node("yes 0", r, r2); at = a.address(); ok("two relays: one is the home", at.endswith((r.url, r2.url)), at)
    (r if at.endswith(r.url) else r2).down(); then = a.address(60000, at); ok("  it goes: the other one", then and then != at, then); a.close()
    (r if at.endswith(r.url) else r2).up(); time.sleep(0.4)
    a = node("yes 1000", r); t = time.time(); at = a.address(12000); t = time.time() - t
    ok(f"a yes that takes a second each time: an address after {t:.1f} s", at and 1 < t < 4, at); a.close()
    a = node("no 0", r); at = a.address(4000); ok("a no: no address", at == "" and a.asked(), (at, len(a.asked())))
    ok(f"  and it is not asked without end ({len(a.asked())} times in 4 s)", len(a.asked()) < 25); a.close()
    a = node("yes 0", w); at = a.address(3000); ok("a certificate for another host: refused, nobody is asked", at == "" and a.asked() == [], (at, len(a.asked()))); a.close()
    a = Blood([r.url]); at = a.address(3000); ok("no judge, and the system does not know its root: refused", at == "", at); a.close()
    a = node("yes 6000", r); at = a.address(2000); t = time.time(); a(f"end {a.node}"); t = time.time() - t; gone, code = a.close()
    # The very last call waits for it, as for a name lookup, and as tailcat's does.
    ok(f"it does not answer for 6 s: no address, the node ends in {t:.2f} s, the program after {gone:.1f} s", at == "" and t < 0.3 and code == 0 and gone < 7, (at, t, gone, code))
    for x in (r, r2, w): x.down()

def far():
    """Each at a relay of its own: the dialler joins the other's."""
    x, y = Relay(4120), Relay(4121); time.sleep(0.4)
    for A, B in PAIRS:
        a, b = A([x.url]), B([y.url])
        ok(f"{names(A, B)} at another relay: the addresses", x.url in a.address() and y.url in b.address(), (a.address(), b.address()))
        to = b.address(); t = time.time(); c, d = joined(a, b, 0, to); t = time.time() - t
        # QUIC would say it again after a second.
        ok(f"{names(A, B)} at another relay: connected in {t * 1000:.0f} ms", c and d and t < 0.8)
        r = both(lambda: a.write(c, 100_000, 1), lambda: b.read(d, 100_000, 1), lambda: b.write(d, 100_000, 2), lambda: a.read(c, 100_000, 2)) if c and d else (c, d)
        ok(f"{names(A, B)} at another relay: 100 KB each way", len(r) == 4 and r[1].startswith("right") and r[3].startswith("right"), r)
        a.close(); b.close()
    x.down(); y.down()

def ends():
    r = Relay(4130); time.sleep(0.4)
    for A, B in PAIRS:
        n = names(A, B); a, b = on([r.url], A, B); c, d = joined(a, b)
        # A half-closed stream still goes the other way.
        t = time.time(); r1 = both(lambda: a.finish(c), lambda: (b.eof(d), b.write(d, 5000, 4)), lambda: a.read(c, 5000, 4))
        ok(f"{n}: one side has finished, the other still speaks", r1[1] == ("end", True) and r1[2].startswith("right"), r1)
        ok(f"{n}: finish is back once all has arrived", time.time() - t < 1, time.time() - t)
        t = time.time(); r1 = both(lambda: a.eof(c), lambda: (time.sleep(0.2), b.end(d)))
        ok(f"{n}: a read that waits ends when the other hangs up", r1[0] == "broken" and time.time() - t < 1.5, (r1, time.time() - t))
        c, d = joined(a, b); t = time.time(); r1 = both(lambda: b.eof(d), lambda: (time.sleep(0.2), a.end(c)))
        ok(f"{n}: and the other way round", r1[0] == "broken" and time.time() - t < 1.5, (r1, time.time() - t))
        c, d = joined(a, b)
        t = time.time(); r1 = both(lambda: b.eof(d), lambda: (time.sleep(0.2), a.close()))
        ok(f"{n}: and when the other's node closes", r1[0] == "broken" and time.time() - t < 2.5, (r1, time.time() - t))
        b.close()
    r.down()

def together():
    """The first bytes come with or right after the one that opens the stream, and nothing after them."""
    r = Relay(4200); time.sleep(0.4)
    for A, B in PAIRS:
        a, b = on([r.url], A, B); to = b.address(); a.address()
        for n in (1, 700):
            c = a.dial(to); a.write(c, n, 5); time.sleep(0.3); d = b.accept(0); x = both(lambda: b.read(d, n, 5), lambda: (time.sleep(3), a.end(c)))[0]
            ok(f"{names(A, B)}: {n} bytes at once after the first", x.startswith("right"), x)
        a.close(); b.close()
    for B in (Blood, Released):
        b = B([r.url]); to = b.address(); a = other("eager", r); c = a.dial(to); d = b.accept(0); x = both(lambda: b.read(d, 3, 5), lambda: (time.sleep(2), a.end(c)))[0]
        ok(f"to {B.__name__}: 3 bytes in one piece with the first", x.startswith("right"), x)
        a.close(); b.close()
    r.down()

def nobody():
    r = Relay(4140); time.sleep(0.4)
    b = Blood([r.url]); a = b.address()
    t = time.time(); ok("a device that is not there: 0 when the time is over", b.dial("vn" + "11" * 32 + "," + r.url, 0, 1500) == 0 and 1.3 < time.time() - t < 2, time.time() - t)
    for w in ("", "vn", "xx" + a[2:], a.split(",")[0], a.replace("vn", "vn0"), a.split(",")[0] + ",ftp://x/", "vnzz" + a[4:], a.split(",")[0] + ",http://example.com/"):
        t = time.time(); ok(f"not an address ({w[:12]}...{w[-12:]}): 0 at once", b.dial(w or "-", 0, 5000) == 0 and time.time() - t < 0.3)
    s = b("stopper"); t = time.time(); d = b.send(f"dial {b.node} vn{'22' * 32},{r.url} 0 20000 {s}"); time.sleep(0.3); b(f"cancel {s}")
    ok("a dial that is cancelled", b.wait(d, 2).startswith("0 "), d)
    s = b("stopper"); b(f"cancel {s}"); t = time.time()
    ok("  or was before", b.dial("vn" + "22" * 32 + "," + r.url, 0, 5000, s) == 0 and time.time() - t < 0.3)
    w = b.send(f"accept {b.node} 0"); time.sleep(0.2); b(f"end {b.node}")
    ok("accept is back when the node ends", b.wait(w, 2) == "0")
    ok("  which has no address then", b.address(100) == "")
    # The key and the address are the released app's for the same 32 bytes.
    k = bytes(range(32)); x, y = Blood([r.url], key=k.hex()), Released([r.url], key=k)
    ok("the same key has the same address", x.address() == y.address() != "", (x.address(), y.address()))
    ok("no key, no node", Blood([r.url], key="00" * 32).node == "0")
    t, code = b.close(); ok("closed", code == 0 and t < 3, (t, code))
    x.close(); y.close(); r.down()

def other(what, relay):
    """A node of IROH_CHECK-WHAT, a copy that does something else (stage.py)."""
    real = Blood.program; Blood.program = f"{real}-{what}"
    try: return Blood([relay.url])
    finally: Blood.program = real

def strangers():
    """What connects and says nothing, or begins with another byte, is not handed on, and is dropped: the first after 15 s, as by the released app."""
    r = Relay(4190); time.sleep(0.4)
    def one(what, B):
        a = other(what, r); b = B([r.url]); to = b.address(); c = a.dial(to); x = a.send(f"eof {c}"); y = b.accept(0)
        end, _, t = a.wait(x, 20).partition(" "); t = int(t) / 1000 if t.isdigit() else 99; a.close(); b.close()
        return (c != 0, y, end, t)
    for what, low, high in (("silent", 14, 17), ("wrong", 0, 1)):
        for B in (Blood, Released):
            x = one(what, B); ok(f"{what}, to {B.__name__}: connected, not handed on, dropped ({x[3]:.1f} s)", x[0] and x[1] == 0 and x[2] == "broken" and low <= x[3] <= high, x)

def relay_lost():
    for A, B in PAIRS:
        n = names(A, B); r = Relay(4150 + PAIRS.index((A, B))); time.sleep(0.4)
        a, b = on([r.url], A, B); c, d = joined(a, b)
        both(lambda: a.write(c, 1000, 1), lambda: b.read(d, 1000, 1))
        r.down(); time.sleep(2); r.up()
        t = time.time(); x = both(lambda: a.write(c, 100_000, 2), lambda: b.read(d, 100_000, 2))
        ok(f"{n}: goes on when its relay is back", x[0] and x[1].startswith("right"), x)
        print(f"    after {time.time() - t:.1f} s", flush=True); a.close(); b.close(); r.down()

def home():
    """The home relay goes away for good: another one is found and the address says so."""
    x, y = Relay(4160), Relay(4161); time.sleep(0.4)
    for A in (Blood, Released):
        a = A([x.url, y.url]); was = a.address(); mine, other = (x, y) if x.url in was else (y, x)
        ok(f"{A.__name__}: an address with one of its relays", mine.url in was, was)
        mine.down(); t = time.time(); now = a.address(60000, was)
        ok(f"{A.__name__}: after the home relay has gone, the other", other.url in now, now); print(f"    after {time.time() - t:.1f} s", flush=True)
        b = Blood([other.url]); c, d = joined(b, a)
        ok(f"{A.__name__}: is reached there", c and d); a.close(); b.close(); mine.up(); time.sleep(0.4)
    x.down(); y.down()

def also():
    """Reachable at a second relay beside the home, while it is on the list; and the times to the relays."""
    x, y, z = Relay(4190), Relay(4191), Relay(4192, certs()); time.sleep(0.4)
    slow = subprocess.Popen([sys.executable, "-I", os.path.join(os.path.dirname(os.path.abspath(__file__)), "slow.py"), "40", "127.0.0.1:4193=127.0.0.1:4192"]); time.sleep(0.3)
    far = "https://localhost:4193/"
    a = Blood([x.url, far], "certs/ca.pem"); home = a.address(); ok("the near relay is home", x.url in home, home)
    t = {k: (int(us), int(age)) for k, us, age in (m.split(",") for m in a(f"times {a.node}").split())}
    # By TLS: slow.py's own beginning takes a way there and back too, and is over by the time of the question.
    ok("the times to both: one way there and back", set(t) == {x.url, far} and t[x.url][0] < 30_000 and 80_000 <= t[far][0] < 130_000 and all(v[1] < 5000 for v in t.values()), t)
    there = home.replace(x.url, y.url)
    for B in (Blood, Released):
        b = B([y.url]); b.address()
        c = b.dial(there, 0, 2500); ok(f"{B.__name__} at the other relay: nobody there", not c, c)
        a(f"also {a.node} {y.url} {x.url} not-a-relay"); time.sleep(0.5)
        c, d = joined(b, a, 0, there); ok(f"{B.__name__}: it is there once told to be", c and d, (c, d))
        ok(f"{B.__name__}: and its address is as before", a.address() == home)
        r = both(lambda: b.write(c, 100_000, 1), lambda: a.read(d, 100_000, 1), lambda: a.write(d, 100_000, 2), lambda: b.read(c, 100_000, 2)) if c and d else (c, d)
        ok(f"{B.__name__}: 100 KB each way", len(r) == 4 and r[1].startswith("right") and r[3].startswith("right"), r)
        y.down(); time.sleep(1); y.up(); time.sleep(12)
        b.close(); b = B([y.url]); b.address(); c, d = joined(b, a, 0, there); ok(f"{B.__name__}: and again after that relay was away", c and d, (c, d)); b.close()
        a(f"also {a.node}"); time.sleep(64)
    b = Blood([y.url]); b.address(); c = b.dial(there, 0, 2500); ok("off the list it leaves after a minute", not c, c)
    c, d = joined(b, a); ok("and is at its home", c and d); b.close(); a.close(); slow.kill(); x.down(); y.down(); z.down()

def states():
    """What `state` says of a connection, and when the bell rings."""
    r = Relay(4195); r.down(); f = open(r.file).read(); open(r.file, "w").write(f.replace("4195/", "4196/")); r.up(); time.sleep(0.4)     # it answers to the URL that it is dialled by
    slow = subprocess.Popen([sys.executable, "-I", os.path.join(os.path.dirname(os.path.abspath(__file__)), "slow.py"), "20", "127.0.0.1:4196=127.0.0.1:4195"]); time.sleep(0.3)
    names_ = "way rtt least rate waiting sent lost heard serial acked".split()
    def state(x, c):
        s = x(f"state {c}").split(); return dict(zip(names_, [s[0]] + [int(v) for v in s[1:]])) if len(s) > 1 else None
    for B in (Blood, Released):
        n = f"with {B.__name__}"; a, b = Blood(["http://127.0.0.1:4196/"]), B(["http://127.0.0.1:4196/"]); a.address(); c, d = joined(a, b); ok(f"{n}: linked", c and d, (c, d, a.address(), b.address())); state(a, c); time.sleep(0.1); s = state(a, c)
        ok(f"{n}: by the relay, 80 ms there and back", s and s["way"] == "relay" and 75_000 < s["least"] <= s["rtt"] < 130_000 and s["waiting"] == 0, s)
        time.sleep(1.5); s2 = state(a, c); ok(f"{n}: at rest: nothing new, and when the other was last heard", s2 and s2["acked"] == s["acked"] and s2["serial"] == s["serial"] and 1000 < s2["heard"] < 5500, s2)
        bell = a.send("watch 4000"); time.sleep(0.5); seen = []; done = []
        def look():
            while not done: seen.append({**state(a, c), "t": time.time()}); time.sleep(0.01)
        q = threading.Thread(target=look); q.start()
        w = both(lambda: a.write(c, 6_000_000, 1), lambda: b.read(d, 6_000_000, 1)); time.sleep(0.3); done.append(1); q.join()
        s3 = state(a, c); on = [x["t"] for x, y in zip(seen, seen[1:]) if x["acked"] != y["acked"]]; t = on[-1] - on[0]; rang = [int(v) for v in a.wait(bell).split()]; ok(f"{n}: 6 MB went", w[1].startswith("right"), w)
        ok(f"{n}: all of it is acknowledged, and nothing waits", s3["acked"] == s2["acked"] + 6_000_000 and s3["waiting"] == 0 and s3["heard"] < 5500 and s3["sent"] > s2["sent"] + 4000, (s2, s3))
        ok(f"{n}: it only rises", all(x["acked"] <= y["acked"] for x, y in zip(seen, seen[1:])) and len({x["acked"] for x in seen}) > 10, len(seen))
        ok(f"{n}: the rate is what it was, within a half", 0.5 * 6e6 / t < s3["rate"] < 3 * 6e6 / t, (s3["rate"], 6e6 / t))
        ok(f"{n}: the bell rang while it went, not before and not without end", rang and rang[0] >= 450 and 10 < len(rang) < 4000 / 20 + 5, rang)
        bell = a.send("watch 1500"); time.sleep(0.5); b.end(d); a.eof(c); a.end(c); time.sleep(0.2); ok(f"{n}: and when it ended", len(a.wait(bell).split()) >= 1 and state(a, c) is None); a.close(); b.close()
    slow.kill(); r.down()
def elsewhere():
    """The address names a relay where the device is no more: it is looked for at the others of the map. ROUNDS (12) for each pair, from every relay to every other; both nodes are new each time."""
    rs = [Relay(4170 + i) for i in range(4)]; time.sleep(0.4); urls = [r.url for r in rs]; pairs = [(i, j) for i in range(4) for j in range(4) if i != j]
    for B in (Blood, Released):
        took = []
        for k in range(int(os.environ.get("ROUNDS", 12))):
            i, j = pairs[k % 12]; a, b = Blood(urls), B([urls[j]]); at = b.address(); a.address(); a(f"known {a.node} {at}"); t = time.time(); c, d = joined(a, b, 1, at.replace(urls[j], urls[i])); t = time.time() - t
            r = both(lambda: a.write(c, 50_000, 1), lambda: b.read(d, 50_000, 1), lambda: b.write(d, 50_000, 2), lambda: a.read(c, 50_000, 2)) if c and d else ("no",)
            if len(r) != 4 or not (r[1].startswith("right") and r[3].startswith("right")): took.append(99)
            else: took.append(t)
            if k == 0 and c and d:
                a.end(c); b.end(d); t = time.time(); c, d = joined(a, b, 1, at.replace(urls[j], urls[i])); t = time.time() - t; ok(f"{B.__name__}: found there at once the next time", c and d and t < 0.3, t)
            a.close(); b.close()
        ok(f"{B.__name__}: {len(took)} times at another relay than its address says: found each time", max(took) < 2, sorted(took)[-5:]); print(f"    {sorted(took)[len(took) // 2]:.2f} s, at worst {max(took):.2f}", flush=True)
    a, b = Blood(urls), Blood([urls[2]]); at = b.address(); a.address(); far = at.replace(urls[2], urls[0]); n = []
    for how in ("", "", "waited", ""):
        if how: a(f"waited {a.node} {far}")
        n.append(bool(a.dial(far, 1, 2500)))
    ok("another person's device: looked for once from the start, then only when somebody waits for it", n == [True, False, True, False], n); c, d = joined(a, b, 0, far); ok("and behind a code always", c and d, (c, d)); a.close(); b.close()
    a = Blood(urls); a.address(); gone = Blood([urls[1]]); at = gone.address(); gone.close(); t = time.time(); c = a.dial(at, 0, 3000); t = time.time() - t; ok("one that is nowhere: no answer, in its time", not c and 2.9 < t < 3.5, (c, t)); a.close()
    for r in rs: r.down()

def stranded():
    """A link by a relay that is gone for good while others are there ends soon, on both sides, and the next goes by another; with all relays gone it is the network, and the link waits."""
    rs = [Relay(4220 + i) for i in range(3)]; time.sleep(0.4); urls = [r.url for r in rs]
    a, b = Blood(urls), Blood(urls); at = b.address(); a.address(); a(f"known {a.node} {at}"); c, d = joined(a, b, 1, at); mine = next(r for r in rs if r.url in at)
    mine.down(); t = time.time(); r = both(lambda: (a.eof(c), time.time() - t), lambda: (b.eof(d), time.time() - t)); ok("its relay gone for good: both sides know within 9 s", all(x[0] == "broken" and x[1] < 9 for x in r), r)
    now = b.address(20000, at); ok("and the other has a new home by then", time.time() - t < 10 and now != at, (now, time.time() - t)); c, d = joined(a, b, 1, at); ok("dialled by its old address: found", c and d, (c, d)); mine.up(); time.sleep(0.5)
    at = b.address(); now = time.time(); c, d = joined(a, b, 1, at); mine = next(r for r in rs if r.url in at); lost = 0
    for k in range(5):
        mine.down(); time.sleep(4.5); mine.up(); time.sleep(1.5)
        w = a.write(c, 1000, 1)
        if not w: lost += 1; c, d = joined(a, b, 1, b.address()); mine = next(r for r in rs if r.url in b.address())
    ok("a relay that comes and goes, 5 times in 30 s: at most one link is ended", lost <= 1, lost)
    a.close(); b.close(); a, b = Blood(urls), Blood(urls); at = b.address(); a.address(); c, d = joined(a, b, 1, at)
    for x in rs: x.down()
    time.sleep(10)
    for x in rs: x.up()
    t = time.time(); r = both(lambda: a.write(c, 50_000, 1), lambda: b.read(d, 50_000, 1)); ok("all relays gone for 10 s: the link stays", r[1].startswith("right") and time.time() - t < 8, (r, time.time() - t)); a.close(); b.close()
    for x in rs: x.down()

def meets():
    """A direct way is looked for with the vault's own devices alone, and not with another person's, though that one is known; whoever dials, and the released app too."""
    here = "http://127.0.0.1:4299/"; r = Relay(4199, also=here); time.sleep(0.4); own = dict(PATHS="7", NO_DIRECT="1")
    def seen(x, y, c, d, limit):
        t = time.time()
        while time.time() - t < limit:
            if x.direct(c) or y.direct(d): return time.time() - t
            time.sleep(0.05)
    for who in ("nobody", "friends", "known"):
        for A, B in PAIRS:
            a, b = A([r.url], **(own if A is Blood else {})), B([r.url], **(own if B is Blood else {})); at, of = b.address(), a.address()
            if who != "nobody":
                if A is Blood: a(f"{who} {a.node} {at}")
                if B is Blood: b(f"{who} {b.node} {of}")
            c, d = joined(a, b, 1, at); t = seen(a, b, c, d, 6 if who != "known" else 12)
            ok(f"{names(A, B)}, {who}: " + ("directly" if who == "known" else "never directly"), c and d and (t is not None) == (who == "known"), (c, d, t))
            x = both(lambda: a.write(c, 50_000, 1), lambda: b.read(d, 50_000, 1)); ok(f"{names(A, B)}, {who}: and all goes through", x[1].startswith("right"), x)
            if who == "known" and A is B:
                a(f"friends {a.node} {at}"); b(f"friends {b.node} {of}"); t = time.time()
                while (a.direct(c) or b.direct(d)) and time.time() - t < 5: time.sleep(0.05)
                ok("no longer of this vault: by the relay again", time.time() - t < 2, time.time() - t); x = both(lambda: a.write(c, 50_000, 3), lambda: b.read(d, 50_000, 3)); ok("and all goes through", x[1].startswith("right"), x)
            a.close(); b.close()
    # A relay that says that a stranger is one of ours: the key that it proves counts, and not the relay's word.
    a, ours = Blood([r.url], **own), Blood([r.url], **own); stranger = a.address(); mine = ours.address()
    liar = subprocess.Popen([sys.executable, "-I", os.path.join(os.path.dirname(os.path.abspath(__file__)), "liar.py"), str(r.port + 100), str(r.port), stranger[2:66], mine[2:66]]); time.sleep(0.5)
    b = Blood([here], **own); at = b.address().replace(here, r.url); b(f"known {b.node} {mine}"); a(f"known {a.node} {at}"); c, d = joined(a, b, 1, at); t = seen(a, b, c, d, 6)
    ok("a stranger whom the relay calls one of ours: linked, and never directly", c and d and t is None, (c, d, t))
    for x in (a, b, ours): x.close()
    liar.kill(); r.down()

def pair():
    """Two devices whose home is far from both, and a relay that is near: a second path by it, in the one connection (`also_by`)."""
    certs(); near, behind = Relay(4196), Relay(4197, certs()); far = "https://localhost:4198/"
    slow = subprocess.Popen([sys.executable, "-I", os.path.join(os.path.dirname(os.path.abspath(__file__)), "slow.py"), "40", "127.0.0.1:4198=127.0.0.1:4197"]); time.sleep(0.5)
    def over(what, x, y, c, d, n=50_000):
        t = time.time(); r = both(lambda: x.write(c, n, 1), lambda: y.read(d, n, 1), lambda: y.write(d, n, 2), lambda: x.read(c, n, 2)); t = time.time() - t
        ok(what, r[1].startswith("right") and r[3].startswith("right") and t < 5, (r, t)); return t
    def until(what, f, limit):
        t = time.time()
        while not f() and time.time() - t < limit: time.sleep(0.02)
        t = time.time() - t; ok(f"{what}, within {limit} s", t < limit, t)
    a, b = Blood([far], "certs/ca.pem", PATHS="7", NO_DIRECT="1"), Blood([far], "certs/ca.pem", PATHS="7", NO_DIRECT="1"); at = b.address(); a.address(); c, d = joined(a, b, 1, at)
    by = lambda: (a(f"relay {c}").strip(), b(f"relay {d}").strip()); until("by the far relay, both say so", lambda: by() == (far, far), 3)
    ok("the side that was dialled can't ask", b(f"by {d} {near.url}") == "true"); ok("and what is no relay isn't taken", a(f"by {c} nonsense") == "false")
    a(f"by {c} {near.url}"); time.sleep(1.5); ok("nobody is at the near one: it stays as it was", by() == (far, far), by()); over("and all goes through", a, b, c, d)
    b(f"also {b.node} {near.url}"); until("the other says that it is there", lambda: set(b(f"stays {b.node}").split()) == {far, near.url}, 2)
    until("both go by the near one", lambda: by() == (near.url, near.url), 4); over("and all goes through", a, b, c, d, 1_000_000)
    near.down(); t = time.time(); over("the near relay is gone: on by the far one, nothing lost", a, b, c, d); until("both say so", lambda: by() == (far, far), 5)
    near.up(); until("it is back, and used again", lambda: by() == (near.url, near.url), 20); over("and all goes through", a, b, c, d)
    behind.down(); time.sleep(6); over("the relay it began with is gone: the link stays", a, b, c, d); behind.up(); time.sleep(1); over("and when it is back", a, b, c, d)
    a.close(); b.close()
    a, b = Blood([far], "certs/ca.pem", PATHS="7"), Released([far], "certs/ca.pem"); at = b.address(); a.address(); c, d = joined(a, b, 1, at)
    a(f"by {c} {near.url}"); over("a released app at the other end: nothing changes", a, b, c, d); time.sleep(3); over("nor later", a, b, c, d); a.close(); b.close()
    a, b = Blood([far], "certs/ca.pem", PATHS="0"), Blood([far], "certs/ca.pem", PATHS="0"); at = b.address(); a.address(); c, d = joined(a, b, 1, at); b(f"also {b.node} {near.url}")
    a(f"by {c} {near.url}"); time.sleep(2); by(); time.sleep(0.3); ok("with one path alone nothing comes of it", by() == (far, far), by()); over("and all goes through", a, b, c, d); a.close(); b.close()
    slow.kill(); near.down(); behind.down()

def kin():
    """A device that is in nobody's list yet, by a relay that takes 50 KB a second: once the app has recognised it (`kin`), the megabytes that are on their way go directly."""
    own = dict(PATHS="7", NO_DIRECT="1"); r = Relay(4200, also="http://127.0.0.1:4201/", rate=50_000); home = "http://127.0.0.1:4201/"
    slow = subprocess.Popen([sys.executable, "-I", os.path.join(os.path.dirname(os.path.abspath(__file__)), "slow.py"), "20", "127.0.0.1:4201=127.0.0.1:4200"]); time.sleep(0.5)
    def until(f, limit):
        t = time.time()
        while time.time() - t < limit:
            if f(): return time.time() - t
            time.sleep(0.01)
    for A, B in PAIRS:
        for first in ("dialler", "other") if A is B else ("both",):
            a, b = A([home], **(own if A is Blood else {})), B([home], **(own if B is Blood else {})); at = b.address(); a.address(); c, d = joined(a, b, 1, at); e, f = joined(a, b, 1, at) if A is B else (0, 0); n = f"{names(A, B)}, {first} first"
            say = lambda x, h, yes="yes": x(f"kin {h} {yes}") if type(x) is Blood else None
            straight = lambda: a.direct(c) and b.direct(d); done = []
            def move(): done.append(both(lambda: a.write(c, 7_000_000, 1), lambda: b.read(d, 7_000_000, 1), lambda: b.write(d, 1_000_000, 2), lambda: a.read(c, 1_000_000, 2)))
            m = threading.Thread(target=move); m.start(); ok(f"{n}: linked, and not directly while much goes by the relay", c and d and until(lambda: a.direct(c) or b.direct(d), 2.5) is None and not done)
            if first != "both":
                say(*((a, c) if first == "dialler" else (b, d))); ok(f"{n}: the word of one is not enough", until(lambda: a.direct(c) or b.direct(d), 2) is None and not done)
            # Each side's addresses go by the relay, behind all that waits there.
            x, h = (a, c) if A is Blood else (b, d); until(lambda: len(x(f"state {h}").split()) > 1, 2); waits = int(x(f"state {h}").split()[1]) / 1e6; t = time.time()
            for x, h in (((b, d), (a, c)) if first == "dialler" else ((a, c), (b, d))): say(x, h)
            s = until(straight, 5); ok(f"{n}: directly after {(s or 0) * 1000:.0f} ms, where there and back took {waits * 1000:.0f} ms", s is not None and s < 4, (s, waits))
            m.join(20); t = time.time() - t; ok(f"{n}: 7 MB and 1 MB are there {t:.1f} s after the word", done and done[0][0] and done[0][2] and done[0][1].startswith("right") and done[0][3].startswith("right") and t < 8, (done, t))
            if A is B:
                y = both(lambda: a.write(e, 50_000, 3), lambda: b.read(f, 50_000, 3)); ok(f"{n}: another connection of the same two: never directly, and all goes through", y[1].startswith("right") and until(lambda: a.direct(e) or b.direct(f), 3) is None, y)
                x = (a, c) if first == "dialler" else (b, d); say(*x, "no"); s = until(lambda: not a.direct(c) and not b.direct(d), 3); ok(f"{n}: taken back by one: by the relay", s is not None, s)
                y = both(lambda: a.write(c, 50_000, 3), lambda: b.read(d, 50_000, 3)); ok(f"{n}: and all goes through", y[1].startswith("right"), y); ok(f"{n}: and stays there", until(lambda: a.direct(c) or b.direct(d), 2) is None)
                say(*x); s = until(straight, 5); ok(f"{n}: said again: directly after {(s or 0) * 1000:.0f} ms", s is not None and s < 1.5, s)
            a.close(); b.close()
    a, b = Blood([home], PATHS="0"), Blood([home], PATHS="0"); at = b.address(); a.address(); c, d = joined(a, b, 1, at); a(f"kin {c} yes"); b(f"kin {d} yes")
    ok("with one path alone nothing comes of it", c and d and until(lambda: a.direct(c) or b.direct(d), 3) is None); y = both(lambda: a.write(c, 50_000, 3), lambda: b.read(d, 50_000, 3)); ok("and all goes through", y[1].startswith("right"), y)
    a.close(); b.close(); slow.kill(); r.down()

def changed():
    """The relay was away for so long that the next attempt is seconds off: `changed` tries at once."""
    r = Relay(4170); time.sleep(0.4); b = Blood([r.url]); b.address(); r.down(); time.sleep(6); r.up(); time.sleep(0.3)
    a = Released([r.url]); to = b.address(100); b.changed(); t = time.time(); c, d = joined(a, b, 0, to)
    ok(f"changed: dialled again at once ({time.time() - t:.1f} s)", c and d and time.time() - t < 2.5); a.close(); b.close(); r.down()

def many():
    r = Relay(4180); time.sleep(0.4); b, a = Blood([r.url]), Released([r.url]); to = b.address(); a.address()
    # 16 wait at most; as in the released app, the rest are hung up on.
    cs = both(*[lambda: a.dial(to, 0) for _ in range(20)])
    ok("20 dials at once with nobody accepting: all connect", all(cs), cs); time.sleep(0.5)
    ds = both(*[lambda: b.send(f"accept {b.node} 0") for _ in range(16)]); got = [b.wait(t, 3) for t in ds]
    ok("  16 of them wait", all(g not in ("0", "NO ANSWER") for g in got), got)
    more = b.send(f"accept {b.node} 0"); ok("  and no more", b.wait(more, 1) == "NO ANSWER")
    t, code = b.close(); ok("  closed", code == 0 and t < 3, (t, code)); a.close(); r.down()

def given_up():
    """The real iroh (../src, PEER) gives a stream up and keeps the connection: ours ends it at once, and its 128 places stay free. As the released app's
    library does once the app lets go of a connection that broke."""
    peer = os.environ.get("PEER")
    if not peer: return print("NOT RUN: PEER is not named", flush=True)
    r = Relay(4200); time.sleep(0.4); env = {**os.environ, "RELAY": r.url}
    def serve(b, n, seen):
        for _ in range(n):
            c = b.accept(0)
            if not c: return
            b.write(c, 1, 9); seen.append(None); i = len(seen) - 1
            threading.Thread(target=lambda: seen.__setitem__(i, (b.eof(c), b.end(c))[0]), daemon=True).start()
    for B in (Blood, Released):
        for how, n in (("reset", 140), ("stop", 3), ("both", 3)):
            b = B([r.url]); to, seen = b.address(), []
            threading.Thread(target=serve, args=(b, n + 1, seen), daemon=True).start()
            # `stop` alone breaks only what ours would write, which the app sees when it writes: the other half goes on, as there.
            p = subprocess.run([peer, "give-up", to, str(n), how], env=env, capture_output=True, text=True); got = p.stdout.splitlines()
            say = " / ".join(got[-4:]); all_ended = f"ended {n} of {n}" in got
            if how == "stop": ok(f"{n} that want no more from {B.__name__}: kept, for they may still speak", f"ended 0 of {n}" in got and got[-1] == "then good", say)
            else:
                ok(f"{n} that {how} their stream, to {B.__name__}: all ended", all_ended and any("closed by peer: 0" in x for x in got), say)
                ok("  and a good one gets in", got[-1:] == ["then good"], say)
                ok("  the app is told of each", seen[:n].count("broken") == n, seen[:n])
            t, code = b.close(); ok(f"  closed in {t:.2f} s", code == 0 and t < 3, (t, code))
    for A in (Blood, Released):
        p = subprocess.Popen([peer, "take-up", "reset"], env=env, stdout=subprocess.PIPE, text=True); to = p.stdout.readline().strip()
        a = A([r.url]); c = a.dial(to); x = a.eof(c); a.end(c); got = p.stdout.read().strip()
        ok(f"{A.__name__} dials one that resets the stream: the app is told, and the connection ends", c and x == "broken" and got.startswith("ended closed by peer: 0"), (c, x, got)); a.close()
        # It wants no more: a write fails, and what it says still comes.
        p = subprocess.Popen([peer, "take-up", "stop"], env=env, stdout=subprocess.PIPE, text=True); to = p.stdout.readline().strip()
        a = A([r.url]); c = a.dial(to); time.sleep(0.5); early = p.poll(); w = a.write(c, 1000, 1), a.write(c, 1000, 1); x = a.read(c, 1000, 9); a.end(c); got = p.stdout.read().strip()
        ok("  one that wants no more: writes fail, what it says comes", c and early is None and not w[1] and x.startswith("right"), (c, early, w, x, got)); a.close()
        # An idle one is kept, longer than QUIC's 30 s, until the app ends it.
        p = subprocess.Popen([peer, "take-up", "none"], env=env, stdout=subprocess.PIPE, text=True); to = p.stdout.readline().strip()
        a = A([r.url]); c = a.dial(to); time.sleep(3); early = p.poll(); a.end(c); got = p.stdout.read().strip()
        ok(f"  a good one stays until the app ends it", c and early is None and got.startswith("ended closed by peer: 0"), (c, early, got)); a.close()
    r.down()

def crowd():
    """Strangers (the real iroh, PEER) hold every place there is for them; a device of the vault gets in all the same."""
    peer = os.environ.get("PEER")
    if not peer: return print("NOT RUN: PEER is not named", flush=True)
    r = Relay(4210); time.sleep(0.4)
    def memory(b): return int(next(l for l in open(f"/proc/{b.p.pid}/smaps_rollup") if l.startswith("Private_Dirty")).split()[1])
    for how, most in (("silent", 128), ("first", 32), ("sync", 16)):
        kind = 1 if how == "sync" else 0
        b, own, other = Blood([r.url]), Released([r.url]), Released([r.url]); to = b.address(); mine = own.address(); other.address()
        b(f"known {b.node} {mine}"); before = memory(b)
        took = []
        def serve():
            while True:
                c = b.accept(kind)
                if not c: return
                took.append(c)
        if how != "silent": threading.Thread(target=serve, daemon=True).start()
        p = subprocess.Popen([peer, "crowd", to, "140", how], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True); held = p.stdout.readline().strip(); after = memory(b)
        ok(f"{how}: {most} strangers get in, of 140", held == f"held {most}", held)
        if how == "silent": print(f"    {(after - before) / most:.1f} KB of memory for each", flush=True)
        n = len(took); x = other.dial(to, kind, 3000); time.sleep(0.3); seen = other.eof(x) if x else "refused"
        ok("  no other stranger", seen in ("refused", "broken") and len(took) == n, (x, seen))
        t = time.time(); c = own.dial(to, kind, 5000); t = time.time() - t
        if how == "silent": d = b.accept(kind)
        else:
            end = time.time() + 3
            while len(took) == n and time.time() < end: time.sleep(0.01)
            d = took[-1] if len(took) > n else 0
        g = both(lambda: own.write(c, 1000, 1), lambda: b.read(d, 1000, 1)) if c and d else None
        ok(f"  a device of the vault: at once ({t * 1000:.0f} ms)", g and g[0] and g[1].startswith("right") and t < 1, (c, d, t, g))
        # No longer of the vault: a stranger as any other.
        b(f"known {b.node}"); own.end(c); c = own.dial(to, kind, 3000); time.sleep(0.3); seen = own.eof(c) if c else "refused"
        ok("  and once it has left the vault it is a stranger", seen in ("refused", "broken"), (c, seen))
        p.stdin.write("\n"); p.stdin.flush(); print("   ", p.stdout.readline().strip(), "at the end", flush=True); p.wait(); own.close(); other.close(); b.close()
    r.down()

parts = dict(plain=plain, tls=tls, judged=judged, far=far, ends=ends, nobody=nobody, relay_lost=relay_lost, home=home, also=also, states=states, elsewhere=elsewhere, stranded=stranded, meets=meets, pair=pair, kin=kin, changed=changed, many=many, strangers=strangers, together=together, given_up=given_up, crowd=crowd)
for p in sys.argv[4:] or parts:
    print(f"-- {p}", flush=True)
    try: parts[p]()
    except Exception as e: ok(f"{p}: came to its end", False, repr(e))
print(f"{len(bad)} bad")
os._exit(min(len(bad), 99))
