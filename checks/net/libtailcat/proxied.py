"""The way out is an HTTP proxy, as in some companies: proxied.py GO.so BLOOD.so PEER [CASE ...], under live.sh (`proxied`), as root in its namespace.
Each case with server and client by either library, four pairings, one process for each side. The proxy is on 10.9.1.2 and notes what it is asked;
the relay on 10.9.1.1, which is not loopback, for that goes past any proxy. A name only the proxy can resolve shows that nobody goes past it."""
import base64
import fcntl
import socket
import ssl
import struct
import subprocess

import live
from live import *

RELAY, PROXY, MAP = "10.9.1.1", "10.9.1.2", "10.9.1.3"
NAME, MAP_NAME = "relay.example", "map.example"  # known to the proxy alone
WORD = base64.b64encode(b"me:p@ss").decode()
# proxy as told, NO_PROXY, the relay's name, whether it comes through, whether the proxy is asked, and what Blood says about it
CASES = {
    "plain": (f"http://{PROXY}:8899", "", RELAY, True, True, ""),
    "without a scheme": (f"{PROXY}:8899", "", RELAY, True, True, ""),
    "a name of the proxy's": (f"http://{PROXY}:8899", "", NAME, True, True, ""),
    "a password": (f"http://me:p%40ss@{PROXY}:8898/", "", RELAY, True, True, ""),
    "no password": (f"http://{PROXY}:8898", "", RELAY, False, True, "does not let the relay through"),
    "past it": (f"http://{PROXY}:8899", "example.com, 10.9.1.0/24", RELAY, True, False, ""),
    "another name past it": (f"http://{PROXY}:8899", "example.com,.elsewhere.example", NAME, True, True, ""),
    "mute": (f"http://{PROXY}:8897", "", RELAY, False, True, ""),
    "it hangs up": (f"http://{PROXY}:8896", "", RELAY, False, True, "does not let the relay through"),
    "in pieces": (f"http://{PROXY}:8895", "", RELAY, True, True, ""),
    "nobody there": (f"http://{PROXY}:8890", "", RELAY, False, False, "the proxy does not answer"),
    "no address": ("http://:3128", "", RELAY, False, False, "no address"),
}


def side(what, path, *a):
    l = Lib(path)
    if what == "serve":
        s, address = server(l, json.loads(a[0]))
        ln = U64(need(l.handle("server_listen", s, NONE, 47823, 1)))
        threading.Thread(target=echoes, args=(l, ln), daemon=True).start()
        print(address, flush=True)
        sys.stdin.readline()
        print(json.dumps(json.loads(need(l.text("info", s, NONE))).get("relay_error", "")), flush=True)
    elif what == "nearest":
        k = json.loads(need(l.text("key_generate")))
        h, choice, e = U64(0), VP(), VP()
        l.l.tc_server_start_nearest.argtypes = [C.c_char_p, C.c_char_p, U64, VP, VP, VP]
        st = l.l.tc_server_start_nearest(J({"key": k["private_key"], "preshared_key": k["preshared_key"], **json.loads(a[0])}), None, NONE, C.byref(h), C.byref(choice), C.byref(e))
        print(json.dumps([st, json.loads(C.string_at(choice.value)) if st == OK else C.string_at(e.value).decode()]), flush=True)
    elif what == "press":
        # A server on a relay that shuts every connection at once, for 20 s, and then a ping through the same relay by a client.
        s, address = server(l, json.loads(a[0]))
        print(address, flush=True)
        c = U64(need(l.handle("client_new", J({"address": address}))))
        l.number("client_ping", c, l.token(20))
        print(json.dumps(time.monotonic()), flush=True)
        l.number("client_ping", c, l.token(2))
    else:
        c = U64(need(l.handle("client_new", J({"address": a[0]}))))
        st, h = l.handle("client_dial", c, l.token(float(a[1])), 47823, 1)
        print(json.dumps([st == OK and there_and_back(l, h, 300_000) is not None, "" if st == OK else h]), flush=True)
    os._exit(0)


