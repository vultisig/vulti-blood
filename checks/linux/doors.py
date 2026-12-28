"""The helpers' sockets of the running Linux app: who may come in. INSTALLED: the folder with bin/ (vulti-blood, vulti-native-host, vulti-mcp) and share/.
  /usr/bin/python3.12 doors.py INSTALLED"""
import json, os, shutil, socket, struct, subprocess as sp, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from desk import Desk
bad = 0; B = os.path.abspath(sys.argv[1]) + "/bin/"
def ok(name, good, saw=""):
    global bad
    bad += not good; print(("PASS " if good else "FAIL ") + name + ("" if good else f": {saw!r}"), flush=True)
def frame(o): b = json.dumps(o).encode(); return struct.pack("=I", len(b)) + b
def answer(b):
    if len(b) < 4: return None
    n = struct.unpack("=I", b[:4])[0]; return json.loads(b[4:4 + n])
d = Desk("x11")
try:
    a = d.app(B + "vulti-blood"); S = d.T + "/vulti-blood/"
    d.wait(lambda: os.path.exists(S + "agent.sock"), "the sockets"); st = lambda p: oct(os.stat(p).st_mode & 0o777)
    ok("the folder is this account's alone, the sockets too", (st(S), st(S + "browser.sock"), st(S + "agent.sock")) == ("0o700", "0o600", "0o600"), (st(S), st(S + "browser.sock"), st(S + "agent.sock")))
    def helper(exe, o, **k): return sp.run([exe], input=frame(o), env=d.env, capture_output=True, timeout=15, **k)
    r = helper(B + "vulti-native-host", {"type": "status"}); ok("the helper is heard", (answer(r.stdout) or {}).get("ok") is True, (r.stdout, r.stderr)); print("     ", answer(r.stdout))
    # The same bytes from another file, and from a program that merely connects.
    shutil.copy(B + "vulti-native-host", d.T + "/copy"); r = helper(d.T + "/copy", {"type": "status"}); ok("a copy of the helper elsewhere is not", not (answer(r.stdout) or {}).get("ok"), r.stdout)
    def stranger(p):
        s = socket.socket(socket.AF_UNIX); s.settimeout(3); s.connect(p)
        try: s.sendall(frame({"type": "status"})); return s.recv(100)
        except OSError: return b""
    ok("a program that merely connects is closed unread", stranger(S + "browser.sock") == b"" and stranger(S + "agent.sock") == b"")
    # The browser's helper at the agent's door.
    r = helper(B + "vulti-mcp", {"type": "status"}); ok("the app lives on after all that", a.poll() is None)
    if os.getuid() == 0:   # another account, when there is one to be
        r = sp.run(["setpriv", "--reuid=65534", "--clear-groups", B + "vulti-native-host"], input=frame({"type": "status"}), env=d.env, capture_output=True, timeout=30); ok("another account is not heard", not (answer(r.stdout) or {}).get("ok"), r.stdout)
    # An agent's fill: a browser of root's alone. Here a shell named chrome starts the helper.
    fill = {"type": "agent-fill", "host": "a.example"}
    r = helper(B + "vulti-native-host", fill); ok("no fill where no browser started it", answer(r.stdout) == {"ok": True, "fill": None} or not (answer(r.stdout) or {}).get("fill"), r.stdout); print("     ", answer(r.stdout))
    # A second app over the first one's sockets.
    b = d.app(B + "vulti-blood"); time.sleep(3); r = helper(B + "vulti-native-host", {"type": "status"}); ok("a second start takes nothing from the first", (answer(r.stdout) or {}).get("ok") is True, r.stdout); print("      the second:", b.poll())
    if b.poll() is None: b.terminate(); b.wait()
    # Nobody runs: a browser's question starts the app that stands beside the helper; an agent's fill does not.
    a.terminate(); a.wait(10); r = helper(B + "vulti-native-host", fill); runs = lambda: sp.run(["pgrep", "-f", "-x", B + "vulti-blood"], capture_output=True, text=True).stdout.split()
    ok("an agent's fill starts nothing", not runs(), runs()); t = time.time(); r = sp.run([B + "vulti-native-host"], input=frame({"type": "status"}), env=d.env, capture_output=True, timeout=30); ok("a browser's question starts the app and is answered", (answer(r.stdout) or {}).get("ok") is True and len(runs()) == 1, (r.stdout, r.stderr, runs())); print(f"      after {time.time() - t:.1f} s")
    if runs():
        n = int(runs()[0]); d.started = n; ok("in a session of its own, with nothing of the browser's", os.getsid(n) != os.getsid(0) and os.readlink(f"/proc/{n}/fd/0") == "/dev/null", (os.getsid(n), os.readlink(f"/proc/{n}/fd/0"))); os.kill(n, 15)
except Exception as e: ok("ran to its end", False, repr(e)); print(open(d.T + "/err").read()[-800:])
finally: d.close()
sys.exit(bad > 0)
