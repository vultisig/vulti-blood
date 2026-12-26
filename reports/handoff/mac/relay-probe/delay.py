"""delay.py RELAY_DIR MS: a proxy before the relay on this Mac, MS each way, and maps for both libraries; writes RELAY_DIR/{go,blood}.durl"""
import sys, json, socket, threading, time, collections, http.server, os
d, ms = sys.argv[1], float(sys.argv[2]) / 1000
g = {k: json.load(open(f"{d}/{k}.json")) for k in ("go", "blood")}; port = g["go"]["Nodes"][0]["DERPPort"]
T = open(os.environ['TRACE'], 'a') if os.environ.get('TRACE') else None
def carry(a, b, tag=''):
    n = 0
    q = collections.deque(); m = threading.Condition()
    def out():
        while True:
            with m:
                while not q: m.wait()
                at, x = q.popleft()
            time.sleep(max(0, at - time.monotonic()))
            try: b.sendall(x) if x else b.shutdown(socket.SHUT_WR)
            except OSError: return
            if not x: return
    threading.Thread(target=out, daemon=True).start()
    while True:
        try: x = a.recv(65536)
        except OSError: x = b""
        n += len(x)
        if T and x: T.write(f'{time.time()*1000:.0f}\t{tag}\t{len(x)}\n'); T.flush()
        with m: q.append((time.monotonic() + ms, x)); m.notify()
        if not x: return
def run(l):
    k = 0
    while True:
        a, _ = l.accept(); k += 1; b = socket.create_connection(("127.0.0.1", port))
        for s in (a, b): s.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
        for x, y, w in ((a, b, '>'), (b, a, '<')): threading.Thread(target=carry, args=(x, y, f'#{k}{w}'), daemon=True).start()
l = socket.create_server(("127.0.0.1", 0), backlog=16); threading.Thread(target=run, args=(l,), daemon=True).start()
maps = {}
for k, r in g.items(): r["Nodes"][0]["DERPPort"] = l.getsockname()[1]; r["Nodes"][0]["STUNPort"] = -1; maps["/" + k] = json.dumps({"Regions": {"1": r}}).encode()
class H(http.server.BaseHTTPRequestHandler):
    def do_GET(s): b = maps[s.path]; s.send_response(200); s.send_header("Content-Length", str(len(b))); s.end_headers(); s.wfile.write(b)
    def log_message(s, *a): pass
h = http.server.ThreadingHTTPServer(("127.0.0.1", 0), H)
for k in g: open(f"{d}/{k}.durl.tmp", "w").write(f"http://127.0.0.1:{h.server_port}/{k}"); os.rename(f"{d}/{k}.durl.tmp", f"{d}/{k}.durl")
h.serve_forever()
