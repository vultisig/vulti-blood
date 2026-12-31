"""blood/net/road between itself, Tailscale's own library and plain sockets: road.py GO.so ROAD RELAY_JSON (../libtailcat/live.sh ... road ROAD).
A session is played, not sealed: `hello` and `finish` have nothing of the core in them."""
import base64
import pathlib
import queue
import signal
import socket
import subprocess
import sys
import threading

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent / "../libtailcat"))
import live
from live import *

go, road, relay = Lib(sys.argv[1]), sys.argv[2], json.load(open(sys.argv[3]))
only = os.environ.get("ROAD_ONLY", "")
roots = os.environ["SSL_CERT_FILE"]
open("area.json", "w").write(json.dumps(region(relay["derp_tls_port"])))
KIND = "_vbroad._tcp"
FINISH = '{"t":"finish","finish":"x"}'


class Road:
    n = 0

    def __init__(self, ways, name="Mac", port=47823, identity="none", area="area.json", **env):
        Road.n += 1
        self.p = subprocess.Popen([road, name, KIND, str(port), identity, area, roots, ways], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=open(f"err{Road.n}", "wb"), text=True, env={**os.environ, **{k: str(v) for k, v in env.items()}})
        self.address_file = f"address{Road.n}"
        assert self.p.stdout.readline() == "open\n"

    def __call__(self, line):
        self.p.stdin.write(line + "\n")
        self.p.stdin.flush()
        return self.p.stdout.readline().strip()

    def address(self, ms=8000):
        a = self(f"address {ms} {self.address_file}")
        return a

    def end(self):
        try:
            self.p.stdin.write("end\n")
            self.p.stdin.flush()
        except BrokenPipeError:
            pass
        last = self.p.stdout.read().strip()
        try:
            return self.p.wait(15), last
        except subprocess.TimeoutExpired:
            self.p.kill()
            return "hangs", last


def hello(sid):
    return f'{{"t":"hello","sid":"{sid}","response":"x"}}'


def met(h, g, sid, address="", ms=30000):
    """The guest dials, both come together: how long it took, or why not."""
    began = time.monotonic()
    g(f"dial {sid} {address}")
    if g(f"send {sid} g 0 ={hello(sid)}") != "sent":
        return None, "hello not taken"
    a = h(f"next {sid} h 0 {ms}")
    if not a.endswith(hello(sid)):
        return None, "host: " + a
    if h(f"send {sid} h 0 ={FINISH}") != "sent":
        return None, "finish not taken"
    b = g(f"next {sid} g 0 {ms}")
    if not b.endswith(FINISH):
        return None, "guest: " + b
    return time.monotonic() - began, "together"


def talk(h, g, sid, sizes=(100, 70_000, 1 << 20, 301)):
    """Frames both ways, by both at once."""
    for i, n in enumerate(sizes, 1):
        if h(f"send {sid} h {i} {n}") != "sent" or g(f"send {sid} g {i} {n}") != "sent":
            return False
    def came(x, w, i, n):
        r = x(f"next {sid} {w} {i} 20000")
        return r.startswith(f"frame {n}") and "WRONG" not in r

    return all(came(x, w, i, n) for i, n in enumerate(sizes, 1) for x, w in ((h, "h"), (g, "g")))


def part(what, f):
    if only and what not in only.split(","):
        return
    try:
        f()
    except Exception as e:
        ok(f"{what}: came to its end", False, repr(e)[:200])


def ways():
    for name, hw, gw, with_address, low, high in (("the local network alone", "l", "l", False, 0, 4), ("tailcat by the relay", "tr", "tr", True, 0, 3),
                                                  ("tailcat by any path", "t", "t", True, 0, 3), ("both: the local network first", "lt", "lt", True, 0, 1.5),
                                                  ("both, the host not on this network", "t", "lt", True, 0.9, 3)):
        h, g = Road(hw), Road(gw, "Phone")
        a = h.address()
        h("keep aa01:1")
        if name.startswith("both: "):
            time.sleep(2.5)  # its name is up: as with a code that is on screen for a moment
        took, why = met(h, g, "aa01", h.address_file if with_address else "")
        ok(f"{name}: together", took is not None and low <= took < high and a.startswith("address") and (a != "address 0") == ("t" in hw), f"{why} after {took and round(took, 2)} s, {a}")
        ok("  frames both ways, up to 1 MiB", took is not None and talk(h, g, "aa01"))
        want = "local" if "local" in name else "direct" if "r" not in hw else "relay"
        said = [x(f"way aa01 {want} 10000") for x in (h, g)]
        ok(f"  it goes {want}, say both", said == [f"way {want}"] * 2 and h("way aa99 x 0") == "way", str(said))
        ok("  one byte more than 1 MiB is not taken", h(f"send aa01 h 9 {(1 << 20) + 1}") == "refused")
        ok("  neither is over", h("over aa01 0") == "not over" and g("over aa01 0") == "not over")
        # What was sent still goes when the session is dropped right after.
        for i in range(5, 9):
            h(f"send aa01 h {i} 900000")
        h("keep")
        got = [g(f"next aa01 g {i} 15000") for i in range(5, 9)]
        ok("  the last frames arrive though the host has dropped it", all(x.startswith("frame 900000") for x in got) and g("over aa01 5000") == "over", str([x[:12] for x in got]))
        ok("  both close", h.end()[0] == 0 and g.end()[0] == 0)


