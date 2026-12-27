"""stand.py DIR RELAY_DIR: on 127.0.0.1 alone, until stdin ends: a TLS 1.3 front and one held to TLS 1.2 before the relay of this Mac, with a throw-away certificate
(relay.example, 127.0.0.1), and an HTTP proxy that writes each request line to DIR/proxy.log and passes it on; relay.example is known to the proxy alone.
Writes DIR/roots.pem, area13.json, area12.json, proxy (its address). Fronts write each connection to DIR/front.log: front, what TLS came of it."""
import asyncio, json, os, select, socket, ssl, subprocess, sys, threading, time
d, r = sys.argv[1:3]; os.makedirs(d, exist_ok=True); os.chdir(d)
up = json.load(open(r + "/blood.json"))["Nodes"][0]["DERPPort"]; NAME = "relay.example"; T = time.monotonic()
x = lambda *a: subprocess.run(a, check=True, capture_output=True)
ec = ("-newkey", "ec", "-pkeyopt", "ec_paramgen_curve:P-256", "-nodes")
x("openssl", "req", "-x509", *ec, "-keyout", "ca.key", "-out", "roots.pem", "-days", "2", "-subj", "/CN=e75 test root", "-addext", "basicConstraints=critical,CA:true", "-addext", "keyUsage=critical,keyCertSign")
open("leaf.ext", "w").write(f"subjectAltName=DNS:{NAME},IP:127.0.0.1\nextendedKeyUsage=serverAuth\nbasicConstraints=critical,CA:false\n")
x("openssl", "req", *ec, "-keyout", "leaf.key", "-out", "leaf.csr", "-subj", "/CN=relay"); x("openssl", "x509", "-req", "-in", "leaf.csr", "-CA", "roots.pem", "-CAkey", "ca.key", "-CAcreateserial", "-days", "1", "-extfile", "leaf.ext", "-out", "leaf.pem")
def log(f, s): open(f, "a").write(f"{time.strftime('%H:%M:%S')} {time.monotonic() - T:8.3f} {s}\n")
def pump(a, b):
    try:
        while c := a.recv(65536): b.sendall(c)
    except OSError: pass
    for s in (a, b):
        try: s.shutdown(socket.SHUT_RDWR)
        except OSError: pass
def both(a, b):
    for s in (a, b): s.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
    threading.Thread(target=pump, args=(a, b), daemon=True).start(); pump(b, a)
def serve(l, f, *a):
    while True: threading.Thread(target=f, args=(l.accept()[0], *a), daemon=True).start()
# asyncio, one thread: two threads on one Python TLS socket hold each other up (seen here: the first run of this stand-in)
async def carry(r, w):
    try:
        while c := await r.read(65536): w.write(c); await w.drain()
    except OSError: pass
    w.close()
def front(name, ctx, where):
    async def one(r, w):
        log("front.log", f"{name} {w.get_extra_info('ssl_object').version()}")
        plain = ssl.SSLContext(ssl.PROTOCOL_TLS_CLIENT); plain.check_hostname = False; plain.verify_mode = ssl.CERT_NONE
        x, y = await asyncio.open_connection("127.0.0.1", up, ssl=plain)
        await asyncio.gather(carry(r, y), carry(x, w))
    async def go():
        loop = asyncio.get_running_loop()
        loop.set_exception_handler(lambda l, c: log("front.log", f"{name} no TLS: {getattr(c.get('exception'), 'reason', c.get('message'))}"))
        s = await asyncio.start_server(one, "127.0.0.1", 0, ssl=ctx); where.append(s.sockets[0].getsockname()[1])
        async with s: await s.serve_forever()
    asyncio.run(go())
# The one held to 1.2 shakes hands on a plain blocking socket: asyncio shuts a refused one without sending the alert, and the other side cannot know why.
def turns(a, b):
    try:
        while True:
            for x in ([a] if a.pending() else [b] if b.pending() else select.select([a, b], [], [])[0]):
                c = x.recv(65536)
                if not c: return
                (b if x is a else a).sendall(c)
    except OSError: pass
    finally: a.close(); b.close()
def front12(c, name, ctx):
    c.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
    try: c = ctx.wrap_socket(c, server_side=True)
    except (ssl.SSLError, OSError) as e: return log("front.log", f"{name} no TLS: {getattr(e, 'reason', e)}")
    log("front.log", f"{name} {c.version()}")
    plain = ssl.SSLContext(ssl.PROTOCOL_TLS_CLIENT); plain.check_hostname = False; plain.verify_mode = ssl.CERT_NONE
    turns(c, plain.wrap_socket(socket.create_connection(("127.0.0.1", up))))
def proxy(a):
    h = b""
    while b"\r\n\r\n" not in h:
        c = a.recv(4096)
        if not c: return
        h += c
    line = h.split(b"\r\n")[0].decode(); log("proxy.log", line)
    host, port = line.split(" ")[1].rsplit(":", 1)
    if line.split(" ")[0] != "CONNECT" or host not in (NAME, "127.0.0.1"): a.sendall(b"HTTP/1.1 403 Forbidden\r\n\r\n"); return a.close()
    b = socket.create_connection(("127.0.0.1", int(port))); a.sendall(b"HTTP/1.1 200 Connection established\r\n\r\n"); both(a, b)
for f in ("proxy.log", "front.log"): open(f, "w").close()
for name, most in (("13", ssl.TLSVersion.TLSv1_3), ("12", ssl.TLSVersion.TLSv1_2)):
    ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER); ctx.load_cert_chain("leaf.pem", "leaf.key"); ctx.maximum_version = most
    at = []
    if name == "12":
        l = socket.create_server(("127.0.0.1", 0), backlog=64); at.append(l.getsockname()[1]); threading.Thread(target=serve, args=(l, front12, "TLS1.2", ctx), daemon=True).start()
    else: threading.Thread(target=front, args=("TLS1." + name[1], ctx, at), daemon=True).start()
    while not at: time.sleep(0.01)
    json.dump({"RegionID": 900, "RegionCode": "test", "Nodes": [{"Name": "900a", "RegionID": 900, "HostName": NAME, "IPv4": "127.0.0.1", "IPv6": "none", "STUNPort": -1, "DERPPort": at[0]}]}, open(f"area{name}.json", "w"))
l = socket.create_server(("127.0.0.1", 0), backlog=64); threading.Thread(target=serve, args=(l, proxy), daemon=True).start()
open("proxy", "w").write(f"http://127.0.0.1:{l.getsockname()[1]}"); open("ready", "w").close(); sys.stdin.read()