if sys.argv[1] == "side":
    side(*sys.argv[2:])
paths = {"go": sys.argv[1], "blood": sys.argv[2]}
peer = sys.argv[3]
only = sys.argv[4:] or [*CASES, "nearest", "pressed", *(["road"] if "VN_ROAD" in os.environ else [])]
s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
for i, ip in enumerate((RELAY, PROXY, MAP), 1):
    for n, x in ((0x8916, ip), (0x891C, "255.255.255.255")):
        fcntl.ioctl(s, n, struct.pack("16sH2s4s8s", f"lo:{i}".encode(), socket.AF_INET, b"", socket.inet_aton(x), b""))
seen = []


def pump(a, b):
    try:
        while d := a.recv(65536):
            b.sendall(d)
    except OSError:
        pass
    for x in (a, b):
        try:
            x.shutdown(socket.SHUT_RDWR)
        except OSError:
            pass


def one(a, port):
    head = b""
    while b"\r\n\r\n" not in head:
        d = a.recv(4096)
        if not d:
            return
        head += d
    lines = head.decode().split("\r\n")
    seen.append((port, lines[0], [x for x in lines if x.lower().startswith("proxy-authorization")], lines[1]))
    if port == 8897:
        return time.sleep(60)
    if port == 8896:
        return a.close()
    if port == 8898 and f"Proxy-Authorization: Basic {WORD}" not in lines:
        a.sendall(b"HTTP/1.1 407 Proxy Authentication Required\r\nProxy-Authenticate: Basic realm=\"x\"\r\nContent-Length: 2\r\n\r\n")
        # The page that belongs to it comes by itself.
        time.sleep(0.1)
        a.sendall(b"no")
        return a.close()
    host, to = lines[0].split(" ")[1].rsplit(":", 1)
    try:
        # Relays are measured at 443, whatever port they have, as the app does.
        b = socket.create_connection({NAME: (RELAY, r["derp_tls_port"]), MAP_NAME: (MAP, 443)}.get(host, (host, int(to))))
    except OSError:
        a.sendall(b"HTTP/1.1 502 Bad Gateway\r\n\r\n")
        return a.close()
    said = b"HTTP/1.1 200 Connection established\r\nVia: 1.1 test\r\n\r\n"
    a.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
    for k in range(0, len(said), 5 if port == 8895 else 999):
        a.sendall(said[k:k + (5 if port == 8895 else 999)])
        time.sleep(0.005 if port == 8895 else 0)
    for x, y in ((a, b), (b, a)):
        threading.Thread(target=pump, args=(x, y), daemon=True).start()


def listen(port):
    l = socket.create_server((PROXY, port), backlog=64)
    while True:
        threading.Thread(target=one, args=(l.accept()[0], port), daemon=True).start()


for port in (8895, 8896, 8897, 8898, 8899):
    threading.Thread(target=listen, args=(port,), daemon=True).start()
p = subprocess.Popen([peer, "serve", "-file", "proxied.json"], stdin=subprocess.PIPE, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, env=dict(os.environ, VN_RELAY_IP=RELAY))
while not (os.path.exists("proxied.json") and os.path.getsize("proxied.json")):
    time.sleep(0.05)
time.sleep(0.3)
r = json.load(open("proxied.json"))
open("proxied.pem", "w").write(r["derp_tls_cert"])


def region_of(name):
    # A name that is no address is in the certificate too, and has nothing to connect to without the proxy.
    node = {"Name": "900a", "RegionID": 900, "HostName": name, "STUNPort": -1, "DERPPort": r["derp_tls_port"]}
    node |= {"IPv4": RELAY, "IPv6": "none"} if name == RELAY else {}
    return {"RegionID": 900, "RegionCode": "test", "Nodes": [node]}


def start(what, lib, proxy, past, *a, direct=False):
    env = {k: v for k, v in os.environ.items() if k.lower() not in ("https_proxy", "http_proxy", "no_proxy", "all_proxy")}
    env |= {"SSL_CERT_FILE": os.path.abspath("proxied.pem"), "TS_DEBUG_NEVER_DIRECT_UDP": "1"}
    if not direct:
        env |= {"HTTPS_PROXY": proxy, "NO_PROXY": past}
    return subprocess.Popen([sys.executable, os.path.abspath(__file__), "side", what, paths[lib], *a], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True, env=env)