def released():
    """What the released apps give out and this one, without iroh, has no use for: an iroh address inside the tailcat address, or alone."""
    vn = b"vn" + b"ab" * 32 + b",https://relay.example/"
    h = Road("lt")
    h.address()
    plain = open(h.address_file).read().strip()
    raw = base64.urlsafe_b64decode(plain[2:] + "=" * (-len(plain[2:]) % 4))
    ok("this device gives out no iroh address", b"\x62vn" not in raw)
    open("both", "w").write("tc" + base64.urlsafe_b64encode(bytes([raw[0] + 1]) + raw[1:] + b"\x62vn\x78" + bytes([len(vn)]) + vn).decode().rstrip("="))
    open("alone", "wb").write(vn)
    h("keep ae01:1")
    g = Road("t", "Phone")
    took, why = met(h, g, "ae01", "both")
    ok("a tailcat address with an iroh one in it: dialled by tailcat", took is not None and took < 5 and talk(h, g, "ae01", (50, 70_000)), why)
    g.end()
    h("keep ae02:1")
    g = Road("t", "Phone")
    g("dial ae02 alone"), g(f"send ae02 g 0 ={hello('ae02')}")
    ok("an iroh address alone: not dialled, over at once", g("over ae02 2000") == "over" and g("lost ae02") == "not found")
    g.end()
    g = Road("lt", "Phone")
    took, why = met(h, g, "ae02", "alone")
    ok("  and found on the local network", took is not None and took < 5 and g("way ae02 local 5000") == "way local", why)
    g.end(), h.end()


def counts(r):
    t = r("counted").split()
    return tuple(map(int, t[1:5])), tuple(map(int, t[6:10]))


def far_away(port, delay):
    """A port that is that one, with everything `delay` seconds later in each direction."""
    def carry(a, b):
        q = queue.Queue()
        def out():
            while True:
                due, d = q.get()
                time.sleep(max(0, due - time.monotonic()))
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
            q.put((time.monotonic() + delay, d))
            if not d:
                return
    def serve():
        while True:
            a = l.accept()[0]
            b = socket.create_connection(("127.0.0.1", port))
            for x in ((a, b), (b, a)):
                threading.Thread(target=carry, args=x, daemon=True).start()
    l = socket.create_server(("127.0.0.1", 0))
    threading.Thread(target=serve, daemon=True).start()
    return l.getsockname()[1]


def second():
    """Iroh beside tailcat, by a stand-in (stand.blood): the race, its counts and its times, as the released apps have them."""
    none = (0, 0, 0, 0)

    def go_(name, sid, host, guest, want_t, want_i, low=0, high=6, wait=1.0, address=None, area="area.json", **env):
        h, g = Road(host, area=area, **env.pop("h", {})), Road(guest, "Phone", area=area, **env.pop("g", {}))
        h.address()
        h(f"keep {sid}:1")
        time.sleep(0.5)
        took, why = met(h, g, sid, address(h) if address else h.address_file)
        good = took is not None and low <= took < high and talk(h, g, sid, (50, 300_000))
        time.sleep(wait)
        c = counts(g)
        ok(name, good and c == (want_t, want_i), f"{why} after {took and round(took, 2)} s, {c}")
        ends = h.end(), g.end()
        ok("  both close, and leave nothing open", all(e[0] == 0 and "LEFT" not in e[1] for e in ends), ends)

    go_("tailcat first, iroh a second later", "b101", "ti", "ti", (1, 0, 0, 0), (0, 1, 0, 0), g=dict(STAND_DIAL=1000), wait=1.5)
    # Tailcat's relay is 0.1 s away, or else tailcat wins on one machine.
    open("slow.json", "w").write(json.dumps(region(far_away(relay["derp_tls_port"], 0.1))))
    go_("iroh first, tailcat too", "b102", "tri", "tri", (0, 1, 0, 0), (1, 0, 0, 0), high=3, wait=2, area="slow.json")
    go_("tailcat first, iroh too slow: 4 s and no more", "b103", "ti", "ti", (1, 0, 0, 0), (0, 0, 1, 0), g=dict(STAND_DEAD="mute"), wait=4.5)
    go_("tailcat first, iroh fails", "b104", "ti", "ti", (1, 0, 0, 0), (0, 0, 0, 1), g=dict(STAND_DEAD="1"))
    go_("the guest's switch is off: tailcat alone, nothing counted", "b105", "ti", "t", none, none)
    go_("the host's switch is off", "b106", "t", "ti", none, none)
    go_("iroh alone at both", "b107", "i", "i", none, none, high=3)

    def alone(h):
        a = open(h.address_file).read()
        raw = base64.urlsafe_b64decode(a[2:] + "=" * (-len(a[2:]) % 4))
        open("alone2", "wb").write(raw[raw.rindex(b"vn", raw.index(b"\x62vn") + 3):])
        return "alone2"

    go_("an iroh address alone is dialled", "b108", "ti", "ti", none, none, high=3, address=alone)
    # The host's relay of tailcat is not there: iroh carries it, and tailcat is counted once it has given up.
    open("gone.json", "w").write(json.dumps(region(9)))
    h, g = Road("ti", area="gone.json"), Road("ti", "Phone")
    h.address()
    h("keep b109:1")
    took, why = met(h, g, "b109", h.address_file)
    time.sleep(4.5)
    ok("tailcat's relay is dead: iroh carries it, at once", took is not None and took < 3 and talk(h, g, "b109", (50, 300_000)) and counts(g)[1] == (1, 0, 0, 0) and sum(counts(g)[0]) == 0, why)
    h.end(), g.end()
    # Neither: nothing is counted.
    h, g = Road("ti", area="gone.json"), Road("ti", "Phone", STAND_DEAD=1)
    h.address()
    g(f"dial b110 {h.address_file}"), g(f"send b110 g 0 ={hello('b110')}")
    ok("neither gets through: over after 25 s, nothing counted", g("over b110 40000") == "over" and g("lost b110") == "not found" and counts(g) == (none, none))
    h.end(), g.end()
    # The address: iroh's part is waited for 1.5 s, then joins it.
    a = Road("ti", STAND_UP=4000)
    t = time.monotonic()
    a.address()
    took, first = time.monotonic() - t, open(a.address_file).read()
    time.sleep(4.5)
    a.address()
    both = open(a.address_file).read()
    has = [b"\x62vn" in base64.urlsafe_b64decode(x[2:] + "=" * (-len(x[2:]) % 4)) for x in (first, both)]
    ok("this device's address: tailcat's after 1.5 s, and iroh's in it when it is there", 1.4 < took < 3.5 and has == [False, True], f"{took:.1f} s {has}")
    k = a("irohkey")
    ok("  its key is given out once", k.startswith("key ") and len(k) == 48 and a("irohkey") == "nothing new")
    a.end()
    b = Road("ti", ROAD_IROH_KEY=k[4:])
    b.address()
    again = open(b.address_file).read()
    part = lambda x: base64.urlsafe_b64decode(x[2:] + "=" * (-len(x[2:]) % 4)).split(b"vn")[-1][:64]
    ok("  and with it the next start has the same iroh name", b("irohkey") == "nothing new" and part(again) == part(both))
    b.end()
    # Automatic sync by both.
    h, g = Road("ti"), Road("ti", "Phone")
    h.address()
    h("auto 1 0 1 0")
    g(f"auto 0 1 1 1 2:{h.address_file}")
    m, n = g("met 12000").split(), h("met 5000").split()
    time.sleep(1)
    ok("automatic sync: dialled both ways, one session", m[0] == "met" and m[3] == "2" and n[0] == "met" and g("met 500") == "nobody" and sum(map(sum, counts(g))) == 2, (m, n))
    # The host sees both connections, as the released one does; the loser is closed on it.
    two = [n[1]] + [x.split()[1] for x in (h("met 500"),) if x != "nobody"]
    over = [h(f"over {x} 1500") for x in two]
    ok("  the host is left with one", over.count("not over") == 1 and g(f"over {m[1]} 0") == "not over", (two, over))
    ok("  both close", all("LEFT" not in e[1] and e[0] == 0 for e in (h.end(), g.end())))
    h, g = Road("ti", area="gone.json"), Road("ti", "Phone")
    h.address()
    h("auto 1 0 1 0")
    g(f"auto 0 1 1 1 2:{h.address_file}")
    ok("  by iroh alone when tailcat is dead", g("met 5000").startswith("met") and h("met 5000").startswith("met"))
    h.end(), g.end()


