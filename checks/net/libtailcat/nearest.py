"""tc_server_start_nearest: nearest.py GO.so BLOOD.so RELAY_JSON, as root in a namespace of its own (live.sh ... nearest).
Relays here are TLS servers on 127.0.0.x:443 that answer /derp/probe after a set time; one is Tailscale's own behind a proxy.
Its rules alone, on given times: blood/net/relaymap and ../relaymap/swift.py. SSL_CERT_FILE is written over here."""
import socket
import ssl
import subprocess

import live
from live import *

go, l, relay = Lib(sys.argv[1]), Lib(sys.argv[2]), json.load(open(sys.argv[3]))
judged = "judged" in sys.argv[4:]
KEYS = json.loads(need(l.text("key_generate")))
CONF = {"key": KEYS["private_key"], "preshared_key": KEYS["preshared_key"]}


def run(*a, **k):
    subprocess.run(a, check=True, capture_output=True, **k)


run("openssl", "req", "-x509", "-newkey", "ec", "-pkeyopt", "ec_paramgen_curve:P-256", "-nodes", "-keyout", "ca.key", "-out", "ca.pem", "-days", "2", "-subj", "/CN=nearest test root",
    "-addext", "basicConstraints=critical,CA:true", "-addext", "keyUsage=critical,keyCertSign")


def cert(name, ip):
    open(name + ".ext", "w").write(f"subjectAltName=IP:{ip}\nextendedKeyUsage=serverAuth\nbasicConstraints=critical,CA:false\n")
    run("openssl", "req", "-newkey", "ec", "-pkeyopt", "ec_paramgen_curve:P-256", "-nodes", "-keyout", name + ".key", "-out", name + ".csr", "-subj", "/CN=" + name)
    run("openssl", "x509", "-req", "-in", name + ".csr", "-CA", "ca.pem", "-CAkey", "ca.key", "-CAcreateserial", "-days", "1", "-extfile", name + ".ext", "-out", name + ".pem")


class Server:
    """`answer(path)` gives the bytes to send, None to say nothing for good. Counts connections and requests."""

    def __init__(self, ip, answer, cert_ip=None):
        self.ip, self.answer, self.asked, self.met, self.probed = ip, answer, 0, 0, 0
        cert(ip, cert_ip or ip)
        self.ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        self.ctx.load_cert_chain(ip + ".pem", ip + ".key")
        self.s = socket.create_server((ip, 443), backlog=64)
        threading.Thread(target=self.serve, daemon=True).start()

    def serve(self):
        while True:
            c, _ = self.s.accept()
            self.met += 1
            threading.Thread(target=self.one, args=(c,), daemon=True).start()

    def one(self, c):
        try:
            c = self.ctx.wrap_socket(c, server_side=True)
            buf, first = b"", 1
            while True:
                while b"\r\n\r\n" not in buf:
                    d = c.recv(4096)
                    if not d:
                        return
                    buf += d
                head, buf = buf.split(b"\r\n\r\n", 1)
                if b"Upgrade: DERP" in head:
                    # The server that was started comes to stay.
                    c.close()
                    return
                self.asked += 1
                self.probed += first
                first = 0
                a = self.answer(head.split()[1].decode())
                if a is None:
                    time.sleep(60)
                c.sendall(a)
                if b"onnection: close" in head:
                    c.close()
                    return
        except OSError:
            pass


class Relay(Server):
    def __init__(self, ip, ms, **k):
        self.ms = ms
        super().__init__(ip, self.probe, **k)

    def probe(self, path):
        assert path == "/derp/probe", path
        if self.ms is None:
            return None
        time.sleep(self.ms / 1000)
        return b"HTTP/1.1 200 OK\r\nContent-Length: 0\r\n\r\n"


def area(i, ip, **more):
    return {"RegionID": i, "RegionCode": f"r{i}", "RegionName": f"Region {i}", "Latitude": 1.5, "Nodes": [{"Name": f"{i}a", "RegionID": i, "HostName": ip, "IPv4": ip, "IPv6": "none", "STUNPort": -1}], **more}


