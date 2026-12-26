#!/usr/bin/env python3
"""The real helper programs against the app's side, on Linux.

  helpers-check.py <workspace made by workspace.sh> <new folder>

Builds vulti-native-host and vulti-mcp (blood/helpers, as they are) and helpers-app
(tests/helpers_app.blood: the app's sockets, its answers and a made-up vault, with no
window), then speaks to the helpers as a browser and an agent do. Made-up logins only.
It cannot show what needs macOS: signatures, and so a browser's own helper.
"""
import json, os, shutil, struct, subprocess, sys, tempfile, time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ws, out = Path(sys.argv[1]).resolve(), Path(sys.argv[2]).resolve()
helpers = Path(__file__).resolve().parents[1] / "helpers"
out.mkdir(parents=True)
(out / "bin").mkdir(); (out / "other").mkdir(); (out / "src").mkdir()
for p in ["relay", "mcp", "native_host"]: shutil.copytree(helpers / p, out / "src" / p)
(out / "src/workspace.blood").write_text('Workspace { members: ["relay", "mcp", "native_host"] }\n')

# A program cannot stand among tests nor use what is written in them, so that a copy of the workspace has them elsewhere.
app_ws = out / "ws"
shutil.copytree(ws, app_ws, ignore=shutil.ignore_patterns(".blood", "target"), symlinks=True)
def aside(folder, files):
    (app_ws / folder / "made_up").mkdir()
    # By number: some endings of a name make a file a test wherever it lies.
    for n, f in enumerate(sorted(files)): f.rename(app_ws / folder / "made_up" / f"part{n}.blood")
aside("app", list((app_ws / "app/tests").glob("*.blood")))
aside("shell/ui_shell", list((app_ws / "shell/ui_shell").glob("peer_tests.blood")))

def build(what, cwd, to):
    r = subprocess.run(["blood", "build", what, "--release", "-o", str(to)], cwd=cwd, capture_output=True, text=True)
    if r.returncode: sys.exit(f"{what} does not build:\n{r.stdout}{r.stderr}"[:3000])

def both():
    build("native_host.main", out / "src", out / "bin/vulti-native-host")
    build("mcp.main", out / "src", out / "bin/vulti-mcp")
with ThreadPoolExecutor(2) as e:
    for f in [e.submit(both), e.submit(build, "app.helpers_app.main", app_ws, out / "helpers-app")]: f.result()

bad = 0
def check(ok, what):
    global bad
    print(("ok    " if ok else "FAIL  ") + what)
    if not ok: bad += 1

# A socket's path has little room: a short one that leads here.
short = Path(tempfile.mkdtemp(prefix="vh")); link = short / "f"; link.symlink_to(out)
env = {**os.environ, "VULTI_BROWSER_SOCKET": str(link / "browser.sock"), "VULTI_AGENT_SOCKET": str(link / "agent.sock")}
app = subprocess.Popen([out / "helpers-app", str(out)] if len(str(out)) < 80 else [out / "helpers-app", str(link)], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True)
check(app.stdout.readline() == "ready\n", "the app's side is up")
for _ in range(200):
    if (out / "browser.sock").exists() and (out / "agent.sock").exists(): break
    time.sleep(0.01)
mode = lambda p: oct(os.stat(p).st_mode & 0o777)
check(mode(out / "browser.sock") == "0o600" and mode(out / "agent.sock") == "0o600", "the sockets are this account's alone")

class Host:
    def __init__(self, exe=out / "bin/vulti-native-host"):
        self.p = subprocess.Popen([exe], stdin=subprocess.PIPE, stdout=subprocess.PIPE, env=env)
    def ask(self, m):
        b = m if isinstance(m, bytes) else json.dumps(m).encode()
        self.p.stdin.write(struct.pack("<I", len(b)) + b); self.p.stdin.flush()
        n = struct.unpack("<I", self.p.stdout.read(4))[0]
        return json.loads(self.p.stdout.read(n))
    def end(self): self.p.stdin.close(); self.p.wait(5); self.p.stdout.close()

