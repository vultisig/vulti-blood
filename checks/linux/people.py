"""Several people, or several devices of one, for pair.py, share.py and three.py: a Desk each, with what one does there in a word. The first part of a line says the row
of reports/linux/released-rows.tsv that it is about."""
import json, os, select, subprocess as sp, sys, time
import desk
done = []; T0 = time.time()
def ok(row, name, good, saw=None):
    done.append((row, bool(good))); print(f"{'PASS' if good else 'FAIL'} [{row}] {name}" + ("" if good else f": {saw if saw is not None else [d.names() for d in One.all]!r}"), flush=True)
def end(): print(f"{sum(g for _, g in done)} of {len(done)}; rows {sorted({r for r, _ in done if r != '-'})}"); sys.exit(not all(g for _, g in done))
def play(scenes, stay=()):
    """One scene after another; after each the devices go home, but after those in `stay`."""
    try:
        for f in scenes:
            print("--", f.__name__, round(time.time() - T0), flush=True); f(); [d.home() for d in One.all if f not in stay and d.it.poll() is None]
    except Exception as e: [d.look(f"/tmp/{f.__name__}-{d.host}.png") for d in One.all]; ok("-", f"{f.__name__} ran to its end", False, (repr(e)[:300], [d.names() for d in One.all]))
    finally:
        for d in reversed(One.all): d.it.terminate(); d.it.wait(); d.close()
def wait(f, t=20):
    end = time.time() + t
    while time.time() < end:
        try:
            if f(): return True
        except Exception: pass
        time.sleep(.1)
    return False
class One(desk.Desk):
    all = []; net = None
    def __init__(s, how, folder, host, app, own_net=True, size=(1000, 900)):
        """`own_net`: all in the first one's empty network. Without: in the network that this program runs in (closed.py)."""
        super().__init__(how, size, keep=folder); s.host, s.app_, s.own_net = host, app, own_net; s.person(True); s.reader(); One.all.append(s); s.begin()
    def begin(s):
        """The app, on a computer with a name of its own."""
        own = ("unshare", "--uts", "sh", "-c", f'hostname {s.host}; exec "$@"', "sh", s.app_)
        if not s.own_net: s.it = s.start(*own)
        elif One.net: s.it = s.start("nsenter", "-t", str(One.net), "-n", *own)
        else: s.it = s.app(*own); One.net = s.it.pid; time.sleep(1)
    def names(s):
        try: return [n["name"] for n in s.tree() if n["name"]]
        except Exception: return []
    def says(s, n, t=8): return bool(s.there(n, None, t))
    def has(s, *t, wait=8):
        """Some name has these words in it, each of them."""
        end = time.time() + wait
        while True:
            n = s.names()
            if all(any(x in y for y in n) for x in t): return True
            if time.time() > end: return False
            time.sleep(.1)
    def row(s, site, t=8):
        end = time.time() + t
        while True:
            hit = [x for x in s.names() if x.startswith(site + ", ")]
            if hit or time.time() > end: return hit[-1] if hit else None
            time.sleep(.1)
    def pick(s, start):
        """The last that begins so, by where it stands: some names have a clock in them."""
        for _ in range(40):
            hit = [n for n in s.tree() if n["name"].startswith(start) and n["box"]]
            if hit: break
            time.sleep(.2)
        else: raise RuntimeError(f"no {start}: {s.names()}")
        time.sleep(.4); n = s.there(hit[-1]["name"], None, .2) or hit[-1]; turn = s.away(n)
        while turn: s.wheel(*turn); time.sleep(.3); n = [m for m in s.tree() if m["name"].startswith(start) and m["box"]][-1]; turn = s.away(n)
        x, y, w, h = n["box"]; ox, oy = s.corner(); s.click(x + ox + w // 2, y + oy + h // 2)
    def home(s):
        for _ in range(8):
            if s.there("Clear", None, .1): s.tap("Clear"); time.sleep(.3)
            if s.there("Lock", None, .6) or s.there("Get", None, .1): return
            b = next((x for x in ("Got it", "Continue", "Done", "Back", "Cancel", "Discard") if s.there(x, None, .1)), None); s.tap(b) if b else s.key("Escape"); time.sleep(.5)
    def scan(s, other):
        """What the other's screen shows, brought here as a picture once a code can be read on it."""
        p = f"{s.T}/code-{time.time()}.png"; wait(lambda: other.run("zbarimg", "-q", other.look(p)).returncode == 0, 15); s.files(p); s.tap("Choose image")
    def add(s, site, user, pw): s.tap("Add"); s.tap("Login", role="menu item"); s.tap("Site"); s.type(site); s.tap("Username"); s.type(user); s.tap("Password"); s.type(pw); s.tap("Save"); time.sleep(.6)
    def lock(s):
        s.home()
        if s.there("Lock", None, .3): s.tap("Lock")
        s.says("Unlock"); time.sleep(.5)
    def password(s): s.tap("Copy password"); time.sleep(.4); return s.pasted()
    def get(s, q): s.home(); s.tap("Site, App or File"); s.type(q); s.tap("Get"); time.sleep(1.2)
    def with_picture(s, picture, name): s.there("Unlock", None, 25); time.sleep(1); s.tap("Unlock"); s.files(picture); s.tap("Choose your key"); s.tap("Vault name", t=60); s.type(name); s.tap("Open"); s.there("Lock", None, 40); time.sleep(.8)
class Mcp:
    """A server of tools on its two pipes; every byte that it says is kept in `said`."""
    def __init__(s, d, *command, **k): s.p = d.start(*command, stdin=sp.PIPE, stdout=sp.PIPE, bufsize=1, **k); s.n = 0; s.left = b""; s.said = []
    def send(s, method, params=None, note=False):
        o = {"jsonrpc": "2.0", "method": method, "params": params or {}}
        if not note: s.n += 1; o["id"] = s.n
        s.p.stdin.write(json.dumps(o) + "\n"); s.p.stdin.flush(); return s.n
    def hear(s, n, t=30):
        stop = time.time() + t
        while time.time() < stop:
            while b"\n" in s.left:
                line, s.left = s.left.split(b"\n", 1); s.said.append(line.decode()); o = json.loads(line)
                if o.get("id") == n: return o
            if select.select([s.p.stdout], [], [], .5)[0]: s.left += os.read(s.p.stdout.fileno(), 65536)
        return None
    def ask(s, name, **a): return s.send("tools/call", {"name": name, "arguments": a})
    def call(s, name, wait=30, **a):
        """(what it said as an object or a text, whether it is an error)"""
        r = (s.hear(s.ask(name, **a), wait) or {}).get("result", {}); t = "".join(c.get("text", "") for c in r.get("content", []))
        try: t = json.loads(t)
        except ValueError: pass
        return t, bool(r.get("isError"))