R = {302: Relay("127.0.0.2", 80), 303: Relay("127.0.0.3", 30), 304: Relay("127.0.0.4", 1), 305: Relay("127.0.0.5", 1, cert_ip="127.0.0.77")}
FOUR = {str(i): area(i, r.ip, **({"Avoid": True} if i == 304 else {})) for i, r in R.items()}
the_map = {"Regions": FOUR}
how = "length"


def map_answer(path):
    b = json.dumps(the_map, indent=1).encode() if not isinstance(the_map, bytes) else the_map
    if how == "silent":
        return None
    if how == "chunks":
        return b"HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n" + b"".join(b"%x\r\n%s\r\n" % (len(b[i:i + 100]), b[i:i + 100]) for i in range(0, len(b), 100)) + b"0\r\n\r\n"
    if how == "end":
        return b"HTTP/1.1 200 OK\r\n\r\n" + b
    if how == "elsewhere":
        return b"HTTP/1.1 302 Found\r\nLocation: https://127.0.0.9/other\r\nContent-Length: 0\r\n\r\n"
    return b"HTTP/1.1 200 OK\r\nContent-Length: %d\r\n\r\n" % len(b) + b


M = Server("127.0.0.9", map_answer)
URL = "https://127.0.0.9/derpmap.json"
open(os.environ["SSL_CERT_FILE"], "w").write(open("ca.pem").read() + relay["derp_tls_cert"])
l.l.tc_server_start_nearest.argtypes = [C.c_char_p, C.c_char_p, U64, VP, VP, VP]


def start(kept=None, token=NONE, conf=None, raw=None, wanted=False):
    """(status, server, choice or message, seconds); counts begin anew."""
    for x in [M, *R.values()]:
        x.asked = x.met = x.probed = 0
    h, choice, e = U64(7), VP(7), VP()
    k = raw if raw is not None else None if kept is None else J(kept)
    began = time.monotonic()
    s = l.l.tc_server_start_nearest(J({**CONF, "derp_map_url": URL} if conf is None else conf), k, token, C.byref(h), C.byref(choice), C.byref(e))
    took = time.monotonic() - began
    assert (s == OK) == (h.value != 0 or wanted) == bool(choice.value) == (not e.value), (s, h.value, choice.value, e.value)
    v = choice if s == OK else e
    text = C.string_at(v.value).decode()
    l.l.tc_free(v)
    return s, h.value, json.loads(text) if s == OK else text, took


def host_in(h):
    """The relay the server's address names."""
    a = json.loads(need(l.text("info", U64(h), NONE)))["address"]
    p = json.loads(need(l.text("address_parse", a.encode())))
    return p["regions"][0]["Nodes"][0]["HostName"], p["regions"]


def right(what, r, why, i, kept_ms=None, near_ms=None, longest=2.0):
    """ms: (least, most) or None for null."""
    s, h, c, took = r
    good = s == OK and c["why"] == why and c["region_map"] == URL and took < longest
    for k, want in (("kept_ms", kept_ms), ("near_ms", near_ms)):
        good = good and (c[k] is None if want is None else c[k] is not None and want[0] <= c[k] <= want[1])
    if good and i is not None:
        good = c["region"] == i and host_in(h)[0] == i["Nodes"][0]["HostName"]
    ok(what, good, f"{took:.2f} s, {c if s != OK else {k: v for k, v in c.items() if k != 'region_map'}}"[:330])
    if s == OK:
        l.close(h)
    return c