h = Host()
check(h.ask({"type": "status"}) == {"ok": True, "locked": False}, "status through the native host")
c = h.ask({"type": "query", "host": "bank.com"})["credentials"]
check([x["username"] for x in c] == ["ada", "bob"] and c[0]["password"] == "Test-1!amber lamp", "a site's logins")
check(h.ask({"type": "query", "host": "none.example"}) == {"ok": True, "credentials": []}, "a site with none")
check(h.ask({"type": "save", "host": "new.example", "username": "neo", "password": "made up 1"}) == {"ok": True, "locked": False}, "a login is saved")
check([x["username"] for x in h.ask({"type": "query", "host": "new.example"})["credentials"]] == ["neo"], "and found again, from the store that was written after it")
check(h.ask({"type": "nope"})["error"] == "unrecognised request" and h.ask(b"{")["error"] == "unrecognised request", "what is no request")
check(h.ask({"type": "agent-sites", "hosts": ["www.bbc.co.uk", "a_b.com"]}) == {"ok": True, "sites": ["bbc.co.uk", None]}, "the sites of hosts")
check(h.ask({"type": "agent-fill", "host": "bank.com"}) == {"ok": True, "fill": None}, "no agent's fill to a helper that no browser started")
two = Host(); check(two.ask({"type": "status"})["ok"], "a second helper beside the first"); two.end()
check(h.ask({"type": "status"})["ok"], "the first one goes on")

# The same program at another path is a stranger: its messages reach nobody.
shutil.copy(out / "bin/vulti-native-host", out / "other/vulti-native-host")
s = Host(out / "other/vulti-native-host"); r = s.ask({"type": "query", "host": "bank.com"}); s.end()
check(r.get("ok") is False and "credentials" not in r, f"a copy of the helper elsewhere gets nothing ({r.get('error')})")
# Any other program, straight to the socket.
import socket
k = socket.socket(socket.AF_UNIX); k.connect(str(link / "browser.sock")); k.settimeout(5)
try: k.sendall(struct.pack("<I", 17) + b'{"type":"status"}'); got = k.recv(100)
except OSError: got = b""
check(got == b"", "a script on the socket gets nothing"); k.close()
k = socket.socket(socket.AF_UNIX); k.connect(str(link / "agent.sock")); k.settimeout(5)
try: k.sendall(struct.pack("<I", 2) + b"{}"); got = k.recv(100)
except OSError: got = b""
check(got == b"", "nor on the agent's"); k.close()

class Agent:
    def __init__(self, exe=out / "bin/vulti-mcp"):
        self.p = subprocess.Popen([exe], stdin=subprocess.PIPE, stdout=subprocess.PIPE, env=env, text=True); self.n = 0
    def ask(self, method, params=None):
        self.n += 1
        self.p.stdin.write(json.dumps({"jsonrpc": "2.0", "id": self.n, "method": method, **({"params": params} if params else {})}) + "\n"); self.p.stdin.flush()
        r = json.loads(self.p.stdout.readline()); assert r["id"] == self.n; return r
    def tool(self, name, **args):
        r = self.ask("tools/call", {"name": "vulti_" + name, "arguments": args}); heard.append(json.dumps(r)); r = r["result"]
        return r["content"][0]["text"], r["isError"], r.get("structuredContent")