def away():
    """Away from home nobody answers on the local network: how long it is waited for before tailcat has the word, as in the released app
    (Tailcat.swift: helloHold and headStart, 1 s), and not at all when a person waits."""
    h, g = Road("t"), Road("lt", "Phone")
    h.address()
    h("keep a501:1")
    time.sleep(0.5)
    took, why = met(h, g, "a501", h.address_file)
    ok("a scanned code: the hello by tailcat after 1 s", took is not None and 0.8 < took < 2.2, f"{why} {took and round(took, 2)}")
    h.end(), g.end()
    for hurry, low, high in ((0, 0.8, 2.2), (1, 0, 0.8)):
        h, g = Road("t"), Road("lt", "Phone")
        h.address(), g.address()
        h("auto 1 0 1 0")
        time.sleep(0.5)
        began = time.monotonic()
        g(f"auto 0 1 1 {hurry} 2:{h.address_file}")
        m = g("met 12000")
        took = time.monotonic() - began
        ok("automatic sync: " + ("at once when a person waits" if hurry else "after 1 s"), m.startswith("met") and low <= took < high, f"{m} {took:.2f}")
        h.end(), g.end()


def two_hosts():
    """Two devices with codes on one network: the guest asks both, one says no."""
    a, b, g = Road("l", "One"), Road("l", "One", 47823), Road("l", "Phone")
    a("keep bb01:1"), b("keep bb02:1")
    time.sleep(3)
    took, why = met(b, g, "bb02")
    ok("two hosts of one name, the second on another port: the right one", took is not None and took < 5, why)
    # A code is good once.
    g2 = Road("l", "Tablet")
    g2("dial bb02"), g2(f"send bb02 g 0 ={hello('bb02')}")
    ok("  a second guest for the same code has no answer yet", g2("next bb02 g 0 3000") == "nothing" and g2("over bb02 0") == "not over")
    ok("  and the first goes on", talk(b, g, "bb02", (50,)))
    # A setup's second code, while the first session is in use.
    b("keep bb02:0 bb03:1")
    g3 = Road("l", "Third")
    took, why = met(b, g3, "bb03")
    ok("  the next code of the same host", took is not None, why)
    ok("  both sessions of the host at once", talk(b, g3, "bb03", (5, 60_000)) and b("send bb02 h 2 77") == "sent" and g("next bb02 g 2 5000").startswith("frame 77"))
    for x in (a, b, g, g2, g3):
        x.end()


def heirs():
    """Two devices of one name, one after the other: the first does not know the code, and the guest goes on to the next."""
    a, g = Road("l", "Twin", 47911), Road("l", "Phone")
    a("keep dd01:1")
    time.sleep(3)
    g("dial dd02"), g(f"send dd02 g 0 ={hello('dd02')}")
    time.sleep(2)
    ok("a host that does not know the code: it is not the end", a("next dd01 h 0 0") == "nothing" and g("over dd02 0") == "not over")
    a.end()
    b = Road("l", "Twin", 47912)
    b("keep dd02:1")
    began = time.monotonic()
    good = b("next dd02 h 0 20000").endswith(hello("dd02")) and b(f"send dd02 h 0 ={FINISH}") == "sent" and g("next dd02 g 0 5000").endswith(FINISH)
    ok("  the next one of the same name is asked too", good, f"{time.monotonic() - began:.1f} s")
    b.end(), g.end()
    # The first is stopped as it stands: the system takes the connection and the `hello`, and nobody reads it before the end.
    a, g = Road("l", "Twin", 47911), Road("l", "Phone")
    a("keep dd03:1")
    time.sleep(3)
    g("dial dd04")
    time.sleep(2)
    a.p.send_signal(signal.SIGSTOP)
    g(f"send dd04 g 0 ={hello('dd04')}")
    time.sleep(2)
    a.p.kill(), a.p.wait()
    b = Road("l", "Twin", 47912)
    b("keep dd04:1")
    began = time.monotonic()
    good = b("next dd04 h 0 20000").endswith(hello("dd04")) and b(f"send dd04 h 0 ={FINISH}") == "sent" and g("next dd04 g 0 5000").endswith(FINISH)
    ok("  and after one that ended without a word", good, f"{time.monotonic() - began:.1f} s")
    b.end(), g.end()


def hasty():
    """`keep` is carried out a moment later: what was dialled in between is not what it left out."""
    good = 0
    for i in range(8):
        h, g = Road("t"), Road("t", "Phone")
        h.address(), h("keep 9901:1")
        time.sleep(0.3 if i % 2 else 2.5)
        g(f"keep 98{i}0:1"), g("keep")
        good += met(h, g, "9901", h.address_file, 6000)[0] is not None
        h.end(), g.end()
    ok("a dial right after a keep that does not know it", good == 8, f"{good} of 8")


