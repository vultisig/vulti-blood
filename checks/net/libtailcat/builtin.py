"""The relay map in the library, for when none can be read: builtin.py GO.so BLOOD.so PEER, under live.sh (`builtin`), in a namespace that is loopback alone.
Tailscale's names are never looked up: a proxy here (HTTPS_PROXY) takes them all to one TLS server, which plays tailcat.dev and the four relays, each as far away
as this says, with Tailscale's own DERP server behind it. VN_ROAD: ../road's program too."""
import json
import socket
import ssl
import subprocess

import live
from live import *

if sys.argv[1] == "side":
    l = Lib(sys.argv[3])
    if sys.argv[2] == "serve":
        k = json.loads(need(l.text("key_generate")))
        kept, more = json.loads(sys.argv[4])
        h, choice, e = U64(0), VP(), VP()
        l.l.tc_server_start_nearest.argtypes = [C.c_char_p, C.c_char_p, U64, VP, VP, VP]
        st = l.l.tc_server_start_nearest(J({"key": k["private_key"], "preshared_key": k["preshared_key"], **more}), J(kept) if kept else None, NONE, C.byref(h), C.byref(choice), C.byref(e))
        if st != OK or not h.value:
            print(json.dumps([st, json.loads(C.string_at(choice.value)) if st == OK else C.string_at(e.value).decode(), ""]), flush=True)
            os._exit(0)
        ln = U64(need(l.handle("server_listen", h, NONE, 47823, 1)))
        threading.Thread(target=echoes, args=(l, ln), daemon=True).start()
        print(json.dumps([st, json.loads(C.string_at(choice.value)), json.loads(need(l.text("info", h, NONE)))["address"]]), flush=True)
        sys.stdin.readline()
    else:
        c = U64(need(l.handle("client_new", J({"address": sys.argv[4]}))))
        st, h = l.handle("client_dial", c, l.token(15), 47823, 1)
        print(st == OK and there_and_back(l, h, 300_000) is not None, flush=True)
    os._exit(0)