def rules():
    global how, the_map
    A = {i: FOUR[str(i)] for i in R}
    right("nothing kept: the nearest", start(), "chosen", A[303], None, (30, 60))
    ok("  three requests on one connection to each, one map; the one to avoid is let alone", (R[303].asked, R[303].probed, R[302].asked, R[302].probed, R[304].met, M.asked) == (3, 1, 3, 1, 0, 1), [(x.asked, x.probed) for x in R.values()])
    right("  without its own certificate's name nobody is measured", start({"region": A[305], "region_map": URL}), "kept", A[305], None, (30, 60))
    for how in ("chunks", "end"):
        right(f"  the map in another way: {how}", start(), "chosen", A[303], None, (30, 60))
    how = "length"
    right("a quick one is kept", start({"region": A[302], "region_map": URL}), "kept", A[302], (80, 120), None)
    ok("  and nobody else is asked", M.met == R[303].met == 0 and R[302].asked == 3)
    right("one kept although it is to be avoided", start({"region": A[304], "region_map": URL}), "kept", A[304], (1, 30), None)
    right("one of another map does not count", start({"region": A[302], "region_map": "https://tailcat.dev/derpmap.json"}), "chosen", A[303], None, (30, 60))
    right("nor one without a map", start({"region": A[302]}), "chosen", A[303], None, (30, 60))
    R[302].ms = 260
    right("a slow one is left for one much nearer", start({"region": A[302], "region_map": URL}), "switched", A[303], (260, 330), (30, 60), 3)
    R[303].ms = 200
    right("but not for one a little nearer", start({"region": A[302], "region_map": URL}), "kept", A[302], (260, 299), (200, 260), 3)
    R[303].ms = 30
    the_map = {"Regions": {"302": A[302]}}
    R[302].ms = 230
    right("nor for itself", start({"region": A[302], "region_map": URL}), "kept", A[302], (230, 300), (230, 300), 4)
    for the_map, how, say in ((b"<html>", "length", "is none"), ({"Regions": {}}, "length", "is empty"), ({"Regions": FOUR}, "elsewhere", "is elsewhere")):
        right(f"slow, and the map {say}", start({"region": A[302], "region_map": URL}), "kept", A[302], (230, 300), None, 3)
        s, h, c, took = start()
        ok("  with nothing kept either: no server", s == FAILURE and "no relay map" in c, c)
    how, the_map, R[302].ms = "length", {"Regions": FOUR}, 80
    gone = area(302, "127.0.0.66")
    c = right("a kept relay that is gone stays at first", start({"region": gone, "region_map": URL}), "kept", gone, None, (30, 90))
    now = int(time.time())
    ok("  and that it did not answer is to be kept", c["silent"]["times"] == 1 and abs(c["silent"]["since"] - now) < 5 and c["silent"]["last"] == c["silent"]["since"], c["silent"])
    old = lambda **k: {"region": gone, "region_map": URL, "silent": {"since": now - 3700, "last": now - 60, "times": 2, **k}}
    c = right("  silent three times and for an hour: left for the nearest", start(old()), "switched", A[303], None, (30, 90))
    ok("  and nothing more is kept of it", c["silent"] is None, c)
    for what, k in (("for less than an hour", {"since": now - 3000}), ("only twice", {"times": 1}), ("a week ago", {"since": now - 900_000, "last": now - 700_000}), ("by a clock that was set back", {"last": now + 5000})):
        c = right(f"  silent {what}: it stays", start(old(**k)), "kept", gone, None, (30, 90))
    c = right("  silent for long, and there it is again: it stays", start({**old(), "region": A[302]}), "kept", A[302], (80, 130), None)
    ok("  and is not silent any more", c["silent"] is None, c)
    the_map = {"Regions": {"7": area(7, "127.0.0.66"), "8": area(8, "127.0.0.67")}}
    c = right("  silent for long, and nobody else answers either, as without a network: it stays", start(old()), "kept", gone, None, None)
    ok("  and that does not count", c["silent"] == old()["silent"], c["silent"])
    the_map = {"Regions": FOUR}
    s, h, c, took = start(old(), conf={**CONF, "derp_map_url": URL, "derp_map": ""}, wanted=True)
    ok("  the app reads the map: it is wanted", s == OK and h == 0 and c["why"] == "map wanted", c)
    right("  and with it the dead one is left", start(old(), conf={**CONF, "derp_map_url": URL, "derp_map": the_map}), "switched", A[303], None, (30, 90))
    for bad_one in (5, "x", None, {"since": "x", "last": -1, "times": 1e9}):
        right(f"  a silence that is none ({bad_one}): it stays", start({"region": gone, "region_map": URL, "silent": bad_one}), "kept", gone, None, (30, 90))
    right("a kept region no server starts on", start({"region": {**A[302], "RegionID": 0}, "region_map": URL}), "fell back", A[303], (80, 120), (30, 60))
    right("a kept region that is none", start({"region": "x", "region_map": URL}), "fell back", A[303], None, (30, 60))
    the_map = {"Regions": {"7": area(7, "127.0.0.66"), "8": {"RegionID": 0, "Nodes": []}}}
    c = right("nobody answers: any of the map, kept as the address has it", start(), "chosen", None, None, None)
    ok("  ", c["region"]["RegionID"] == 1 and c["region"]["Nodes"][0]["HostName"] == "127.0.0.66" and "Latitude" not in c["region"], c["region"])
    the_map = {"Regions": {"303": {**A[303], "RegionID": 0}, "302": A[302]}}
    c = right("the nearest is one no server starts on: any", start(), "chosen", None, None, (30, 60))
    ok("  ", c["region"]["Nodes"][0]["HostName"] == "127.0.0.2", c["region"])
    the_map = {"Regions": FOUR}