def apart():
    """One host, two guests, one of them without direct paths: the host knows which is which."""
    h, a, b = Road("t"), Road("tr", "By the relay"), Road("t", "Direct")
    h.address()
    h("keep 7701:1 7702:1")
    good = met(h, a, "7701", h.address_file)[0] is not None and met(h, b, "7702", h.address_file)[0] is not None
    good = good and talk(h, b, "7702", (5000,)) and talk(h, a, "7701", (5000,))
    said = [x(f"way {s} {w} 10000") for x, s, w in ((h, "7702", "direct"), (b, "7702", "direct"), (a, "7701", "relay"), (h, "7701", "relay"))]
    ok("two guests, one direct and one by the relay, and the host says so of each", good and said == ["way direct"] * 2 + ["way relay"] * 2, str(said))
    # Quiet for a while: nothing is said of it but what is so.
    time.sleep(8)
    ok("  8 s of silence do not change it", (h("way 7702 direct 0"), h("way 7701 relay 0")) == ("way direct", "way relay"))
    h.end(), a.end(), b.end()


def changes():
    """The network the direct path goes over disappears and comes back; the relay is on loopback and stays."""
    import netlink
    p = subprocess.Popen(["sleep", "100"])
    netlink.veth("e0", "e0p", os.getpid())
    p.kill()
    netlink.up("e0p"), netlink.up("e0", "10.7.0.1", 24)
    h, g = Road("t"), Road("t", "Phone")
    h.address()
    h("keep 6601:1")
    good = met(h, g, "6601", h.address_file)[0] is not None

    def both(way, ms=30000):
        return [x(f"way 6601 {way} {ms}") for x in (h, g)] == [f"way {way}"] * 2

    ok("a session that goes direct", good and both("direct") and talk(h, g, "6601", (5000,)))
    netlink.forget("e0", "10.7.0.1", 24)
    began = time.monotonic()
    for i in range(2, 5):
        h(f"send 6601 h {i} 40000"), g(f"send 6601 g {i} 40000")
    gone = both("relay")
    ok("  its network goes: by the relay, say both, and nothing is lost", gone and all(x(f"next 6601 {w} {i} 20000") == "frame 40000 right" for i in range(2, 5) for x, w in ((h, "h"), (g, "g"))), f"after {time.monotonic() - began:.1f} s")
    netlink.up("e0", "10.7.0.1", 24)
    began = time.monotonic()
    back = False
    for i in range(5, 45):
        h(f"send 6601 h {i} 40000"), g(f"send 6601 g {i} 40000")
        if not all(x(f"next 6601 {w} {i} 20000") == "frame 40000 right" for x, w in ((h, "h"), (g, "g"))):
            break
        if both("direct", 1000):
            back = True
            break
    ok("  and comes back: direct again", back, f"after {time.monotonic() - began:.1f} s")
    h.end(), g.end()


def rings():
    """A window that sleeps until the bell, and looks only then."""
    for w in ("l", "tr"):
        h, g = Road(w), Road(w, "Phone")

        def woken(x, ms=5000):
            return x(f"bell {ms}").startswith("rang")

        def after(x, line, want):
            """Sleeps, wakes, looks: until the answer is there or nothing rings any more."""
            for _ in range(20):
                if not woken(x):
                    return False
                if x(line).startswith(want):
                    return True
            return False

        first = h("address 0 " + h.address_file)
        ok(f"the address is there: it rings ({w})", first == "address 210" or after(h, "address 0 " + h.address_file, "address") if "t" in w else first == "address 0", first)
        h("keep 5501:1")
        g(f"dial 5501 {h.address_file if 't' in w else ''}"), g(f"send 5501 g 0 ={hello('5501')}")
        a = after(h, "next 5501 h 0 0", "frame")
        h(f"send 5501 h 0 ={FINISH}")
        ok("  hello and finish", a and after(g, "next 5501 g 0 0", "frame"))
        time.sleep(1)
        h("bell 0"), g("bell 0")
        ok("  nothing comes: silent for 4 s, at both", h("bell 4000") == "silent" and g("bell 0") == "silent")
        slow = 0
        good = True
        for i in range(1, 21):
            time.sleep(0.15 if i % 5 else 2.2)  # also after it has gone quiet
            t0 = time.monotonic()
            h(f"send 5501 h {i} 500")
            good = good and after(g, f"next 5501 g {i} 0", "frame 500 right")
            slow = max(slow, time.monotonic() - t0)
        ok("  20 frames wake it, each soon", good and slow < 0.3, f"{slow * 1000:.0f} ms at most")
        h("keep")
        ok("  and the end", after(g, "over 5501 0", "over"))
        h.end(), g.end()
    # The wait for an address that does not come is over: it rings once more, so that the code can be shown.
    # (Whoever has the map takes the call and says nothing, which the library bears for 5 s.)
    mute = socket.create_server(("127.0.0.9", 443))
    open("nowhere.json", "w").write("https://127.0.0.9/none")
    h = Road("t", area="nowhere.json")
    began = time.monotonic()
    a = h("address 0 x")
    while not a.startswith("address") and h("bell 8000").startswith("rang"):
        a = h("address 0 x")
    ok("no address: it rings when the wait for it is over", a == "address 0" and 3.9 < time.monotonic() - began < 4.5, f"{a} {time.monotonic() - began:.1f} s")
    h.end(), mute.close()


OFFER = '{"t":"offer","qr":"x"}'


def pair(host, guest, ms=8000):
    """Both are told of one connection: their names for it, and the id the guest dialed."""
    g = guest(f"met {ms}").split()
    h = host("met 3000").split() if g[0] == "met" else ["nobody"]
    if g[0] != "met" or h[0] != "met":
        return None, None, f"{h} {g}"
    host(f"keep {h[1]}:0"), guest(f"keep {g[1]}:0")
    return h[1], g[1], f"{h[2]} {g[2]} {g[3]}"