heard = []
a = Agent()
check(a.ask("initialize", {"protocolVersion": "2025-06-18"})["result"]["serverInfo"]["name"] == "vulti", "an agent begins, through vulti-mcp")
check(len(a.ask("tools/list")["result"]["tools"]) == 20, "20 tools")
check(a.tool("list_logins")[1], "nothing before the person has said yes")
t0 = time.time(); text, err, got = a.tool("request_access", reason="a test")
ids = [l["login_id"] for l in got["logins"]] if got else []
check(not err and len(ids) == 1 and got["logins"][0]["username"] == "ada", f"access to the one login that was ticked, after {time.time() - t0:.1f} s")
check(time.time() - t0 > 0.9, "Allow did nothing in the first moment")
_, err, got = a.tool("start_rotation", login_id=ids[0]); check(not err and got["state"] == "started", "a new password is made and held")
check(a.tool("commit_rotation", rotation_id=got["rotation_id"])[1], "not kept before a form had it")
check(not a.tool("abort_rotation", rotation_id=got["rotation_id"])[1], "and dropped")
check(not any("amber" in x or "other pass" in x for x in heard), "no answer to the agent had a password in it")
shutil.copy(out / "bin/vulti-mcp", out / "other/vulti-mcp")
b = subprocess.run([out / "other/vulti-mcp"], input='{"jsonrpc":"2.0","id":1,"method":"tools/list"}\n', capture_output=True, text=True, env=env, timeout=60)
check("vulti_request_access" not in b.stdout, "a copy of vulti-mcp elsewhere gets nothing")

# The SSH agent, as ssh speaks to it: any program of this account may, and gets a signature of what is SSH.
def text(b): return struct.pack(">I", len(b)) + b
def cut(b):
    n = struct.unpack(">I", b[:4])[0]; return b[4:4 + n], b[4 + n:]
class Ssh:
    def __init__(self):
        self.k = socket.socket(socket.AF_UNIX); self.k.connect(str(link / "ssh.sock")); self.k.settimeout(10)
    def ask(self, body):
        self.k.sendall(text(body)); n = struct.unpack(">I", self.all(4))[0]; return self.all(n)
    def all(self, n):
        b = b""
        while len(b) < n:
            x = self.k.recv(n - len(b)); assert x, "closed"; b += x
        return b
for _ in range(200):
    if (out / "ssh.sock").exists(): break
    time.sleep(0.01)
check(mode(out / "ssh.sock") == "0o600", "the SSH agent's socket is this account's alone")
g = Ssh(); r = g.ask(b"\x0b"); kind, count = r[0], struct.unpack(">I", r[1:5])[0]; key, rest = cut(r[5:]); name, _ = cut(rest)
check(kind == 12 and count == 1 and cut(key)[0] == b"ecdsa-sha2-nistp256" and name == b"Mac", "its one key is listed")
data = text(os.urandom(32)) + b"\x32" + text(b"git") + text(b"ssh-connection") + text(b"publickey") + b"\x01" + text(b"ecdsa-sha2-nistp256") + text(key)
r = g.ask(b"\x0d" + text(key) + text(data) + bytes(4)); kind, sig = cut(cut(r[1:])[0]); R, rest = cut(cut(sig)[0]); s_, _ = cut(rest)
point = key[-65:]
(out / "key.der").write_bytes(bytes.fromhex("3059301306072a8648ce3d020106082a8648ce3d030107034200") + point)
der = b"\x02" + bytes([len(R)]) + R + b"\x02" + bytes([len(s_)]) + s_; (out / "sig").write_bytes(b"\x30" + bytes([len(der)]) + der); (out / "data").write_bytes(data)
v = subprocess.run(["openssl", "dgst", "-sha256", "-verify", out / "key.der", "-keyform", "DER", "-signature", out / "sig", out / "data"], capture_output=True, text=True)
check(r[0] == 14 and v.returncode == 0, "a sign-in is signed, and OpenSSL says so")
check(g.ask(b"\x0d" + text(key) + text(b"rm -rf /") + bytes(4)) == b"\x05", "what is no SSH request is not")
check(g.ask(b"\x11" + os.urandom(400)) == b"\x05", "a key that ssh-add sends is refused")
g.k.close()
a.p.stdin.close(); a.p.wait(5); h.end()
app.stdin.close(); check(app.wait(20) == 0, "the app's side ends in order")
check(not (out / "browser.sock").exists() and not (out / "agent.sock").exists() and not (out / "ssh.sock").exists(), "and takes its sockets with it")
shutil.rmtree(short)
print("all well" if not bad else f"{bad} wrong")
sys.exit(bad > 0)