def threads():
    """The library's own: Python's servers here have one for each connection."""
    return len(os.listdir("/proc/self/task")) - threading.active_count()


def patience():
    global how
    R[303].ms = None
    A = FOUR["302"]
    right("one relay says nothing: 4 s, and the other", start(), "chosen", A, None, (80, 130), 5)
    right("the kept one says nothing: 4 s, the others are asked, 4 s, and it is used", start({"region": FOUR["303"], "region_map": URL}), "kept", FOUR["303"], None, (80, 130), 9)
    t = l.token(1)
    s, h, c, took = start(token=t)
    ok("a token that ends after 1 s", s == TIMEOUT and took < 1.3, f"{s} {c} {took:.2f} s")
    t = l.token()
    threading.Timer(1.0, lambda: l.plain("token_cancel", t)).start()
    time.sleep(0.5)
    before = threads()
    s, h, c, took = start(token=t)
    ok("a token cancelled after 0.5 s", s == CANCELLED and took < 0.8, f"{s} {c} {took:.2f} s")
    time.sleep(0.5)
    ok("  and its threads are gone, though the relay still says nothing", threads() <= before, f"{before} {threads()}")
    s, h, c, took = start(token=t)
    ok("a token cancelled before: nobody is asked", s == CANCELLED and took < 0.1 and M.met == 0, f"{s} {c} {took:.2f} s")
    how = "silent"
    s, h, c, took = start()
    ok("the map's server says nothing: 5 s, once more, and no server", s == FAILURE and 9.9 < took < 11.5, f"{s} {c} {took:.2f} s")
    how, R[303].ms = "length", 30


def refusals():
    for what, a, status in (
        ("a region given", {"conf": {**CONF, "region": FOUR["302"]}}, INVALID), ("a region's number given", {"conf": {**CONF, "region_id": 3}}, INVALID), ("no keys", {"conf": {}}, INVALID), ("no pre-shared key", {"conf": {"key": CONF["key"]}}, INVALID),
        ("an unknown field", {"conf": {**CONF, "x": 1}}, INVALID), ("kept that is no JSON", {"raw": b"{"}, INVALID), ("kept with a key in it", {"kept": {"region": {}, "private_key": "x"}}, INVALID), ("a wrong token", {"token": U64(12345)}, CLOSED),
        ("a map without TLS", {"conf": {**CONF, "derp_map_url": "http://127.0.0.9/"}}, FAILURE)):
        s, h, c, took = start(**a)
        ok(f"refused: {what}", s == status and took < 0.2 and CONF["key"] not in c and M.met == 0, (s, c))
    e = VP()
    s = l.l.tc_server_start_nearest(J(CONF), None, NONE, None, None, C.byref(e))
    ok("refused: nowhere to put it", s == INVALID)
    for raw in (b"", b"null", b"{}"):
        s, h, c, took = start(raw=raw)
        ok(f"nothing kept: {raw}", s == OK and c["why"] == "chosen")
        l.close(h)


