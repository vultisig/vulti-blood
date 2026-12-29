"""web.py CERT.pem PORT [plain]      https (or plain http) on this machine alone, for web.sh: whole replies, long ones, cut ones, redirects, and what was asked."""
import http.server, ssl, sys, time
port = int(sys.argv[2]); seen = open(sys.argv[1] + ".%d.log" % port, "a", buffering=1)
class H(http.server.BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    def log_message(self, *a): pass
    def do_GET(self):
        p = self.path; seen.write("%s %s\n" % (p, "; ".join(sorted("%s=%s" % (k.lower(), v) for k, v in self.headers.items() if k.lower() not in ("host", "connection")))))
        def say(code, body=b"", length=None, **more):
            self.send_response(code)
            for k, v in more.items(): self.send_header(k.replace("_", "-"), v)
            if length != -1: self.send_header("Content-Length", str(len(body) if length is None else length))
            else: self.send_header("Connection", "close"); self.close_connection = True
            self.end_headers(); self.wfile.write(body)
        if p.startswith("/ok"): say(200, b"hello", Set_Cookie="a=b; Path=/")
        elif p == "/long": say(200, b"x" * 1001)
        elif p == "/just": say(200, b"x" * 1000)
        elif p == "/long-unsaid": say(200, b"x" * 200000, -1)
        elif p == "/unsaid": say(200, b"unsaid", -1)
        elif p == "/cut": say(200, b"only this", 100); self.close_connection = True
        elif p == "/gone": say(404, b"no")
        elif p == "/password": say(401, b"who", WWW_Authenticate='Basic realm="x"')
        elif p == "/moved": say(302, b"", Location="/ok?moved")
        elif p == "/down": say(302, b"", Location="http://localhost:%d/ok?plain" % (port + 2))
        elif p == "/round": say(302, b"", Location="/round")
        elif p == "/still": time.sleep(40)
        else: say(200, b"")
s = http.server.ThreadingHTTPServer(("127.0.0.1", port), H)
if len(sys.argv) < 4: c = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER); c.load_cert_chain(sys.argv[1]); s.socket = c.wrap_socket(s.socket, server_side=True)
# Signal readiness only after binding and any optional socket wrapping.
open(seen.name + ".ready", "x").close()
s.serve_forever()