def sync_near():
    """Automatic sync on the local network."""
    a, b = Road("l"), Road("l", "Phone")
    a("auto 1 1 1 0"), b("auto 0 1 1 0")
    began = time.monotonic()
    x, y, how = pair(a, b)
    ok("a host is found and connected to, and neither has to name it", how == "host guest 0" and x != y, f"{how} after {time.monotonic() - began:.1f} s")
    a(f"send {x} h 0 ={OFFER}")
    ok("  the host speaks first", b(f"next {y} g 0 3000").endswith(OFFER))
    b(f"send {y} g 0 ={hello(y)}")
    ok("  the guest answers, and frames go both ways", a(f"next {x} h 0 3000").endswith(hello(y)) and all(p(f"send {s} {w} 1 70000") == "sent" for p, s, w in ((a, x, "h"), (b, y, "g")))
       and all(p(f"next {s} {w} 1 3000") == "frame 70000 right" for p, s, w in ((a, x, "h"), (b, y, "g"))) and b(f"way {y} local 1000") == "way local")
    ok("  one connection for each time it is seen, and none to itself", b("met 4000") == "nobody" and a("met 0") == "nobody")
    b(f"done {y} 2"), b("keep")
    ok("  the host is told of the end", a(f"over {x} 3000") == "over")
    a("keep")
    began = time.monotonic()
    x, y, how = pair(a, b)
    ok("  done, again after 2 s: again after 2 s", how == "host guest 0" and 1.7 < time.monotonic() - began < 3.5, f"{time.monotonic() - began:.1f} s")
    b(f"done {y} never"), b("keep"), a("keep")
    ok("  done, not again: not again", b("met 7000") == "nobody")
    a("auto 1 1 2 0")
    x, y, how = pair(a, b)
    ok("  another round of the host's: another name, so it is new", how == "host guest 0", how)
    b("keep"), a("keep")
    began = time.monotonic()
    x, y, how = pair(a, b, 12000)
    ok("  nothing had come from it: again after 5 s", how == "host guest 0" and 4.5 < time.monotonic() - began < 7, f"{time.monotonic() - began:.1f} s")
    a(f"send {x} h 0 ={OFFER}"), b(f"next {y} g 0 3000")
    a("keep")
    ok("  the host ends it: the guest is told", b(f"over {y} 3000") == "over")
    b("keep")
    ok("  something had: not again for a while", b("met 8000") == "nobody")
    # One who scanned a code does not take it for a host of codes.
    q = Road("l", "Scanner")
    q("dial 4401"), q(f"send 4401 g 0 ={hello('4401')}")
    ok("  a scanned code is not looked for there", a("met 4000") == "nobody" and q("next 4401 g 0 0") == "nothing")
    a("auto 0 0 3 0")
    time.sleep(0.5)  # up to 100 ms until it has stopped, and its goodbye; asked in the same moment, the guest rightly finds it now and then
    b("auto 0 1 2 0")
    who = b("met 5000")
    ok("  no host any more: nobody", who == "nobody", who)
    ok("  all close", [r.end()[0] for r in (a, b, q)] == [0, 0, 0])


def sync_far():
    """And by tailcat."""
    a, b = Road("t"), Road("t", "Phone")
    a.address(), b.address()
    a("auto 1 1 1 0")
    began = time.monotonic()
    b(f"auto 0 1 1 0 2:{a.address_file}")
    x, y, how = pair(a, b)
    ok("a device's address is dialled", how == "host guest 2", f"{how} after {time.monotonic() - began:.1f} s")
    a(f"send {x} h 0 ={OFFER}")
    ok("  the host speaks first; it goes direct", b(f"next {y} g 0 3000").endswith(OFFER) and b(f"way {y} direct 8000") == "way direct" and b("tried 2 - 0") == "tried")
    ok("  no second one beside it, asked to hurry or not", (b(f"auto 0 1 1 1 2:{a.address_file}"), b("met 6000"))[1] == "nobody")
    b("keep"), a("keep")
    x, y, how = pair(a, b, 6000)
    ok("  ended, and in a hurry: soon again", how == "host guest 2", how)
    b(f"auto 0 1 1 0 2:{a.address_file}"), b("keep"), a("keep")
    # Until a minute after the round began it is tried again after 1, 2, 4 and 8 s (START in auto.blood), and then each minute alone.
    x, y, how = pair(a, b, 9000)
    ok("  without hurry: soon again too while the round is young", how == "host guest 2", how)
    time.sleep(max(0, began + 62 - time.monotonic()))
    b("keep"), a("keep")
    ok("  and later not before the minute", b("met 7000") == "nobody")
    # Left out of the list while it is dialled: a session came another way.
    a("auto 0 0 2 0")
    b(f"auto 0 1 2 1 2:{a.address_file}")
    ok("  a device that does not host: closed at once", (lambda m: m == "nobody" or b(f"over {m.split()[1]} 3000") == "over")(b("met 4000")))
    b("keep")
    gone = Road("t")
    gone.address(), gone.p.kill()
    began = time.monotonic()
    b(f"auto 0 1 3 1 3:{gone.address_file}")
    said = b("tried 3 trying 3000"), b("tried 3 no 0")
    # It ends after 10 s and is dialled again a second later: looked at between the two.
    time.sleep(max(0, began + 10.5 - time.monotonic()))
    ok("a device that is not there: trying, then no answer after 10 s", said[0] == "tried trying" and b("tried 3 x 0") == "tried no answer", str(said))
    b(f"auto 0 1 4 1 3:{gone.address_file}"), b("tried 3 trying 3000"), b("auto 0 1 4 1")
    ok("  no longer to be dialled: nothing is said of it", b("tried 3 - 1000") == "tried")
    ok("  all close", a.end()[0] == 0 and b.end()[0] == 0)


