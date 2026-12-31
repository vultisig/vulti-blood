"""Two Linux apps on two desktops of this computer, in one closed network, as the two devices of a vault: made, synced, opened by each other, edited on both, renamed, one left.
  /usr/bin/python3.12 pair.py INSTALLED [x11|wayland]     Lines name their row of reports/linux/released-rows.tsv. The codes go from screen to screen as pictures: no camera."""
import os, re, shutil, subprocess as sp, sys, tempfile, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); import desk
APP, HOW = sys.argv[1] + "/bin/vulti-blood", (sys.argv[2:] or ["x11"])[0]; W = tempfile.mkdtemp(prefix="vpair"); bad = 0; done = []; NAME = "pair test one"; T0 = time.time()
def ok(row, name, good, saw=None):
    global bad; bad += not good; done.append((row, bool(good))); print(f"{'PASS' if good else 'FAIL'} [{row}] {name}" + ("" if good else f": {saw if saw is not None else (A.names(), B.names())!r}"), flush=True)
class One(desk.Desk):
    net = None
    def begin(s):
        """All in the first one's network, each with a computer's name of its own."""
        own = ("unshare", "--uts", "sh", "-c", f'hostname {s.host}; exec "$@"', "sh", APP)
        if One.net: s.it = s.start("nsenter", "-t", str(One.net), "-n", *own)
        else: s.it = s.app(*own); One.net = s.it.pid; time.sleep(1)
        return s
    def names(s): return [n["name"] for n in s.tree() if n["name"]]
    def says(s, n, t=8): return bool(s.there(n, None, t))
    def has(s, *t, wait=8):
        end = time.time() + wait
        while True:
            try: n = s.names()
            except Exception: n = []
            if all(any(x in y for y in n) for x in t): return True
            if time.time() > end: return False
            time.sleep(.1)
    def row(s, site, t=8):
        end = time.time() + t
        while True:
            hit = [x for x in s.names() if x.startswith(site + ", ")]
            if hit or time.time() > end: return hit[-1] if hit else None
            time.sleep(.1)
    def pick(s, start): s.tap([x for x in s.names() if x.startswith(start)][0])
    def home(s):
        for _ in range(7):
            if s.there("Clear", None, .1): s.tap("Clear"); time.sleep(.3)
            if s.there("Lock", None, .6) or s.there("Get", None, .1): return
            b = next((x for x in ("Got it", "Done", "Back", "Cancel", "Discard") if s.there(x, None, .1)), None); s.tap(b) if b else s.key("Escape"); time.sleep(.5)
    def scan(s, other):
        """What the other's screen shows, brought here as a picture once a code can be read on it."""
        p = f"{W}/code-{time.time()}.png"; wait(lambda: other.run("zbarimg", "-q", other.look(p)).returncode == 0, 15); s.files(p); s.tap("Choose image")
    def add(s, site, user, pw): s.tap("Add"); s.tap("Login", role="menu item"); s.tap("Site"); s.type(site); s.tap("Username"); s.type(user); s.tap("Password"); s.type(pw); s.tap("Save"); time.sleep(.5)
    def lock(s):
        s.home()
        if s.there("Lock", None, .3): s.tap("Lock")
        s.says("Unlock"); time.sleep(.5)
    def password(s): s.tap("Copy password"); time.sleep(.3); return s.pasted()
def desk_of(host):
    d = One(HOW, keep=f"{W}/{host}"); d.host = host; d.person(True); d.reader(); return d.begin()
def wait(f, t=20):
    end = time.time() + t
    while time.time() < end:
        try:
            if f(): return True
        except Exception: pass
        time.sleep(.1)
    return False
