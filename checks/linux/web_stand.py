"""Stands for the web in the app's own empty network: https on 127.0.0.1:443, for the names the app asks. DIR has mode, and gets asked.log.
  web_stand.py DIR      DIR: good.pem, other.pem (a CA nobody trusts), name.pem (another name), old.pem (over), ranges/PREFIX, help.json"""
import http.server, os, socket, socketserver, ssl, sys, time
D = sys.argv[1]; BIG = b"0" * 35 + b":1\r\n"; WAY = float(os.environ.get("STAND_WAY", "0"))      # there and back over a net that is not here, in seconds
def mode(): return open(D + "/mode").read().strip()
def pad(n): return b"".join(b"%035X:0\r\n" % (i * 7 + 1) for i in range(n))
class One(http.server.BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    def log_message(s, *a): pass
    def do_GET(s):
        m = mode(); open(D + "/asked.log", "a").write(f"{s.headers['Host']} {s.path} padding={s.headers['Add-Padding']} agent={s.headers['User-Agent']} rest={sorted(k for k in s.headers if k not in ('Host', 'Add-Padding', 'User-Agent', 'Connection'))}\n")
        open(D + "/asked.time", "a").write(f"{time.time()}\n"); time.sleep(WAY); s.close_connection = m != "keep"
        if m == "hang": time.sleep(100)
        if m == "busy": s.send_response(503); s.send_header("Content-Length", "0"); s.end_headers(); return
        if m == "away": s.send_response(302); s.send_header("Location", "https://api.pwnedpasswords.com/elsewhere"); s.send_header("Content-Length", "0"); s.end_headers(); return
        if s.path == "/help.json": b = open(D + "/help.json", "rb").read()
        else:
            p = f"{D}/ranges/{os.path.basename(s.path)}"; b = (open(p, "rb").read() if os.path.exists(p) else b"") + pad(900)
        if m == "long": b = BIG * 40000
        s.send_response(200); s.send_header("Content-Type", "text/plain")
        if m == "cut": s.send_header("Content-Length", str(len(b))); s.end_headers(); s.wfile.write(b[:-100]); return
        if m == "chunks": 
            s.send_header("Transfer-Encoding", "chunked"); s.end_headers()
            for i in range(0, len(b), 1000): c = b[i:i + 1000]; s.wfile.write(b"%x\r\n%s\r\n" % (len(c), c))
            s.wfile.write(b"0\r\n\r\n"); return
        s.send_header("Content-Length", str(len(b))); s.end_headers(); s.wfile.write(b)
class Many(socketserver.ThreadingMixIn, http.server.HTTPServer):
    daemon_threads = True; request_queue_size = 64
    def finish_request(s, sock, at):
        m = mode(); c = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER); c.load_cert_chain(D + "/" + {"other": "other", "name": "name", "old": "old"}.get(m, "good") + ".pem")
        if m == "tls12": c.maximum_version = ssl.TLSVersion.TLSv1_2
        open(D + "/came.log", "a").write(m + "\n"); sock.settimeout(110); sock.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1); time.sleep(2 * WAY)      # TCP's and TLS's own
        t = c.wrap_socket(sock, server_side=True); One(t, at, s)
        try: t.unwrap()
        except OSError: pass
    def handle_error(s, *a): pass
Many(("127.0.0.1", 443), One).serve_forever()
