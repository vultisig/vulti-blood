# The rig's desk, on the first of the rented machines (README.md). It runs what a known key has signed, there or by ssh on the others.
# Nothing secret is kept on these machines and nothing of a person's: test keys and test vaults only.
import base64, hashlib, http.server, json, os, re, secrets, subprocess, tempfile, threading, time

HOME = "/srv/rig"; SIGNERS = HOME + "/signers"; seen = {}; lock = threading.Lock()

def signed(h, what):
    who, sig = h.get("X-Who", ""), h.get("X-Sig", "")
    key = f"{SIGNERS}/{who}.pem"
    if not re.fullmatch(r"[a-z0-9-]{1,20}", who) or len(sig) > 200 or not os.path.exists(key): return False
    with tempfile.NamedTemporaryFile() as f, tempfile.NamedTemporaryFile() as w:
        try: f.write(base64.b64decode(sig, validate=True)); f.flush(); w.write(what); w.flush()
        except ValueError: return False
        return subprocess.run(["openssl", "pkeyutl", "-verify", "-pubin", "-inkey", key, "-rawin", "-in", w.name, "-sigfile", f.name], capture_output=True).returncode == 0

def fresh(at, once):
    now = time.time()
    with lock:
        for k in [k for k, t in seen.items() if t < now - 600]: del seen[k]
        if not isinstance(once, str) or abs(now - at) > 120 or once in seen: return False
        seen[once] = now
    return True

def work(job, j):
    d = f"{HOME}/jobs/{job}"; on = j["on"]
    line = ["bash", "-c", j["run"]] if on == "c" else ["ssh", "-o", "BatchMode=yes", "-o", "ConnectTimeout=10", on, j["run"]]
    with open(d + "/out", "wb") as f:
        try: rc = subprocess.run(["timeout", "-k", "5", str(int(j.get("limit", 600)))] + line, stdout=f, stderr=subprocess.STDOUT, stdin=subprocess.DEVNULL).returncode
        except Exception as e: f.write(str(e).encode()); rc = 255
    open(d + "/rc", "w").write(str(rc))

class Desk(http.server.BaseHTTPRequestHandler):
    def say(self, code, body=b"", rc=None):
        self.send_response(code); self.send_header("Content-Length", str(len(body)))
        if rc is not None: self.send_header("X-Rc", rc)
        self.end_headers(); self.wfile.write(body)
    def log_message(self, *a): pass
    def do_GET(self):
        m = re.fullmatch(r"/job/([0-9a-f]{32})\?from=(\d{1,12})", self.path)
        if self.path == "/": return self.say(200, b"rig\n")
        if not m or not os.path.isdir(f"{HOME}/jobs/{m[1]}"): return self.say(404)
        d = f"{HOME}/jobs/{m[1]}"; rc = open(d + "/rc").read() if os.path.exists(d + "/rc") else "none"
        body = b""
        if os.path.exists(d + "/out"):
            with open(d + "/out", "rb") as f: f.seek(int(m[2])); body = f.read(8 << 20)
        self.say(200, body, rc)
    def do_POST(self):
        n = int(self.headers.get("Content-Length", 0))
        if n > 1 << 20: return self.say(413)
        body = self.rfile.read(n)
        if not signed(self.headers, body): return self.say(403)
        j = json.loads(body)
        if not fresh(j["at"], j["once"]) or j["on"] not in ("a", "b", "c", "d", "e", "f"): return self.say(409)
        job = secrets.token_hex(16); os.makedirs(f"{HOME}/jobs/{job}")
        threading.Thread(target=work, args=(job, j), daemon=True).start()
        self.say(200, job.encode())
    def do_PUT(self):
        m = re.fullmatch(r"/file/([0-9a-f]{64})", self.path); n = int(self.headers.get("Content-Length", 0)); at = self.headers.get("X-At", "0"); once = self.headers.get("X-Once", "")
        if not m or n > 200 << 20 or not at.isdigit(): return self.say(400)
        if not signed(self.headers, f"file {m[1]} {at} {once}".encode()) or not fresh(int(at), once): return self.say(403)
        h = hashlib.sha256(); t = f"{HOME}/files/.{secrets.token_hex(8)}"
        with open(t, "wb") as f:
            while n > 0:
                b = self.rfile.read(min(n, 1 << 20))
                if not b: break
                n -= len(b); h.update(b); f.write(b)
        if n or h.hexdigest() != m[1]: os.unlink(t); return self.say(400)
        os.chmod(t, 0o755); os.rename(t, f"{HOME}/files/{m[1]}"); self.say(200, b"kept\n")

for d in ("jobs", "files", "signers"): os.makedirs(f"{HOME}/{d}", exist_ok=True)
http.server.ThreadingHTTPServer(("127.0.0.1", 8000), Desk).serve_forever()