def by_the_app():
    """derp_map: the app reads the map, the library never does."""
    A, all_ = {**CONF, "derp_map_url": URL}, lambda m: {**A, "derp_map": m}
    s, h, c, took = start(conf=all_(""), wanted=True)
    ok("the app reads the map, nothing kept: it is wanted, and nobody was asked", s == OK and h == 0 and c == {"region": None, "region_map": URL, "why": "map wanted", "kept_ms": None, "near_ms": None} and M.met == 0 and took < 0.2, (s, h, c))
    right("  with it: the nearest", start(conf=all_(the_map)), "chosen", FOUR["303"], None, (20, 80))
    ok("  and the map's server was not asked", M.met == 0)
    right("kept and quick: no map is wanted", start({"region": FOUR["302"], "region_map": URL}, conf=all_("")), "kept", FOUR["302"], (70, 150), None)
    ok("  nor read", M.met == 0)
    R[302].ms = 260
    SLOW = {"region": FOUR["302"], "region_map": URL}
    s, h, c, took = start(SLOW, conf=all_(""), wanted=True)
    ok("kept and slow: it is wanted", s == OK and h == 0 and c["why"] == "map wanted" and c["kept_ms"] > 200 and M.met == 0, (s, h, c))
    right("  with it: left for the nearest", start(SLOW, conf=all_(the_map)), "switched", FOUR["303"], (200, 400), (20, 80))
    right("  no map came: it stays", start(SLOW, conf=all_({})), "kept", FOUR["302"], (200, 400), None)
    R[302].ms = 80
    s, h, c, took = start(conf=all_({}))
    ok("no map came, nothing kept: no server, and the library does not read it either", s == FAILURE and M.met == 0, (s, c))
    s, h, c, took = start(conf=all_({**the_map, "x": "y" * (1 << 20)}))
    ok("a map above 1 MiB is no map", s == FAILURE and M.met == 0, (s, c))
    s, h, c, took = start(conf=all_({"Regions": {"1": 5, "2": {"Nodes": "x"}, "3": None}}))
    ok("nor is one of another shape", s == FAILURE and M.met == 0, (s, c))
    for what, m in (("a number", 5), ("text", "x"), ("a list", [])):
        s, h, c, took = start(conf=all_(m))
        ok(f"refused: a map that is {what}", s == INVALID and M.met == 0, (s, c))
    h, e = U64(7), VP()
    s = l.l.tc_server_new(J({**CONF, "region": FOUR["302"], "derp_map": {}}), C.byref(h), C.byref(e))
    ok("refused: a map for tc_server_new, as by Go", s == INVALID and "unknown field" in C.string_at(e.value).decode(), s)
    l.l.tc_free(e)


def in_blood(way):
    """The same call from a program in Blood (../direct)."""
    open("map.txt", "w").write(URL)
    r = subprocess.run([way, "serve", "map.txt", os.environ["SSL_CERT_FILE"], "address", "1"], capture_output=True, text=True, timeout=20)
    a = open("address", "rb").read() if os.path.exists("address") else b""
    p = json.loads(need(l.text("address_parse", a))) if a else {}
    ok("called from Blood: the nearest", r.returncode == 0 and '"why":"chosen"' in r.stdout and p["regions"][0]["Nodes"][0]["HostName"] == "127.0.0.3", r.stdout[:200])


