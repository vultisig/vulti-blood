"""One app for an account: a second start hands its otpauth: link over, brings the first one's window forward, and ends.   /usr/bin/python3.12 once.py INSTALLED"""
import os, socket, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from desk import Desk
bad = 0; app = os.path.abspath(sys.argv[1]) + "/bin/vulti-blood"; LINK = "otpauth://totp/Amber:ada?secret=JBSWY3DPEHPK3PXP&issuer=Amber"
def ok(name, good, saw=""):
    global bad
    bad += not good; print(("PASS " if good else "FAIL ") + name + ("" if good else f": {saw!r}"), flush=True)
d = Desk("x11")
try:
    d.reader(); a = d.app(app); d.tap("Continue"); d.there("Add vault"); S = d.T + "/vulti-blood/app.sock"
    front = lambda: d.run("xdotool", "getactivewindow", "getwindowname").stdout.strip()
    d.start("xterm", "-T", "over it", "-geometry", "160x60+0+0"); d.wait(lambda: front() == "over it", "another window in front")
    t = time.time(); b = d.app(app); r = b.wait(10); took = time.time() - t; ok("the second start ends by itself, well", r == 0, r); print(f"      after {took:.2f} s")
    d.wait(lambda: front() == "Vulti", "it") if front() != "Vulti" else None; ok("the first one's window is in front", front() == "Vulti", front()); ok("the first one runs on", a.poll() is None)
    b = d.app(app, LINK); ok("a second start with a link ends well", b.wait(10) == 0); n = d.there("Unlock to finish adding the code.", t=6); ok("the first one has the link", bool(n), [x["name"] for x in d.tree()])
    b = d.app(app, "otpauth://nonsense"); b.wait(10); n = d.there("That link isn't a one-time-code setup link.", t=4) or d.there("Add vault", t=1); ok("a link that is none harms nothing", a.poll() is None and bool(n))
    # What is no start of the app: other words are not links, and one who says nothing holds nobody up for good.
    s = socket.socket(socket.AF_UNIX); s.connect(S); s.sendall(b"https://evil.example\n\n"); s.settimeout(3); ok("words that are no link are only a second start", s.recv(10) == b"ok\n" and a.poll() is None)
    s = socket.socket(socket.AF_UNIX); s.connect(S); t = time.time(); b = d.app(app); r = b.wait(12); ok("one who says nothing: the next start still ends", r == 0 and a.poll() is None, (r, time.time() - t))
    s = socket.socket(socket.AF_UNIX); s.connect(S); s.settimeout(8)
    try: s.sendall(b"x" * 300000); got = s.recv(10)
    except OSError: got = b""
    ok("too much is closed", got == b"" and a.poll() is None, got)
    a.kill(); a.wait(); a = d.app(app); ok("after one that was killed a new one starts", bool(d.there("Add vault", t=8)) and a.poll() is None)
except Exception as e: ok("ran to its end", False, repr(e)); print(open(d.T + "/err").read()[-500:])
finally: d.close()
sys.exit(bad > 0)