paths, peer = {"go": sys.argv[1], "blood": sys.argv[2]}, sys.argv[3]
HOSTS = {"tc301a.ipn.dev": 60, "tc302a.ipn.dev": 90, "tc303a.ipn.dev": 5, "tc304a.ipn.dev": 120}
MAP = "tailcat.dev"
run = lambda *a: subprocess.run(a, check=True, capture_output=True)
ec = ("-newkey", "ec", "-pkeyopt", "ec_paramgen_curve:P-256", "-nodes")
run("openssl", "req", "-x509", *ec, "-keyout", "ca.key", "-out", "ca.pem", "-days", "2", "-subj", "/CN=test root", "-addext", "basicConstraints=critical,CA:true", "-addext", "keyUsage=critical,keyCertSign")
open("all.ext", "w").write("subjectAltName=" + ",".join("DNS:" + h for h in [*HOSTS, MAP, "tc399a.ipn.dev"]) + "\nextendedKeyUsage=serverAuth\nbasicConstraints=critical,CA:false\n")
run("openssl", "req", *ec, "-keyout", "all.key", "-out", "all.csr", "-subj", "/CN=all")
run("openssl", "x509", "-req", "-in", "all.csr", "-CA", "ca.pem", "-CAkey", "ca.key", "-CAcreateserial", "-days", "1", "-extfile", "all.ext", "-out", "all.pem")
p = subprocess.Popen([peer, "serve", "-plain", "-relayed", "-file", "plain.json"], stdin=subprocess.PIPE, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
while not (os.path.exists("plain.json") and os.path.getsize("plain.json")):
    time.sleep(0.05)
time.sleep(0.3)
derp = json.load(open("plain.json"))["derp_plain_port"]
# What tailcat.dev does: "old" is TLS 1.2 alone, as it is; "gone" shuts; else what it sends.
the_map, asked, down = "old", [], set()
FAR = {**HOSTS, "tc399a.ipn.dev": 1}


def pump(a, b, wait=0.0):
    try:
        while d := a.recv(65536):
            time.sleep(wait)
            b.sendall(d)
    except (OSError, ssl.SSLError):
        pass
    for x in (a, b):
        try:
            x.shutdown(socket.SHUT_RDWR)
        except OSError:
            pass


def one(a):
    head = b""
    while b"\r\n\r\n" not in head:
        d = a.recv(4096)
        if not d:
            return
        head += d
    host = head.split()[1].decode().rsplit(":", 1)[0]
    asked.append(host)
    if host in down or host == MAP and the_map == "gone" or host != MAP and host not in FAR:
        a.sendall(b"HTTP/1.1 502 Bad Gateway\r\n\r\n")
        return a.close()
    a.sendall(b"HTTP/1.1 200 OK\r\n\r\n")
    ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    ctx.load_cert_chain("all.pem", "all.key")
    if host == MAP and the_map == "old":
        ctx.maximum_version = ssl.TLSVersion.TLSv1_2
    try:
        a = ctx.wrap_socket(a, server_side=True)
        if host == MAP:
            a.recv(4096)
            b = the_map.encode()
            a.sendall(b"HTTP/1.1 200 OK\r\nContent-Length: %d\r\nConnection: close\r\n\r\n" % len(b) + b)
            return a.close()
    except (OSError, ssl.SSLError):
        return
    b = socket.create_connection(("127.0.0.1", derp))
    threading.Thread(target=pump, args=(a, b, FAR[host] / 1000), daemon=True).start()
    pump(b, a)


at = socket.create_server(("127.0.0.1", 0), backlog=64)


def serve():
    while True:
        threading.Thread(target=one, args=(at.accept()[0],), daemon=True).start()


threading.Thread(target=serve, daemon=True).start()
ENV = {k: v for k, v in os.environ.items() if k.lower() not in ("https_proxy", "http_proxy", "no_proxy", "all_proxy")}
ENV |= {"HTTPS_PROXY": f"http://127.0.0.1:{at.getsockname()[1]}", "SSL_CERT_FILE": os.path.abspath("ca.pem"), "TS_DEBUG_NEVER_DIRECT_UDP": "1"}


def side(*a):
    return subprocess.Popen([sys.executable, os.path.abspath(__file__), "side", *a], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True, env=ENV)


def region_map(i, name):
    return {"Regions": {str(i): {"RegionID": i, "RegionCode": "new", "Nodes": [{"Name": f"{i}a", "RegionID": i, "HostName": name, "IPv4": "192.0.2.9", "IPv6": "none", "STUNPort": -1}]}}}


NEW = region_map(399, "tc399a.ipn.dev")
OLD_KEPT = {"region": region_map(303, "tc303a.ipn.dev")["Regions"]["303"], "region_map": "https://tailcat.dev/derpmap.json"}
# What tailcat.dev does, what the app hands over, what is kept, the relays that are down, and then: the relay that is chosen, by the copy or not.
for what, there, more, kept, gone, want, copy in (
        ("tailcat.dev without TLS 1.3, as it is", "old", {}, None, (), 303, True), ("no tailcat.dev", "gone", {}, None, (), 303, True), ("a page in its place", "<html>", {}, None, (), 303, True),
        ("a map without regions", '{"Regions":{}}', {}, None, (), 303, True), ("the nearest is down", "old", {}, None, ("tc303a.ipn.dev",), 301, True),
        ("no network: none is taken by chance", "gone", {}, None, tuple(HOSTS), None, True), ("no network, one is kept: it stays", "gone", {}, OLD_KEPT, tuple(HOSTS), 303, True),
        ("a newer map is read: it wins", json.dumps(NEW), {}, None, (), 399, False), ("the app hands a newer one over: it wins", "old", {"derp_map": NEW}, None, (), 399, False),
        ("the app could read none", "old", {"derp_map": {}}, None, (), 303, True), ("a relay is kept and quick: neither is needed", "old", {}, OLD_KEPT, (), 303, False),
        ("another map's address: the copy is not for it", "old", {"derp_map_url": "https://elsewhere.example/map.json"}, None, (), None, False),
        ("the app has yet to read it: it is wanted, as before", "old", {"derp_map": ""}, None, (), None, False)):
    the_map, down = there, set(gone)
    asked.clear()
    s = side("serve", paths["blood"], json.dumps([kept, more]))
    st, c, address = json.loads(s.stdout.readline())
    if want is None:
        ok(what, address == "" and (c["why"] == "map wanted" if "derp_map" in more else st == FAILURE and "no relay map" in c), f"{st} {str(c)[:120]}")
        continue
    good = st == OK and c["region"]["RegionID"] == want and c["built_in"] == copy and c["region_map"] == "https://tailcat.dev/derpmap.json"
    note = f"{c['region']['RegionID']}, {'by the copy' if c['built_in'] else 'not by the copy'}, {c['near_ms'] if c['near_ms'] is not None else c['kept_ms']} ms"
    if what.startswith(("tailcat.dev without", "a newer")):
        for k in paths:
            came = side("dial", paths[k], address).communicate(timeout=40)[0].strip()
            good = good and came == "True"
            note += f"; a {k} client: {came}"
    ok(what, good, note)
    s.stdin.write("\n"), s.stdin.flush(), s.wait(10)
if "VN_ROAD" in os.environ:
    the_map, down = "old", set()
    open("map.txt", "w").write("https://tailcat.dev/derpmap.json")
    for ways, lines, what in (("t", "", "the library reads"), ("tm", "map 5000 none\n", "the caller read none")):
        for f in ("address", "kept"):
            if os.path.exists(f):
                os.unlink(f)
        subprocess.run([os.environ["VN_ROAD"], "Mac", "_vbroad._tcp", "0", "none", "map.txt", os.path.abspath("ca.pem"), ways], input=f"{lines}address 9000 address\nidentity kept\nend\n", capture_output=True, text=True, timeout=40, env=ENV)
        k = json.load(open("kept")) if os.path.exists("kept") else {}
        ok(f"the road, {what}: the nearest of the copy, and kept", os.path.getsize("address") > 100 and k.get("region", {}).get("RegionID") == 303, k.get("region", {}).get("RegionCode"))
p.stdin.close()
sys.exit(live.bad != 0)