def in_road(road):
    """blood/net/road by a map: the relay is kept with the keys, in the Swift app's form (../road)."""
    open("map.txt", "w").write(URL)

    def one(identity, to):
        for f in ("address", to):
            if os.path.exists(f):
                os.unlink(f)
        r = subprocess.run([road, "Mac", "_vbroad._tcp", "47823", identity, "map.txt", os.environ["SSL_CERT_FILE"], "t"], input=f"address 8000 address\nidentity {to}\nend\n",
                           capture_output=True, text=True, timeout=30)
        return open("address").read(), json.load(open(to)) if os.path.exists(to) else None

    a, i = one("none", "i1")
    ok("the road by a map: chosen, and kept as the Swift does", set(i) == {"private_key", "preshared_key", "region", "region_map"} and i["region_map"] == URL and i["region"]["Nodes"][0]["HostName"] == "127.0.0.3", str(i and set(i)))
    b, j = one("i1", "i2")
    ok("  the same relay and address at the next start, and nothing new", a == b and j is None)
    json.dump({k: i[k] for k in ("private_key", "preshared_key")}, open("i3", "w"))
    c, k = one("i3", "i4")
    ok("  keys without a relay: the keys stay, a relay is chosen", c == a and k == i)
    json.dump({**i, "region_map": "https://elsewhere/"}, open("i5", "w"))
    c, k = one("i5", "i6")
    ok("  a relay of another map: chosen anew", c == a and k == i)
    gone = {**i, "region": area(302, "127.0.0.66")}
    json.dump(gone, open("i10", "w"))
    c, k = one("i10", "i11")
    ok("  a kept relay that does not answer: it stays, and that is kept with it", c not in ("", a) and k and k["silent"]["times"] == 1 and {x: k[x] for x in gone} == gone, k and k.get("silent"))
    json.dump({**gone, "silent": {"since": int(time.time()) - 4000, "last": int(time.time()) - 5, "times": 2}}, open("i12", "w"))
    c, k = one("i12", "i13")
    ok("  the third time and an hour later: the nearest, and nothing of it is left", c == a and k == i, k and k.get("silent"))
    # The caller reads the map (`m`): asked once, and only where it is needed.
    json.dump(the_map, open("m1", "w"))
    open("m2", "w").write('{"Regions": {}}, "region_id": 7')
    M.met = 0

    def asked(identity, to, lines):
        for f in ("address", to):
            if os.path.exists(f):
                os.unlink(f)
        r = subprocess.run([road, "Mac", "_vbroad._tcp", "47823", identity, "map.txt", os.environ["SSL_CERT_FILE"], "tm"], input=f"{lines}\naddress 9000 address\nidentity {to}\nend\n",
                           capture_output=True, text=True, timeout=40)
        return r.stdout, open("address").read() if os.path.exists("address") else "", json.load(open(to)) if os.path.exists(to) else None

    said, c, k = asked("i3", "i7", "map 5000 m1\nmap 500 m1")
    ok("  the road's caller reads the map: wanted once, and the nearest chosen", f"wanted {URL}" in said and "not wanted" in said and c == a and k == i, said[:200])
    said, c, k = asked("i1", "i8", "map 2500 m1")
    ok("  a relay kept and quick: not wanted", "not wanted" in said and c == a and k is None, said[:200])
    for what, f in (("none", "none"), ("not JSON", "m2")):
        said, c, k = asked("i3", "i9", f"map 5000 {f}")
        ok(f"  the map that came is {what}: no address, and the road goes on", f"wanted {URL}" in said and c == "" and "closed" in said, (said[:200], c[:20]))
    ok("  the map's server was never asked by the library", M.met == 0)


def leaks():
    # What the system keeps of a thread that ended and was never let go is 8 MiB of addresses.
    room = lambda: int(open("/proc/self/statm").read().split()[0]) >> 8
    here = lambda: (len(os.listdir("/proc/self/fd")), len(os.listdir("/proc/self/task")))
    for x in R.values():
        x.ms = 1
    l.close(start()[1])
    time.sleep(0.5)
    before, size = here(), room()
    for i in range(40):
        s, h, c, took = start({"region": FOUR["302"], "region_map": URL} if i % 2 else None, token=l.token(0.02) if i % 4 == 0 else NONE)
        if s == OK:
            l.close(h)
    for _ in range(40):
        time.sleep(0.1)
        after = here()
        if after[0] <= before[0] + 1 and after[1] <= before[1] + 1:
            break
    ok("  nor room kept for them", room() - size < 300, f"{size} {room()} MiB")
    ok("40 times: no thread or descriptor left", after[0] <= before[0] + 1 and after[1] <= before[1] + 1, f"{before} {after}")