A = desk_of("anna-pc"); B = desk_of("bert-pc")
def make():
    for d in (A, B): d.tap("Got it", t=25); time.sleep(.5)
    A.tap("Add vault"); A.pick("This computer, a phone and"); A.tap("Continue"); A.tap("Vault name"); A.type(NAME); A.tap("Vault name again"); A.type(NAME); A.tap("Create vault"); ok(9, "a setup under way, with its code", A.says("Scan with your other device", 20)); A.tap("Cancel"); ok(9, "cancelled: as if nothing was", A.has("Create vault") or A.has("Add vault"), A.names())
    A.home(); 
    if A.says("Add vault", 1): A.tap("Add vault"); A.pick("This computer, a phone and"); A.tap("Continue")
    A.tap("Vault name"); A.key("ctrl+a"); A.type(NAME); A.tap("Vault name again"); A.key("ctrl+a"); A.type(NAME); A.tap("Create vault"); A.says("Scan with your other device", 20); time.sleep(.5); B.tap("Scan"); B.scan(A); ok(8, "the other joins by its code", A.has("Make an emergency key", wait=90) and B.has("Make an emergency key", wait=30))
def key():
    A.tap("Make key"); A.tap("Coast picture 2", t=30); ok(130, "the key's picture goes to the other device", B.has("Made on", wait=150), B.names()); [(d.files(f"{W}/key-{d.host}.png"), d.tap("Save to Files"), time.sleep(1)) for d in (A, B)]; A.tap("Check key"); A.files(W + "/key-anna-pc.png"); A.tap("Choose image"); ok(128, "the saved picture opens the vault", A.has("Emergency key checked", wait=90)); ok(129, "and the other is told", B.has("Checked on", wait=20) or B.has("Emergency key checked", wait=1)); print("     ", B.names())
    for d in (A, B): d.home()
    ok(5, "a vault of two devices with an emergency key", A.says("Lock") and B.says("Lock"))
def sync():
    ok(57, "how the two are linked", A.has("Linked to", "(local)", wait=20)); t = time.time(); A.add("www.birch.example", "bob", "Test-2!birch lamp"); ok(166, f"a login of one is on the other", B.row("birch.example", 20)); print(f"      from Save on {time.time() - t:.1f} s"); B.tap(B.row("birch.example")); ok(166, "the same password", B.password() == "Test-2!birch lamp"); B.tap("Edit"); B.tap("Username"); B.key("ctrl+a"); B.type("robert"); B.tap("Save"); B.home(); ok(166, "and an edit goes back", wait(lambda: "robert" in A.row("birch.example", .1)))
    open(W + "/letter.txt", "w").write("the words of a letter\n"); A.home(); A.tap("Files", role="radio button"); A.files(W + "/letter.txt"); A.tap("Add"); A.tap("File", role="menu item"); A.tap("Save"); time.sleep(1); A.home(); B.tap("Files", role="radio button"); ok(167, "a file follows", B.has("letter", wait=30)); B.pick("letter"); B.files(W + "/came.txt"); B.tap("Export", t=20); ok(102, "and its content is there, fetched from the other", wait(lambda: open(W + "/came.txt").read() == "the words of a letter\n", 30))
    for d in (A, B): d.home(); d.tap("Passwords", role="radio button")
def other():
    """One shows its code, the other scans it, and both are open."""
    for d in (A, B): d.lock()
    A.tap("Unlock"); A.tap("Vault name"); A.type(NAME); A.tap("Unlock"); A.says("Scan with your other device", 20); ok(19, "the other's scanner opens by itself", B.says("Choose image", 20)); time.sleep(.5); B.scan(A); ok(13, "unlocked by the other: this one shows the code", A.says("Lock", 40) and A.row("birch.example")); ok(14, "the other, which scanned it, is open too", B.says("Lock", 20) and B.row("birch.example"))
def codes():
    A.tap(A.row("birch.example")); A.tap("Edit"); A.tap("Enter setup key"); A.type("JBSWY3DPEHPK3PXP"); A.tap("Add"); time.sleep(.5); one = "checked" in A.there("Code on one device")["states"]; A.tap("Save"); time.sleep(1); A.home(); B.home(); time.sleep(2); B.tap(B.row("birch.example")); ok(79, "a code is split over the two unless one says otherwise", not one); ok(80, "both show it while they are linked", B.has("Copy code")); B.home()
    A.lock(); A.tap("Site, App or File"); A.type("birch"); A.tap("Get"); time.sleep(2.5); ok(38, "a split code on a locked one: it is to be had from the other", A.has("On your other device", wait=5))
