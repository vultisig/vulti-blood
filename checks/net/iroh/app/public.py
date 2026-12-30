#!/usr/bin/env python3
"""public.py IROH_CHECK LIBVULTI_NET: the port against the released app's library through iroh's own public relays, as an app would use them: the four of
`iroh_app.RELAYS`, the usual roots, keys made for the run. Each pairing connects once for a code and once for sync and carries 50 KB each way: no load, nothing
malformed, and not to be put in a loop. Where the only way out is a proxy (HTTPS_PROXY, by CONNECT) the relays' names are given addresses of this machine from which
it goes there; that wants root, and TLS is still between the program and the relay."""
import os, socket, subprocess, sys, threading, time, urllib.parse
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
NAMES = [f"{n}.relay.n0.iroh.link" for n in ("use1-1", "usw1-1", "euc1-1", "aps1-1")]
proxy = os.environ.get("HTTPS_PROXY")
if proxy and "INSIDE" not in os.environ:
    os.execvpe("unshare", ["unshare", "-m", sys.executable, "-I", os.path.abspath(__file__), *map(os.path.abspath, sys.argv[1:3])], {**os.environ, "INSIDE": "1"})
if proxy:
    open("hosts", "w").write("127.0.0.1 localhost\n" + "".join(f"127.0.1.{i + 1} {n} {n}.\n" for i, n in enumerate(NAMES)))
    subprocess.run(["mount", "--make-rprivate", "/"], check=True); subprocess.run(["mount", "--bind", "hosts", "/etc/hosts"], check=True)
    to = urllib.parse.urlparse(proxy)
    def carry(a, b):
        try:
            while d := a.recv(65536): b.sendall(d)
            b.shutdown(socket.SHUT_WR)
        except OSError: pass
    def one(a, name):
        import base64
        b = socket.create_connection((to.hostname, to.port), 10); auth = ""
        if to.username: auth = "Proxy-Authorization: Basic " + base64.b64encode(f"{urllib.parse.unquote(to.username)}:{urllib.parse.unquote(to.password or '')}".encode()).decode() + "\r\n"
        b.sendall(f"CONNECT {name}:443 HTTP/1.1\r\nHost: {name}:443\r\n{auth}\r\n".encode()); head = b""
        while not head.endswith(b"\r\n\r\n"):
            c = b.recv(1)
            if not c: break
            head += c
        if b" 200 " not in head.split(b"\r\n")[0]: print("proxy:", name, head.split(b"\r\n")[0], flush=True); a.close(); b.close(); return
        b.settimeout(None)
        threading.Thread(target=carry, args=(a, b), daemon=True).start(); carry(b, a)
    def serve(l, name):
        while True: threading.Thread(target=one, args=(l.accept()[0], name), daemon=True).start()
    for i, n in enumerate(NAMES): threading.Thread(target=serve, args=(socket.create_server((f"127.0.1.{i + 1}", 443)), n), daemon=True).start()

from node import *
Blood.program, Released.lib = (os.path.abspath(p) for p in sys.argv[1:3])
RELAYS, bad = [f"https://{n}./" for n in NAMES], 0
def ok(what, good, seen=""):
    global bad; bad += not good; print(("ok: " if good else "BAD: ") + what + ("" if good else f"   {seen}"), flush=True)
def both(*calls):
    out = [None] * len(calls); ts = [threading.Thread(target=lambda i=i: out.__setitem__(i, calls[i]())) for i in range(len(calls))]
    [t.start() for t in ts]; [t.join() for t in ts]; return out
for A, B in ((Blood, Blood), (Blood, Released), (Released, Blood), (Released, Released)):
    n = f"{A.__name__} dials {B.__name__}"; t = time.time()
    a, b = (X(RELAYS, **(dict(relay_only=True) if X is Released else {})) for X in (A, B))
    x, y = both(lambda: a.address(15000), lambda: b.address(15000))
    ok(f"{n}: both have an address after {time.time() - t:.1f} s, at {x.split(',')[-1]} and {y.split(',')[-1]}", x and y, (x, y))
    for kind in (0, 1):
        t = time.time(); c, d = both(lambda: a.dial(y, kind, 15000), lambda: b.accept(kind)); t = time.time() - t
        ok(f"{n}, kind {kind}: connected in {t * 1000:.0f} ms", c and d, (c, d, getattr(a, "why", "")))
        if not (c and d): continue
        t = time.time(); r = both(lambda: a.write(c, 50_000, 1), lambda: b.read(d, 50_000, 1), lambda: b.write(d, 50_000, 2), lambda: a.read(c, 50_000, 2)); t = time.time() - t
        ok(f"{n}, kind {kind}: 50 KB each way in {t * 1000:.0f} ms", r[0] and r[2] and r[1].startswith("right") and r[3].startswith("right"), r)
        a.finish(c); e = b.eof(d); ok(f"{n}, kind {kind}: the end arrives", e == "end", e); a.end(c); b.end(d)
    a.close(); b.close()
print(f"{bad} bad", flush=True); os._exit(bad > 0)