def whole():
    """Tailscale's relay on 127.0.0.1, reached at port 443 for its time and at its own for the rest."""
    def proxy():
        s = socket.create_server(("127.0.0.1", 443), backlog=64)
        while True:
            a, _ = s.accept()
            b = socket.create_connection(("127.0.0.1", relay["derp_tls_port"]))
            for x, y in ((a, b), (b, a)):
                threading.Thread(target=pump, args=(x, y), daemon=True).start()

    def pump(a, b):
        try:
            while d := a.recv(65536):
                b.sendall(d)
            b.shutdown(socket.SHUT_WR)
        except OSError:
            pass

    global the_map
    threading.Thread(target=proxy, daemon=True).start()
    time.sleep(0.2)
    mine = area(900, "127.0.0.1")
    mine["Nodes"][0]["DERPPort"] = relay["derp_tls_port"]
    the_map = {"Regions": {**FOUR, "900": mine}}
    for x in R.values():
        x.ms = 40
    s, h, c, took = start()
    ok("Tailscale's own relay is the nearest", s == OK and c["region"] == mine, c)
    address = json.loads(need(l.text("info", U64(h), NONE)))["address"]
    ln = U64(need(l.handle("server_listen", U64(h), NONE, 47823, 1)))
    threading.Thread(target=echoes, args=(l, ln), daemon=True).start()
    for name, x in (("go", go), ("blood", l)):
        cl = U64(need(x.handle("client_new", J({"address": address}))))
        d = x.handle("client_dial", cl, x.token(15), 47823, 1)
        ok(f"{name} dials the server through it, 100 kB there and back", d[0] == OK and there_and_back(x, d[1], 100_000) is not None, d if d[0] != OK else "")
    kept = {"region": c["region"], "region_map": c["region_map"]}
    l.close(h)
    s, h, c, took = start(kept)
    ok("started again on what was kept: the same address", s == OK and c["why"] == "kept" and json.loads(need(l.text("info", U64(h), NONE)))["address"] == address)
    l.close(h)


if judged:
    s, h, c, took = start()
    ok("as on iOS without a judge: nobody is measured, no server without a map", s == FAILURE, (s, c))
    T = C.CFUNCTYPE(C.c_int32, C.POINTER(VP), C.POINTER(SZ), SZ, C.c_char_p)
    hosts, verdict = [], 1

    def judge(certificates, lengths, count, host):
        hosts.append(host.decode())
        time.sleep(0.05)
        return verdict
    f = T(judge)
    l.l.tc_set_chain_judge(f)
    the_map = {"Regions": {str(i): area(i, "127.0.0.%d" % (2 + i % 2)) for i in range(1, 21)}}
    r = start()
    ok("with one that says yes: 20 regions, a few at once, each asked about", r[0] == OK and r[2]["why"] == "chosen" and r[2]["region"]["Nodes"][0]["HostName"] == "127.0.0.3" and len(hosts) >= 21 and set(hosts) <= {"127.0.0.9", "127.0.0.2", "127.0.0.3", "127.0.0.4"}, (r[2], len(hosts), f"{r[3]:.2f} s"))
    l.close(r[1])
    verdict = 0
    s, h, c, took = start()
    ok("with one that says no: as if there were no map", s == FAILURE and M.asked == 0, (s, c))
else:
    rules()
    refusals()
    by_the_app()
    patience()
    if os.environ.get("VN_WAY"):
        in_blood(os.environ["VN_WAY"])
    if os.environ.get("VN_ROAD"):
        in_road(os.environ["VN_ROAD"])
    whole()
    leaks()
print("all as expected" if live.bad == 0 else f"{live.bad} FAILED", flush=True)
os._exit(live.bad > 0)