def finds(d, what, most):
    """Get on a locked one; how long until it is there. None: not in `most` seconds. Few tries: after some misses it makes one wait."""
    t = time.time()
    while time.time() - t < most:
        time.sleep(12)
        if d.there("Clear", None, .3): d.tap("Clear")
        d.tap("Site, App or File"); d.type(what); d.tap("Get")
        if d.has(what + ".example", "Copy password", wait=2): return time.time() - t
def locked():
    B.lock(); A.home()
    if A.there("Clear", None, .4): A.tap("Clear")
    A.tap("Add"); A.tap("Login", role="menu item"); A.tap("Site"); A.type("www.cedar.example"); A.tap("Username"); A.type("cy"); A.tap("Password"); A.type("pw cedar 9!x"); A.tap("Save"); ok(171, "saved while both are locked: it waits for the unlock", A.has("Saved.")); time.sleep(25); ok(171, "and the other, locked too, has it in its Inbox", B.has("Inbox, 1 pending", wait=20))
    other(); ok(171, "and is in the vault after it, on both", A.row("cedar.example", 20) and B.row("cedar.example", 20)); B.lock(); A.add("www.elm.example", "eve", "pw elm 5!y"); A.home(); t = finds(B, "elm", 60); ok(164, "locked devices sync too: Get finds what the open one just saved", t is not None, B.names()); print("      after", t)
def devices():
    [d.home() for d in (A, B)]; other() if not (A.there("Lock", None, .5) and B.there("Lock", None, .5)) else None; time.sleep(3); A.tap("Settings"); A.pick("Devices and activity"); time.sleep(.6); ok(154, "both devices in the list, the other with its last sync", A.has("tester@bert-pc, Synced") and A.has("tester@anna-pc, This device")); A.home()
    global NAME; A.tap("Settings"); A.pick("Devices and activity"); A.tap("Edit"); A.tap("New name"); A.type("pair test two"); A.tap("New name again"); A.type("pair test two"); A.tap("Rename"); ok(159, "to rename it both are asked for", A.says("Vulti code", 20)); B.home(); time.sleep(1)
    if not B.there("Choose image", None, 2): B.tap("Scan")
    B.scan(A); ok(159, "renamed on both", A.has("pair test two", wait=40) and B.has("pair test two", wait=10)); NAME = "pair test two"
def both():
    """The same login changed on both while they could not speak: the network of the two is down meanwhile."""
    net = lambda how: sp.run(["nsenter", "-t", str(One.net), "-n", "ip", "link", "set", "lo", how], check=True)
    [d.home() for d in (A, B)]; other() if not (A.there("Lock", None, .5) and B.there("Lock", None, .5)) else None; net("down"); time.sleep(1)
    for d, pw in ((A, "from anna 1!"), (B, "from bert 2!")): d.tap(d.row("birch.example")); d.tap("Edit"); d.tap("Password"); d.key("ctrl+a"); d.type(pw); d.tap("Save"); time.sleep(1); d.home()
    net("up"); ok(163, "back in one network they link by themselves", A.has("Linked to", wait=60) and B.has("Linked to", wait=30)); t = time.time(); got = []
    while time.time() - t < 90 and got != ["from bert 2!"] * 2:
        got = []; time.sleep(3)
        for d in (A, B): d.tap(d.row("birch.example")); time.sleep(.4); got.append(d.password()); d.home()
    ok(71, "of two edits made apart the later one is on both", got == ["from bert 2!"] * 2, got); print(f"      after {time.time() - t:.0f} s")
SCENES = [make, key, sync, other, codes, locked, both, devices]
if __name__ == "__main__":
    try:
        for f in SCENES:
            print("--", f.__name__, round(time.time() - T0), flush=True); f(); [d.home() for d in (A, B) if f is not make]
    except Exception as e: A.look("/tmp/pair-a.png"); B.look("/tmp/pair-b.png"); ok("-", f"{f.__name__} ran to its end", False, (repr(e)[:300], A.names(), B.names()))
    finally:
        for d in (B, A): d.it.terminate(); d.it.wait(); d.close()
        shutil.rmtree(W, True)
    print(f"{sum(g for _, g in done)} of {len(done)}; rows {sorted({r for r, _ in done if r != '-'})}"); sys.exit(bad > 0)