def sync_both():
    """Tailcat does not wait for the local network, and goes direct by itself; a code on screen comes first; what says nothing goes."""
    a, b = Road("lt"), Road("lt", "Phone")
    a.address(), b.address()
    a("auto 1 0 1 0")
    time.sleep(3)
    began = time.monotonic()
    b(f"auto 0 1 1 0 2:{a.address_file}")
    x, y, how = pair(a, b)
    first = time.monotonic() - began
    # Whichever it is: tailcat by loopback, as a rule. The caller leaves a device out that has a session, here at once.
    ok("both ways there: neither waits for the other", how in ("host guest 0", "host guest 2") and first < 0.5, f"{how} after {first:.2f} s")
    if how.endswith("2"):
        b("auto 0 1 1 0")
        ok("  tailcat's goes direct by itself", b(f"way {y} direct 8000") == "way direct")
        x, y, how = pair(a, b, 3000)
        ok("  the local network's comes too", how == "host guest 0" and b(f"way {y} local 500") == "way local", how)
    b("auto 0 0 2 0"), a("keep"), b("keep")
    # Nothing is sent: the guest waits 10 s for the offer, the host 15 for its answer.
    a("auto 1 0 2 0")
    c = Road("l", "Tablet")
    c("auto 0 1 1 0")
    x, y, how = pair(a, c)
    began = time.monotonic()
    ok("a host that says nothing: over after 10 s", c(f"over {y} 14000") == "over" and 9 < time.monotonic() - began < 11.5, f"{time.monotonic() - began:.1f} s")
    c("auto 0 0 2 0"), c("keep")
    a("keep")
    # A code on the host's screen.
    d = Road("l", "Other")
    a("keep 3301:1")
    d("auto 0 1 1 0")
    m = d("met 5000").split()
    ok("a code on the host's screen: nobody is let in", a("met 1000") == "nobody" and (m[0] == "nobody" or d(f"over {m[1]} 3000") == "over"))
    d("keep"), a("keep")
    # One that got through just before the code went is let go of by the host, though the guest was told of it: then the next one.
    for _ in range(2):
        g = d("met 12000").split()
        if g[0] == "met" and d(f"over {g[1]} 1000") == "over":
            d("keep")
            continue
        break
    h = a("met 3000").split()
    ok("  the code gone: soon again", g[0] == "met" and h[0] == "met" and (h[2], *g[2:]) == ("host", "guest", "0"), (h, g))
    ok("  all close", [r.end()[0] for r in (a, b, c, d)] == [0, 0, 0, 0])


def refused():
    h, g = Road("t"), Road("t", "Phone")
    h.address()
    h("keep cc01:1")
    g(f"dial cc02 {h.address_file}"), g(f"send cc02 g 0 ={hello('cc02')}")
    ok("a code the host does not have: told so, then over", '"unknown session"' in g("next cc02 g 0 8000") and g("over cc02 3000") == "over")
    ok("  the host's own code still waits", met(h, g, "cc01", h.address_file)[0] is not None)
    h.end(), g.end()
    # Nobody hosts: closed.
    h, g = Road("t"), Road("t", "Phone")
    h.address()
    g(f"dial cc03 {h.address_file}"), g(f"send cc03 g 0 ={hello('cc03')}")
    time.sleep(1)
    c = U64(need(go.handle("client_new", J({"address": open(h.address_file).read()}))))
    d = need(go.handle("client_dial", c, go.token(10), 47823, 1))
    go.write_all(d, NONE, frame(hello("cc03")))
    st, *b = go.read(d, go.token(3), 10)
    go.close(d), go.close(c)
    ok("a device with no code on screen lets nobody in, and says nothing", g("next cc03 g 0 2000") == "nothing" and st not in (OK, TIMEOUT), f"{st} {b}")
    g("keep")
    ok("  the guest gives up at once when told", g.end()[1].startswith("closed") and h.end()[0] == 0)


def told_why():
    """A relay that will not talk to us: what the app can say of it."""
    def bad(kind):
        import ssl
        subprocess.run("openssl req -x509 -newkey rsa:2048 -nodes -keyout old.key -out old.pem -days 9 -subj /CN=old", shell=True, check=True, capture_output=True)
        ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        ctx.load_cert_chain("old.pem", "old.key")
        ctx.maximum_version = ssl.TLSVersion.TLSv1_2
        at = socket.create_server(("127.0.0.1", 0), backlog=64)

        def run():
            while True:
                c = at.accept()[0]
                try:
                    if kind == "old":
                        ctx.wrap_socket(c, server_side=True)
                    else:
                        c.recv(65536)
                except OSError:
                    pass
                c.close()

        threading.Thread(target=run, daemon=True).start()
        return at.getsockname()[1]

    for kind, says in (("old", "speaks no TLS 1.3"), ("deaf", "ended the connection before it was secured")):
        open(f"{kind}.json", "w").write(json.dumps(region(bad(kind))))
        h = Road("t", area=f"{kind}.json")
        h("keep ad01:1")
        ok(f"{kind}: the host is told what is wrong at its relay", h.address().startswith("address") and says in h("trouble 5000"))
        ok("  and has no session to call lost", h("lost ad01") == "no")
        g = Road("t", "Phone")
        ok("  a guest with a good relay knows of nothing", g("trouble 1500") == "trouble")
        g(f"dial ad01 {h.address_file}"), g(f"send ad01 g 0 ={hello('ad01')}")
        ok("  until its dial to the bad one has failed: not found, and why", g("over ad01 40000") == "over" and g("lost ad01") == "not found" and says in g("trouble 0"), (g("lost ad01"), g("trouble 0")))
        h.end(), g.end()


def nobody():
    h = Road("t")
    h.address()
    h.p.kill()
    g, l = Road("lt", "Phone"), Road("l", "Phone")
    began = time.monotonic()
    g(f"dial dd01 {h.address_file}"), g(f"send dd01 g 0 ={hello('dd01')}")
    l("dial dd02"), l(f"send dd02 g 0 ={hello('dd02')}")
    ok("nobody there: not over after 20 s", g("over dd01 20000") == "not over" and l("over dd02 0") == "not over")
    r = g("over dd01 15000"), l("over dd02 5000")
    ok("  but after 30", r == ("over", "over") and 29 < time.monotonic() - began < 33, f"{r} {time.monotonic() - began:.1f} s")
    ok("  not found, and nothing said of the relay", (g("lost dd01"), l("lost dd02"), g("trouble 0")) == ("not found", "not found", "trouble"))
    ok("  a late frame is not taken", g("send dd01 g 1 5") == "refused" and g("next dd01 g 0 0") == "nothing")
    g.end(), l.end()


