#!/usr/bin/env python3
"""by_proxy.py COMMAND ...: runs it where iroh's four public relays can be reached although the only way out is a proxy (HTTPS_PROXY, by CONNECT) that the
command knows nothing of: their names get addresses of this machine from which it goes there. TLS is still between the command and the relay. Needs root.
For small runs with keys made for them: no load, nothing malformed, no loop."""
import base64, os, socket, subprocess, sys, tempfile, threading, urllib.parse
NAMES = [f"{n}.relay.n0.iroh.link" for n in ("use1-1", "usw1-1", "euc1-1", "aps1-1")]
if "INSIDE" not in os.environ: os.execvpe("unshare", ["unshare", "-m", sys.executable, "-I", os.path.abspath(__file__), *sys.argv[1:]], {**os.environ, "INSIDE": "1"})
to = urllib.parse.urlparse(os.environ["HTTPS_PROXY"])
auth = "Proxy-Authorization: Basic " + base64.b64encode(f"{urllib.parse.unquote(to.username)}:{urllib.parse.unquote(to.password or '')}".encode()).decode() + "\r\n" if to.username else ""

def carry(a, b):
    try:
        while d := a.recv(65536): b.sendall(d)
        b.shutdown(socket.SHUT_WR)
    except OSError: pass

def one(a, name):
    b, head = socket.create_connection((to.hostname, to.port), 10), b""
    b.sendall(f"CONNECT {name}:443 HTTP/1.1\r\nHost: {name}:443\r\n{auth}\r\n".encode())
    while not head.endswith(b"\r\n\r\n") and (c := b.recv(1)): head += c
    if b" 200 " not in head.split(b"\r\n")[0]: print("proxy:", name, head.split(b"\r\n")[0], flush=True); a.close(); b.close(); return
    b.settimeout(None)
    threading.Thread(target=carry, args=(a, b), daemon=True).start(); carry(b, a)

def serve(l, name):
    while True: threading.Thread(target=one, args=(l.accept()[0], name), daemon=True).start()

with tempfile.NamedTemporaryFile("w") as hosts:
    hosts.write("127.0.0.1 localhost\n" + "".join(f"127.0.1.{i + 1} {n} {n}.\n" for i, n in enumerate(NAMES))); hosts.flush()
    subprocess.run(["mount", "--make-rprivate", "/"], check=True); subprocess.run(["mount", "--bind", hosts.name, "/etc/hosts"], check=True)
    for i, n in enumerate(NAMES): threading.Thread(target=serve, args=(socket.create_server((f"127.0.1.{i + 1}", 443)), n), daemon=True).start()
    r = subprocess.run(sys.argv[1:]).returncode
    subprocess.run(["umount", "/etc/hosts"])
os._exit(r)
