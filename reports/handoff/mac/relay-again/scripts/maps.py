"""maps.py RELAY_DIR: the map of the relay on this Mac over https (its own test root is added to root.pem) and http; writes RELAY_DIR/{s,h}.murl"""
import http.server, json, ssl, sys, threading, os
d = sys.argv[1]; c = "MAC3/e15/ca/"
b = {"/" + k: json.dumps({"Regions": {"1": json.load(open(f"{d}/{k}.json"))}}).encode() for k in ("go", "blood")}
class H(http.server.BaseHTTPRequestHandler):
    def do_GET(s): x = b[s.path]; s.send_response(200); s.send_header("Content-Length", str(len(x))); s.end_headers(); s.wfile.write(x); print("map asked for", flush=True)
    def log_message(s, *a): pass
h = http.server.ThreadingHTTPServer(("127.0.0.1", 0), H); t = http.server.ThreadingHTTPServer(("127.0.0.1", 0), H)
x = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER); x.load_cert_chain(c + "s.pem", c + "s.key"); t.socket = x.wrap_socket(t.socket, server_side=True)
threading.Thread(target=h.serve_forever, daemon=True).start()
open(f"{d}/both.pem", "w").write(open(f"{d}/root.pem").read() + open(c + "ca.pem").read())
open(f"{d}/h.murl", "w").write(f"http://127.0.0.1:{h.server_port}/go"); open(f"{d}/s.murl", "w").write(f"https://127.0.0.1:{t.server_port}/blood")
t.serve_forever()