def dies():
    for w in ("l", "t"):
        h, g = Road(w), Road(w, "Phone")
        h.address()
        h("keep ee01:1")
        took, why = met(h, g, "ee01", h.address_file if w == "t" else "")
        if w == "l":
            h.p.send_signal(signal.SIGKILL)
            ok("a host that dies: the guest is told (local)", took is not None and g("over ee01 5000") == "over", why)
        else:
            h("keep")
            ok("a host that hangs up: the guest is told (tailcat)", took is not None and g("over ee01 5000") == "over", why)
        g.end(), h.end()


def tcp(port, data=b"", wait=2.0):
    s = socket.create_connection(("127.0.0.1", port), 3)
    s.settimeout(wait)
    if data:
        s.sendall(data)
    return s


def reply(s):
    try:
        b = b""
        while len(b) < 4 or len(b) < 4 + int.from_bytes(b[:4], "big"):
            c = s.recv(65536)
            if not c:
                return "closed" if not b else b
            b += c
        return b[4:]
    except socket.timeout:
        return "silent"
    except ConnectionError:
        return "closed"


def frame(t):
    t = t.encode() if isinstance(t, str) else t
    return len(t).to_bytes(4, "big") + t


def strangers():
    # Not 47823: connections of the parts before may still hold it, and the road then takes any other.
    h = Road("l", port=47910)
    # The last one waits all along, so that its port stays open.
    h("keep ff01:1 ff04:1")
    time.sleep(0.5)
    ok("a stranger's id", b"unknown session" in reply(tcp(47910, frame(hello("ff99")))))
    ok("  no JSON, no hello, no id: closed without a word", [reply(tcp(47910, frame(x))) for x in ("{", '{"t":"finish","sid":"ff01"}', "", "[1]", b"\xff\xfe")] == ["closed"] * 5)
    ok("  an empty id is none", b"unknown session" in reply(tcp(47910, frame('{"t":"hello"}'))))
    ok("  a frame too long, and a raw one", [reply(tcp(47910, x)) for x in (((1 << 20) + 1).to_bytes(4, "big"), b"\x01\x00\x00\x05hello")] == ["closed"] * 2)
    many = [tcp(47910) for _ in range(40)]
    time.sleep(0.5)
    began = time.monotonic()
    many[0].settimeout(20)
    ok("  40 that say nothing: closed after 15 s", reply(many[0]) == "closed" and 13 < time.monotonic() - began < 16.5, f"{time.monotonic() - began:.1f} s")
    s = tcp(47910, wait=8)
    f = frame(hello("FF01"))
    for i in range(len(f)):
        s.sendall(f[i:i + 1])
        time.sleep(0.002)
    ok("  the right one after them, a byte at a time, its id in capitals", h("next ff01 h 0 8000").startswith("frame"))
    h(f"send ff01 h 0 ={FINISH}")
    ok("  and has its answer", reply(s) == FINISH.encode())
    # Two frames in one packet, and an end right after them.
    s.sendall(frame("one") + frame("two"))
    s.shutdown(socket.SHUT_WR)
    ok("  frames in one packet with the end behind them", (time.sleep(0.5), h("over ff01 0"), h("next ff01 h 1 3000"), h("next ff01 h 2 3000"), h("over ff01 3000"))[1:] == ("not over", "frame 3 one", "frame 3 two", "over"))
    # One that does not read for a while: what the socket does not take waits.
    s = tcp(47910, frame(hello("ff04")), wait=8)
    h("next ff04 h 0 3000")
    h(f"send ff04 h 0 ={FINISH}")
    sent = [h(f"send ff04 h {i} {1 << 20}") for i in range(1, 13)]
    time.sleep(0.5)
    want, got = 4 + len(FINISH) + 12 * (4 + (1 << 20)), 0
    heads = []
    b = bytearray()
    try:
        while got < want:
            c = s.recv(1 << 16)
            if not c:
                break
            got += len(c)
            b += c
            while len(b) >= 4 and len(b) >= 4 + int.from_bytes(b[:4], "big"):
                n = int.from_bytes(b[:4], "big")
                heads.append(n)
                del b[:4 + n]
    except (socket.timeout, ConnectionError):
        pass
    ok("  12 MiB to one that reads late: all of it, in order", sent == ["sent"] * 12 and got == want and heads == [len(FINISH)] + [1 << 20] * 12, f"{got} of {want} bytes")
    h("keep")
    time.sleep(5.6)
    try:
        r = reply(tcp(47910))
    except OSError:
        r = "nobody"
    ok("  no code on screen any more: nobody listens", r == "nobody", str(r))
    h.end()
    # The port is taken.
    b = socket.socket()
    # Not 47823, which the connections just closed still hold for a minute.
    b.bind(("0.0.0.0", 47900)), b.listen()
    h, g = Road("l", port=47900), Road("l", "Phone")
    h("keep ff02:1")
    ok("the port taken by another program: found on another", met(h, g, "ff02")[0] is not None)
    b.close(), h.end(), g.end()


def goes():
    """Tailscale's own library on the other side."""
    h = Road("t")
    h.address()
    h("keep a101:1")
    c = U64(need(go.handle("client_new", J({"address": open(h.address_file).read()}))))
    d = need(go.handle("client_dial", c, go.token(10), 47823, 1))
    go.write_all(d, NONE, frame(hello("a101")))
    a = h("next a101 h 0 5000")
    h(f"send a101 h 0 ={FINISH}")
    ok("Go's client to the road", a.endswith(hello("a101")) and go.read_all(d, go.token(5), 4 + len(FINISH))[1] == frame(FINISH))
    go.close(d), go.close(c), h.end()
    s, address = server(go, relay["derp_tls_port"])
    open("go", "w").write(address)
    ln = U64(need(go.handle("server_listen", s, NONE, 47823, 1)))
    g = Road("t", "Phone")
    g("dial a102 go"), g(f"send a102 g 0 ={hello('a102')}")
    k = need(go.handle("listener_accept", ln, go.token(10)))
    f = frame(hello("a102"))
    good = go.read_all(k, go.token(5), len(f))[1] == f
    go.write_all(k, NONE, frame(FINISH))
    ok("the road to Go's server", good and g("next a102 g 0 5000").endswith(FINISH))
    go.close(s), g.end()


