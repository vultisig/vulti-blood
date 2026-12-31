"""Two people on two desktops of one computer, in a closed network with a relay: one shares logins, a note and a file with the other, by the code on the screen.
  /usr/bin/python3.12 share.py INSTALLED VAULT VAULT2 RELAY [x11|wayland]     As root. VAULT, VAULT2: folders of vault.py with a vault each, not the same one; copies are used.
RELAY: relay/main.go, built with the go.mod of checks/net/derp. Lines name their row of reports/linux/released-rows.tsv."""
import os, shutil, subprocess as sp, sys, tempfile, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); import closed
RUN = closed.enter(sys.argv[4]); import desk
APP, HOW = sys.argv[1] + "/bin/vulti-blood", (sys.argv[5:] or ["x11"])[0]; W = tempfile.mkdtemp(prefix="vshare"); bad = 0; done = []; T0 = time.time()
def ok(row, name, good, saw=None):
    global bad; bad += not good; done.append((row, bool(good))); print(f"{'PASS' if good else 'FAIL'} [{row}] {name}" + ("" if good else f": {saw if saw is not None else (A.names(), B.names())!r}"), flush=True)
class One(desk.Desk):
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
    def pick(s, start):
        """What begins so, by where it stands: some names have a clock in them."""
        for _ in range(40):
            all = [n for n in s.tree() if n["name"].startswith(start) and n["box"]]
            if all: break
            time.sleep(.2)
        else: raise RuntimeError(f"no {start}: {s.names()}")
        time.sleep(.4); n = s.there(all[-1]["name"], None, .2) or all[-1]; x, y, w, h = n["box"]; ox, oy = s.corner(); s.click(x + ox + w // 2, y + oy + h // 2)
    def home(s):
        for _ in range(7):
            if s.there("Clear", None, .1): s.tap("Clear"); time.sleep(.3)
            if s.there("Lock", None, .6) or s.there("Get", None, .1): return
            b = next((x for x in ("Got it", "Done", "Back", "Cancel", "Discard") if s.there(x, None, .1)), None); s.tap(b) if b else s.key("Escape"); time.sleep(.5)
    def unlock(s): s.there("Unlock", None, 25); time.sleep(1); s.tap("Unlock"); s.files(f"{W}/{s.host}/keys/picture.png"); s.tap("Choose your key"); s.tap("Vault name", t=60); s.type("blood test one"); s.tap("Open"); s.there("Lock", None, 40); time.sleep(.8)
    def get(s, q): s.home(); s.tap("Site, App or File"); s.type(q); s.tap("Get"); time.sleep(1.2)
    def scan(s, other):
        p = f"{W}/code-{time.time()}.png"; end = time.time() + 15
        while other.run("zbarimg", "-q", other.look(p)).returncode and time.time() < end: time.sleep(.3)
        s.files(p); s.tap("Choose image")
def person(host, vault):
    shutil.copytree(vault, f"{W}/{host}", ignore=lambda _, f: [x for x in f if x.endswith((".sock", "-x11", "-wayland"))]); d = One(HOW, keep=f"{W}/{host}/made"); d.host = host; d.person(True); d.reader()
    d.it = d.start("unshare", "--uts", "sh", "-c", f'hostname {host}; exec "$@"', "sh", APP); return d
A = person("anna-pc", sys.argv[2]); B = person("bert-pc", sys.argv[3])
def give():
    A.unlock(); A.tap("Add"); A.tap("Login", role="menu item"); A.tap("Site"); A.type("www.birch.example"); A.tap("Username"); A.type("bob"); A.tap("Password"); A.type("Test-2!birch lamp"); A.tap("Save"); time.sleep(1); A.home()
    A.pick("birch.example"); A.tap("Shared"); time.sleep(.5); ok(144, "one login is shared", "checked" in A.there("Shared")["states"]); A.home(); A.tap("Settings"); A.pick("Sharing"); ok(143, "what they get: this one alone", A.has("Logins, 1 of 2 shared") and A.says("Everything", 1)); A.tap("Show share code"); ok(145, "a share code, with Copy and Send", A.says("Scan with their device", 15) and A.says("Copy code", 1) and A.says("Send code…", 1))
    B.tap("Scan", t=25); B.scan(A); ok(146, "the owner is asked by whom", A.says("Share with tester@bert-pc?", 20) and A.says("Don't", 1)); A.tap("Don't"); ok(146, "Don't: nothing is given", B.has("Not shared", wait=10)); B.home(); A.home()
    A.tap("Settings"); A.pick("Sharing"); A.tap("Show share code"); A.says("Copy code", 15); B.tap("Scan"); B.scan(A); A.tap("Share", t=20); ok(148, "Share: it is there", B.says("Shared by tester@anna-pc", 20) and A.says("Shared with tester@bert-pc", 5))
    B.home(); B.get("birch"); ok(148, "found by Get on a computer that is locked, marked as shared", B.has("birch.example") and B.has("Copy password", wait=3)); B.tap("Copy password"); time.sleep(.4); ok(148, "with its password", B.pasted() == "Test-2!birch lamp"); B.get("amber"); ok(148, "and nothing that was not shared", not B.has("anna", "Shared", wait=1))
def member():
    A.home(); A.tap("shared", role="radio button"); ok(150, "the owner sees who has it, and a screen reader is told", A.has("tester@bert-pc, Device · Up to date")); A.tap("blood test one", role="radio button"); A.tap("Settings"); A.pick("Sharing"); ok(150, "in Settings: one person", A.has("tester@bert-pc")); A.pick("tester@bert-pc"); ok(150, "a page of their own", A.has("What tester@bert-pc gets") and A.says("Remove", 1)); A.home()
    B.home(); B.unlock(); ok(54, "a pill of its own for what is shared with one", B.says("with me")); B.tap("with me"); ok(54, "with what it is and by whom", B.has("birch.example", "Shared by tester@anna-pc")); B.home()
def follow():
    A.home(); A.pick("birch.example"); A.tap("Edit"); A.tap("Password"); A.key("ctrl+a"); A.type("a newer one 3!"); A.tap("Save"); time.sleep(.6); A.home(); B.home(); B.tap("Lock"); B.says("Unlock"); t = time.time(); got = ""
    while time.time() - t < 100 and got != "a newer one 3!": time.sleep(10); B.get("birch"); B.has("Copy password", wait=2) and (B.tap("Copy password"), time.sleep(.4)); got = B.pasted()
    ok(147, "a change of the owner's follows by itself", got == "a newer one 3!", "not in 100 s"); print(f"      after {time.time() - t:.0f} s")
    B.get("birch"); B.tap("Edit"); B.tap("Notes"); B.key("ctrl+a"); B.type("from bert"); B.tap("Save"); ok(153, "a member's edit waits for the owner", B.has("tester@anna-pc gets it at their next unlock.")); t = time.time(); A.home(); came = A.has("to review", wait=40); print("      without an unlock:", came)
    if not came: A.tap("Lock"); A.unlock()
    A.tap("1 saved login to review", t=60); print(f"      after {time.time() - t:.0f} s"); ok(152, "it comes back to the owner, who sees what it changes", A.has("from bert")); A.tap("Update"); time.sleep(.8); A.home(); A.pick("birch.example"); ok(152, "and is in the vault after a yes", A.has("from bert"))
    A.home(); B.home(); B.tap("Add"); B.tap("Login", role="menu item"); time.sleep(.6); print("     ", B.names()); B.home()
def remove():
    A.home(); A.tap("Settings"); A.pick("Sharing"); A.pick("tester@bert-pc"); time.sleep(.6); r = [x for x in A.names() if "emove" in x or "top sharing" in x]; A.tap(r[-1]); ok(151, "it says what stays there", A.has("Anything they copied or saved stays"))
    if A.there("Remove", "push button", .5): A.tap("Remove", role="push button")
    time.sleep(2); A.home(); t = time.time(); gone = False
    while time.time() - t < 100 and not gone: time.sleep(12); B.get("birch"); gone = B.says("None found", 1.5)
    ok(151, "removed: Get finds it no more there", gone); print(f"      after {time.time() - t:.0f} s")
SCENES = [give, member, follow, remove]
if __name__ == "__main__":
    try:
        for f in SCENES: print("--", f.__name__, round(time.time() - T0), flush=True); f()
    except Exception as e: A.look("/tmp/share-a.png"); B.look("/tmp/share-b.png"); ok("-", f"{f.__name__} ran to its end", False, (repr(e)[:300], A.names(), B.names()))
    finally:
        for d in (B, A): d.it.terminate(); d.it.wait(); d.close()
        RUN.terminate(); shutil.rmtree(W, True)
    print(f"{sum(g for _, g in done)} of {len(done)}; rows {sorted({r for r, _ in done if r != '-'})}"); sys.exit(bad > 0)