def nearest():
    """The choice of a relay goes the same way: the map read by the library and by the app, and the relays measured."""
    def run(*a):
        subprocess.run(a, check=True, capture_output=True)
    ec = ("-newkey", "ec", "-pkeyopt", "ec_paramgen_curve:P-256", "-nodes")
    run("openssl", "req", "-x509", *ec, "-keyout", "ca.key", "-out", "ca.pem", "-days", "2", "-subj", "/CN=map test root", "-addext", "basicConstraints=critical,CA:true", "-addext", "keyUsage=critical,keyCertSign")
    open("map.ext", "w").write(f"subjectAltName=DNS:{MAP_NAME}\nextendedKeyUsage=serverAuth\nbasicConstraints=critical,CA:false\n")
    run("openssl", "req", *ec, "-keyout", "map.key", "-out", "map.csr", "-subj", "/CN=map")
    run("openssl", "x509", "-req", "-in", "map.csr", "-CA", "ca.pem", "-CAkey", "ca.key", "-CAcreateserial", "-days", "1", "-extfile", "map.ext", "-out", "map.pem")
    open("proxied.pem", "w").write(r["derp_tls_cert"] + open("ca.pem").read())
    good = region_of(NAME)
    lost = {"RegionID": 901, "RegionCode": "no", "Nodes": [{"Name": "901a", "RegionID": 901, "HostName": "10.9.1.77", "IPv4": "10.9.1.77", "IPv6": "none", "STUNPort": -1}]}
    the_map = {"Regions": {"900": good, "901": lost}}
    ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    ctx.load_cert_chain("map.pem", "map.key")
    at = socket.create_server((MAP, 443))

    def give(c):
        try:
            c = ctx.wrap_socket(c, server_side=True)
            c.recv(4096)
            b = json.dumps(the_map).encode()
            c.sendall(b"HTTP/1.1 200 OK\r\nContent-Length: %d\r\nConnection: close\r\n\r\n" % len(b) + b)
            c.close()
        except OSError:
            pass

    def gives():
        while True:
            threading.Thread(target=give, args=(at.accept()[0],), daemon=True).start()

    threading.Thread(target=gives, daemon=True).start()
    url = f"https://{MAP_NAME}/derpmap.json"
    for what, conf in (("read by the library", {"derp_map_url": url}), ("handed in", {"derp_map_url": url, "derp_map": the_map})):
        for how, proxy, past in (("by the proxy", f"http://me:p%40ss@{PROXY}:8898", ""), ("not let through", f"http://{PROXY}:8898", ""), ("past it, where no such name is", f"http://{PROXY}:8899", ".example")):
            seen.clear()
            st, c = json.loads(start("nearest", "blood", proxy, past, json.dumps(conf)).communicate(timeout=60)[0])
            hosts = {x[1].split()[1].rsplit(":", 1)[0] for x in seen}
            want = {NAME, "10.9.1.77"} | ({MAP_NAME} if "derp_map" not in conf else set())
            if how == "by the proxy":
                    fine = st == OK and c["why"] == "chosen" and c["near_ms"] is not None and c["region"]["RegionID"] == 900 and hosts >= want
            elif "derp_map" in conf:
                fine = st == OK and c["near_ms"] is None and hosts <= want
            else:
                fine = st == FAILURE and hosts <= want
            ok(f"blood: the nearest, the map {what}, {how}", fine, f"{st} {str(c)[-120:]} asked for {sorted(hosts)}")