def keeps():
    h = Road("t")
    h.address()
    first = open(h.address_file).read()
    a = h("identity id")
    ok("an identity to keep, once", a.startswith("identity") and h("identity id2") == "nothing new" and os.path.exists("id"), a)
    kept = json.load(open("id"))
    ok("  in the Swift app's form", set(kept) == {"private_key", "preshared_key"} and all(kept.values()), str(set(kept)))
    h.end()
    h = Road("t", identity="id")
    h.address()
    ok("  the same address from it at the next start, and nothing new", open(h.address_file).read() == first and h("identity id2") == "nothing new")
    h.end()
    # As the Swift would write it: another order, blanks, a region of no map.
    open("id3", "w").write(json.dumps({"region_map": "x", "preshared_key": kept["preshared_key"], "region": {"RegionID": 1}, "private_key": kept["private_key"]}, indent=1))
    h = Road("t", identity="id3")
    h.address()
    ok("  written by another hand", open(h.address_file).read() == first)
    h.end()
    for bad in ("{", "[]", '{"private_key":"x"}', '{"private_key":1,"preshared_key":2}'):
        open("id4", "w").write(bad)
        h = Road("t", identity="id4")
        h.address()
        ok(f"  no identity: {bad}: a new one", open(h.address_file).read() not in ("", first) and h("identity id5").startswith("identity"))
        h.end()
    ok("  its name", (lambda r: (r("name"), r.end())[0])(Road("", "dev's Mac")) == "dev's Mac")
    began = time.monotonic()
    open("bad.json", "w").write("{")
    h = Road("t", area="bad.json")
    ok("a server that cannot start: a code without an address, soon", h.address() == "address 0" and time.monotonic() - began < 5, f"{time.monotonic() - began:.1f} s")
    ok("  a session not heard of is not over", h("over 1234 0") == "not over" and h("send 1234 h 0 5") == "refused" and h("next 1234 h 0 0") == "nothing")
    h.end()


def quits():
    """The program ends right after its last words."""
    for w in ("l", "tr"):
        h, g = Road(w), Road(w, "Phone")
        h.address()
        h("keep a201:1")
        met(h, g, "a201", h.address_file if "t" in w else "")
        for i in range(1, 4):
            h(f"send a201 h {i} 300000")
        r, last = h.end()
        ok(f"the program ends: its last frames arrive ({w})", r == 0 and all(g(f"next a201 g {i} 5000").startswith("frame 300000") for i in range(1, 4)) and g("over a201 5000") == "over", last)
        g.end()


def wakings(r, seconds=6):
    """How often each thread of that program woke in a second."""
    def count():
        out = {}
        for t in pathlib.Path(f"/proc/{r.p.pid}/task").iterdir():
            f = dict(l.split(":", 1) for l in (t / "status").read_text().splitlines())
            out[t.name] = (f["Name"].strip(), int(f["voluntary_ctxt_switches"]))
        return out
    a = count()
    time.sleep(seconds)
    b = count()
    all_ = {}
    for t, (name, n) in b.items():
        all_[name] = max(all_.get(name, 0), (n - a.get(t, (name, 0))[1]) / seconds)
    return all_


def idle():
    """A program that waits is asleep: the thread of the road woke 10 to 50 times a second for nothing."""
    def quiet(what, r, most):
        w = wakings(r)
        ok(f"{what}: the road wakes at most {most} times a second", w["road"] <= most, " ".join(f"{k} {v:.1f}" for k, v in sorted(w.items())))
    h = Road("lt")
    h.address()
    time.sleep(12)
    quiet("at rest", h, 1)
    h("auto 1 1 1 0")
    time.sleep(12)
    quiet("automatic sync, with nobody there", h, 2)
    h("auto 0 0 1 0"), h("keep a301:1")
    time.sleep(6)
    quiet("a code on the screen", h, 3)
    g = Road("lt", "Phone")
    time.sleep(1)
    took, why = met(h, g, "a301")
    ok("  and it is answered at once", took is not None and took < 2, why)
    time.sleep(12)
    quiet("a quiet link", h, 2)
    t = time.monotonic()
    h("send a301 h 1 5000")
    got = g("next a301 g 1 3000")
    ok("  a frame on it is there within 0.1 s", got.startswith("frame 5000") and time.monotonic() - t < 0.1, f"{got} {time.monotonic() - t:.3f}")
    h.end(), g.end()
    # No relay is asked how it is: tailcat is switched off here, and in use it has not begun, or cannot.
    n = Road("l")
    n("keep a301:1")
    time.sleep(6)
    quiet("a code on the screen, and the local network alone", n, 3)
    # Nor is anyone dialled by itself while the code is there, whose time comes all the same.
    n("auto 1 1 1 1 2:nobody")
    time.sleep(6)
    quiet("the same, with automatic sync", n, 3)
    n.end()
    # With the real iroh (../iroh/road/run.sh) this is a device that no relay answers; the stand-in has an address at once.
    f = Road("i", ROAD_RELAYS="http://127.0.0.1:9/")
    time.sleep(14)
    quiet("iroh alone, and no relay answers", f, 2)
    f.end()


todo = dict(idle=idle, hasty=hasty, ways=ways, away=away, released=released, second=second, two_hosts=two_hosts, heirs=heirs, apart=apart, changes=changes, rings=rings, sync_near=sync_near, sync_far=sync_far, sync_both=sync_both, refused=refused, nobody=nobody, told_why=told_why, dies=dies, strangers=strangers, goes=goes, keeps=keeps, quits=quits)
for name, f in todo.items():
    part(name, f)
for i in range(1, Road.n + 1):
    t = open(f"err{i}").read()
    if "trap" in t or "panic" in t:
        ok(f"no trap in program {i}", False, t[-300:])
print("all as expected" if live.bad == 0 else f"{live.bad} FAILED", flush=True)
os._exit(live.bad > 0)
