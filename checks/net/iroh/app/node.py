"""Nodes to try against each other: `Blood` is iroh-check (main.blood), `Released` the released app's library (released.sh)."""
import ctypes, os, subprocess, threading, time

def pattern(n, seed, at=0):
    return bytes((i * 31 + (i >> 8) * 7 + (i >> 16) + seed) & 255 for i in range(at, at + n))

class Blood:
    program = None
    def __init__(self, relays, ca="", key="new", cwd=None, **env):
        self.p = subprocess.Popen([Blood.program, ",".join(relays), ca], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True, cwd=cwd, env={**os.environ, **env})
        self.lock, self.answers, self.n = threading.Condition(), {}, 0
        threading.Thread(target=self.listen, daemon=True).start()
        self.node = self("start " + key)
    def listen(self):
        for line in self.p.stdout:
            tag, _, rest = line.rstrip("\n").partition(" ")
            with self.lock: self.answers[tag] = rest; self.lock.notify_all()
        with self.lock: self.answers["over"] = True; self.lock.notify_all()
    def send(self, line):
        with self.lock: self.n += 1; tag = str(self.n)
        self.p.stdin.write(f"{tag} {line}\n"); self.p.stdin.flush()
        return tag
    def wait(self, tag, limit=40):
        with self.lock:
            self.lock.wait_for(lambda: tag in self.answers or "over" in self.answers, limit)
            return self.answers.get(tag, "NO ANSWER")
    def __call__(self, line, limit=40): return self.wait(self.send(line), limit)
    def address(self, ms=5000, but=""): return self(f"address {self.node} {ms} {but}").split(" ")[0]
    def dial(self, address, kind=0, ms=10000, stop=None):
        stop = stop or self("stopper")
        return int(self(f"dial {self.node} {address} {kind} {ms} {stop}").split(" ")[0])
    def accept(self, kind=0): return int(self(f"accept {self.node} {kind}", 12).split(" ")[0].replace("NO", "0"))
    def write(self, c, n, seed, chunk=60000): return self(f"write {c} {n} {seed} {chunk}").startswith("written")
    def read(self, c, n, seed): return self(f"read {c} {n} {seed}")
    def eof(self, c): return self(f"eof {c}").split(" ")[0]
    def finish(self, c): self(f"finish {c}")
    def end(self, c): self(f"end {c}")
    def changed(self): self(f"changed {self.node}")
    def direct(self, c): return self(f"direct {c}") == "true"
    def close(self):
        """How long it took, and how it ended."""
        t = time.time(); self.p.stdin.close(); code = self.p.wait(30)
        return time.time() - t, code

class Released:
    lib = None
    def __init__(self, relays, ca="", key=None, relay_only=False):
        os.environ["VN_RELAYS"] = ",".join(relays)
        os.environ.pop("VN_CA", None)
        if ca: os.environ["VN_CA"] = ca
        L = self.L = ctypes.CDLL(Released.lib)
        P, I = ctypes.c_void_p, ctypes.c_uint32
        for f, r, a in (("vn_node_start", P, [ctypes.c_char_p, ctypes.c_bool]), ("vn_node_address", P, [P, I]), ("vn_node_dial", P, [P, ctypes.c_char_p, ctypes.c_uint8, I, P]),
                        ("vn_node_accept", P, [P, ctypes.c_uint8, I]), ("vn_node_network_changed", None, [P]), ("vn_node_close", None, [P]), ("vn_node_free", None, [P]),
                        ("vn_conn_read", ctypes.c_ssize_t, [P, P, ctypes.c_size_t, I]), ("vn_conn_write", ctypes.c_bool, [P, ctypes.c_char_p, ctypes.c_size_t]),
                        ("vn_conn_close_write", None, [P]), ("vn_conn_close", None, [P]), ("vn_conn_is_direct", ctypes.c_bool, [P]), ("vn_last_error", P, []), ("vn_string_free", None, [P])):
            x = getattr(L, f); x.restype, x.argtypes = r, a
        self.node = L.vn_node_start(key or os.urandom(32), relay_only)
        assert self.node
    def text(self, p):
        if not p: return ""
        s = ctypes.string_at(p).decode(); self.L.vn_string_free(p); return s
    def address(self, ms=5000, but=""):
        end = time.time() + ms / 1000
        while True:
            a = self.text(self.L.vn_node_address(self.node, max(1, int((end - time.time()) * 1000))))
            if a and a != but or time.time() >= end: return a
            time.sleep(0.01)
    def dial(self, address, kind=0, ms=10000, stop=None):
        c = self.L.vn_node_dial(self.node, address.encode(), kind, ms, stop)
        self.why = "" if c else self.text(self.L.vn_last_error())
        return c or 0
    def accept(self, kind=0, ms=12000): return self.L.vn_node_accept(self.node, kind, ms) or 0
    def write(self, c, n, seed, chunk=60000):
        d = pattern(n, seed)
        return all(self.L.vn_conn_write(c, d[i:i + chunk], len(d[i:i + chunk])) for i in range(0, n, chunk))
    def read(self, c, n, seed):
        b, got = ctypes.create_string_buffer(65536), bytearray()
        while len(got) < n:
            r = self.L.vn_conn_read(c, b, min(65536, n - len(got)), 30000)
            if r <= 0: return f"{ {0: 'ended', -1: 'broken', -2: 'silent'}[r]} after {len(got)}"
            got += b.raw[:r]
        return "right" if got == pattern(n, seed) else "WRONG"
    def eof(self, c):
        b = ctypes.create_string_buffer(1)
        return {0: "end", -1: "broken", -2: "silent", 1: "1 more"}[self.L.vn_conn_read(c, b, 1, 30000)]
    def finish(self, c): self.L.vn_conn_close_write(c)
    def end(self, c): self.L.vn_conn_close(c)
    def changed(self): self.L.vn_node_network_changed(self.node)
    def direct(self, c): return self.L.vn_conn_is_direct(c)
    def close(self):
        t = time.time(); self.L.vn_node_close(self.node)
        return time.time() - t, 0

class Relay:
    """The real iroh-relay. By HTTPS on `port` with `certs` (relay/certs.sh's folder). `also`: another URL that logins may be for. `rate`: the bytes a second that it takes of each client."""
    program = None
    def __init__(self, port, certs="", delay=0, also="", rate=0):
        self.port, self.url, self.p = port, f"https://localhost:{port}/" if certs else f"http://127.0.0.1:{port}/", None
        self.file = f"relay{port}.toml"
        with open(self.file, "w") as f:
            f.write(f'enable_relay = true\nhttp_bind_addr = "127.0.0.1:{port + 2000 if certs else port}"\nenable_metrics = false\nenable_quic_addr_discovery = false\nrelay_urls = ["{self.url}"{also and f', "{also}"'}]\n')
            if rate: f.write(f'[limits.client.rx]\nbytes_per_second = {rate}\nmax_burst_bytes = 65536\n')
            if certs: f.write(f'[tls]\nhttps_bind_addr = "127.0.0.1:{port}"\nhostname = "localhost"\ncert_mode = "Manual"\nmanual_cert_path = "{certs}/good.pem"\nmanual_key_path = "{certs}/good.key"\nprod_tls = false\n')
        self.args = [Relay.program, *([] if certs else ["--dev"]), "--config-path", self.file]
        self.up()
    def up(self):
        self.p = subprocess.Popen(self.args, stdout=open(f"relay{self.port}.log", "ab"), stderr=subprocess.STDOUT)
    def down(self): self.p.kill(); self.p.wait()