def pressed():
    """No proxy: a relay that lets nobody in is not asked without pause, and is asked at once when somebody calls."""
    met = []
    at = socket.create_server((RELAY, 0), backlog=512)

    def shut():
        while True:
            c = at.accept()[0]
            met.append(time.monotonic())
            c.close()

    threading.Thread(target=shut, daemon=True).start()
    where = region_of(RELAY)
    where["Nodes"][0]["DERPPort"] = at.getsockname()[1]
    for name in paths:
        met.clear()
        p = start("press", name, "", "", json.dumps(where), direct=True)
        p.stdout.readline()
        called = json.loads(p.stdout.readline())
        p.wait(20)
        before, after = len([x for x in met if x < called]), [x - called for x in met if x >= called]
        ok(f"{name}: a relay that lets nobody in, a server and a client for 20 s", 10 < before < 150, f"asked {before} times")
        ok(f"{name}: and at once when somebody calls", after and after[0] < 0.3, f"after {after[0] if after else -1:.3f} s")


def by_road():
    """blood/net/road (VN_ROAD: ../road's program), both ends: Options.proxy."""
    for how, proxy, asks in (("by the proxy", f"http://me:p%40ss@{PROXY}:8898", True), ("without one", "", False)):
        seen.clear()
        open("area.json", "w").write(json.dumps(region_of(NAME)))
        env = {k: v for k, v in os.environ.items() if k.lower() not in ("https_proxy", "http_proxy", "no_proxy", "all_proxy")}
        env |= {"HTTPS_PROXY": proxy}
        both = [subprocess.Popen([os.environ["VN_ROAD"], n, "_vbroad._tcp", "0", "none", "area.json", os.path.abspath("proxied.pem"), "tr"], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True, env=env) for n in ("Mac", "Phone")]

        def tell(p, line):
            p.stdin.write(line + "\n"), p.stdin.flush()
            return p.stdout.readline().strip()

        h, g = both
        [p.stdout.readline() for p in both]
        tell(h, "address 8000 roads-address")
        tell(h, "keep ee01:1")
        tell(g, "dial ee01 roads-address")
        tell(g, 'send ee01 g 0 ={"t":"hello","sid":"ee01","response":"x"}')
        came = tell(h, "next ee01 h 0 6000")
        ok(f"road: {how}", came.startswith("frame") == asks and (len(seen) >= 2) == asks, f"{came[:40]}, the proxy asked {len(seen)} times")
        [(p.stdin.write("end\n"), p.stdin.flush(), p.wait(20)) for p in both]


if __name__ == "__main__":
    for case in only:
        if case == "nearest":
            nearest()
            continue
        if case == "pressed":
            pressed()
            continue
        if case == "road":
            by_road()
            continue
        proxy, past, name, comes, asked, why = CASES[case]
        for sn in paths:
            for cn in paths:
                seen.clear()
                a = start("serve", sn, proxy, past, json.dumps(region_of(name)))
                address = a.stdout.readline().strip()
                # The server alone, first, so that the proxy's notes tell whose they are.
                time.sleep(1.5)
                hers = len(seen)
                b = start("dial", cn, proxy, past, address, "12" if comes else "2.5")
                got, said = json.loads(b.communicate(timeout=60)[0] or "[null, null]")
                his = len(seen) - hers
                a.stdin.write("\n"), a.stdin.flush()
                told = json.loads(a.stdout.readline() or '""')
                a.wait(10)
                # Go's server asks late; and neither may press a proxy that does not let it through.
                right = got == comes and ((hers > 0) == asked or sn == "go") and (his > 0) == asked and len(seen) < 60
                to = f"{'[' + name + ']' if ':' in name else name}:{r['derp_tls_port']}"
                right = right and all(x[1] == f"CONNECT {to} HTTP/1.1" and x[3] == f"Host: {to}" and x[2] == ([f"Proxy-Authorization: Basic {WORD}"] if "me:" in proxy else []) for x in seen)
                note = ""
                if cn == "blood" and why:
                    right = right and why in said
                    note = said
                if sn == "blood" and why:
                    right = right and why in told
                ok(f"{sn}-{cn}: {case}", right, f"{'through' if got else 'not through'}, the proxy asked {hers} and {his} times{'; ' + note if note else ''}{'; ' + told if told and sn == 'blood' else ''}")
    p.stdin.close()
    sys.exit(live.bad != 0)
