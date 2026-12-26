#!/usr/bin/env python3
"""The one way out for public.sh. `outer HOST SOCKET`, outside the namespace, joins a unix socket to HOST:443 through the HTTPS proxy in
HTTPS_PROXY (or straight, without one); `inner SOCKET PORT_FILE`, inside, joins a port on 127.0.0.1 to that socket. TLS passes unread."""
import base64, os, socket, sys, threading, urllib.parse

def pump(a, b):
    try:
        while (d := a.recv(65536)): b.sendall(d)
    except OSError: pass
    for s in (a, b):
        try: s.shutdown(socket.SHUT_RDWR)
        except OSError: pass

def out(host):
    proxy = os.environ.get("HTTPS_PROXY")
    if not proxy: return socket.create_connection((host, 443), 10)
    p = urllib.parse.urlparse(proxy)
    s = socket.create_connection((p.hostname, p.port), 10)
    auth = ""
    if p.username: auth = "Proxy-Authorization: Basic " + base64.b64encode(f"{urllib.parse.unquote(p.username)}:{urllib.parse.unquote(p.password or '')}".encode()).decode() + "\r\n"
    s.sendall(f"CONNECT {host}:443 HTTP/1.1\r\nHost: {host}:443\r\n{auth}\r\n".encode())
    head = b""
    while not head.endswith(b"\r\n\r\n"):
        c = s.recv(1)
        if not c: raise OSError("the proxy closed")
        head += c
    if b" 200 " not in head.split(b"\r\n")[0] + b" ": raise OSError("the proxy refused")
    s.settimeout(None)
    return s

def unix(path):
    s = socket.socket(socket.AF_UNIX); s.connect(path); return s

if sys.argv[1] == "outer":
    l = socket.socket(socket.AF_UNIX); l.bind(sys.argv[3]); l.listen(); way = lambda: out(sys.argv[2])
else:
    l = socket.create_server(("127.0.0.1", 0)); way = lambda: unix(sys.argv[2])
    open(sys.argv[3] + ".new", "w").write(str(l.getsockname()[1])); os.rename(sys.argv[3] + ".new", sys.argv[3])
while True:
    a, _ = l.accept()
    try: b = way()
    except OSError as e:
        print("bridge:", e, file=sys.stderr); a.close(); continue
    for x, y in ((a, b), (b, a)): threading.Thread(target=pump, args=(x, y), daemon=True).start()
