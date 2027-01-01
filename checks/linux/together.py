"""The released Linux app and this one at the same time, for one person: one desktop, one home folder, one keyring, one network. X11, drawn by software.
  /usr/bin/python3.12 together.py RELEASED RELEASED-HOME INSTALLED FOLDER     RELEASED, RELEASED-HOME: as for beside.py. FOLDER keeps the home with a vault of each app in it, for the
  next run: ours is made by hand beside the released one's, while that has files, a keyring entry and browser files there. The released app is read by its pixels. Test words alone, no network"""
import hashlib, json, os, shutil, sys, time
REL, RH, OUR, KEEP = map(os.path.abspath, sys.argv[1:5]); sys.argv[1:] = [OUR, KEEP]
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); import vault
from PIL import Image, ImageDraw
from desk import Desk
if not os.path.isdir(KEEP):
    shutil.copytree(RH, KEEP + "~", ignore=lambda _, f: [x for x in f if x.endswith(".sock")]); os.rename(KEEP + "~/keys", KEEP + "~/released-keys"); os.rename(KEEP + "~", KEEP); print("-- our vault, made in the released app's home"); vault.make()
W = f"/tmp/together-{os.getpid()}"; shutil.copytree(KEEP, W, ignore=lambda _, f: [x for x in f if x.endswith((".sock", ".lock"))]); done = []; NAME = "blood test one"
def ok(name, good, saw=""): done.append(bool(good)); print(("PASS " if good else "FAIL ") + name + ("" if good else f": {saw!r}"), flush=True)
d = Desk("x11", (1800, 900), keep=W + "/made"); d.person(True); d.reader(); HALF = 900
os.makedirs(W + "/bin", exist_ok=True); open(W + "/bin/xdg-open", "w").write(f'#!/bin/sh\necho "$1" >> {W}/opened\n'); os.chmod(W + "/bin/xdg-open", 0o755); d.env["PATH"] = W + "/bin:" + d.env["PATH"]
def our_ref():
    """Ours among the programs that a reader hears: the released one's toolkit is on that bus too."""
    import dbus; bus = dbus.Interface(d.a11y.get_object("org.freedesktop.DBus", "/org/freedesktop/DBus"), "org.freedesktop.DBus")
    try: all_ = d._ax(("org.a11y.atspi.Registry", "/org/a11y/atspi/accessible/root")).GetChildren()
    except dbus.DBusException: return None
    for r in all_:
        try:
            if os.path.basename(os.readlink(f"/proc/{bus.GetConnectionUnixProcessID(r[0])}/exe")) == "vulti-blood": return r
        except (OSError, dbus.DBusException): pass   # it has just gone
d.app_ref = our_ref; look = d.look
def right_half(to=None):
    """For what is read: the released app's half alone."""
    p = look(to); i = Image.open(p).convert("RGB"); ImageDraw.Draw(i).rectangle((0, 0, HALF, i.height), fill="white"); i.save(p); return p
d.look = right_half
def windows(): return {l.split()[2]: l.split()[0] for l in d.run("wmctrl", "-lx").stdout.splitlines()}
def is_ours(c): return c.lower().startswith("vulti") and "blood" in c.lower()
def place(ours):
    """Ours to the left, the released one to the right, each where it can be seen whole."""
    end = time.time() + 40
    while time.time() < end:
        for c, i in windows().items():
            if is_ours(c) == ours and "vulti" in c.lower(): d.run("wmctrl", "-i", "-r", i, "-e", f"0,{20 if ours else HALF + 10},40,-1,-1"); time.sleep(.6); return i
        time.sleep(.3)
    raise RuntimeError(f"no window: {windows()}")
def files(of):
    """Every file of one app's own, by its bytes. Not what a running app keeps open to itself."""
    r = {}
    for top in (f"data/{of}", f"config/{of}"):
        for p, _, fs in os.walk(f"{W}/made/{top}"):
            for f in fs:
                q = os.path.join(p, f)
                if os.path.isfile(q): r[os.path.relpath(q, W)] = hashlib.sha256(open(q, "rb").read()).hexdigest()
    return r
def changed(a, b): return sorted(k for k in a.keys() | b.keys() if a.get(k) != b.get(k))
POLICY = "/usr/share/polkit-1/actions"; pol = W + "/pol"; shutil.copytree(POLICY, pol) if os.path.isdir(POLICY) else os.makedirs(pol); shutil.copy(REL + "/lib/app/resources/packaging/org.vulti.desktop.policy", pol)
open(W + "/released", "w").write(f"#!/bin/bash\n(exec -a lxpolkit sleep 100000) & A=$!\nunshare -m sh -c 'mount --bind {pol} {POLICY}; exec {REL}/bin/Vulti' & V=$!\ntrap 'kill $V $A' TERM; wait $V; kill $A\n"); os.chmod(W + "/released", 0o755)
def start_ours(): a = d.app(OUR + "/bin/vulti-blood") if not net else d.start("nsenter", "-t", str(net[0]), "-n", OUR + "/bin/vulti-blood"); net or net.append(a.pid); d.there("Unlock", None, 30); place(True); time.sleep(1); return a
def start_released(): a = d.start("nsenter", "-t", str(net[0]), "-n", W + "/released") if net else d.app(W + "/released"); net or net.append(a.pid); place(False); d.see("Unlock", 40); time.sleep(3); return a
net = []
def gone(ours):
    """Until its window is away: another start before that only brings the old one to the front."""
    d.wait(lambda: not any(is_ours(c) == ours and "vulti" in c.lower() for c in windows()), "the end of its window", 20); time.sleep(2)
def says(n, t=8): return bool(d.there(n, None, t))
def sees(t, s=12): return bool(d.see(t, s))
def ours_opens(): d.tap("Unlock"); d.files(W + "/keys/picture.png"); d.tap("Choose your key"); d.tap("Vault name", t=40); d.type(NAME); d.tap("Open"); return says("Lock", 40)
def released_opens(): d.press("Unlock", -1); time.sleep(1.5); d.press("Choose your key"); time.sleep(3); d.key("ctrl+l"); time.sleep(.6); d.key("ctrl+a"); d.type(W + "/released-keys/picture.png"); time.sleep(.6); d.key("Return"); d.see("Vault name", 40); d.press("Vault name"); d.type(NAME); time.sleep(.6); d.key("Return"); return sees("Lock", 40)
try:
    b = start_released(); a = start_ours(); w = windows(); ok("both run, each with its window and class", a.poll() is None and b.poll() is None and len([c for c in w if "vulti" in c.lower()]) == 2, w)
    want = next(l.split("=")[1].strip() for l in open(OUR + "/../../usr/share/applications/vultiblood.desktop") if l.startswith("StartupWMClass=")); mine = next(c for c in w if is_ours(c)); ok("ours has the class that its desktop file says, for its icon", want in mine.split("."), (want, mine))
    s = sorted(os.path.relpath(os.path.join(p, f), W + "/made") for p, _, fs in os.walk(W + "/made") for f in fs if f.endswith(".sock") or f == "app.port"); ok("each has its own sockets", {x.split("/")[0] for x in s if x.endswith(".sock")} == {"vulti", "vulti-blood"}, s)
    r0, o0 = files("vulti"), files("vulti-blood"); ok("both are there to be compared", len(r0) > 5 and len(o0) > 5, (len(r0), len(o0)))
    # Ours works: the released one's files stay as they are.
    ok("ours opens with its own picture", ours_opens()); d.tap("Add"); d.tap("Login", role="menu item"); d.tap("Site"); d.type("www.oursite.example"); d.key("Tab"); d.type("olive"); d.key("Tab"); d.type("Ours-1!pass"); d.tap("Save"); time.sleep(2.5)
    r1 = files("vulti"); ok("a login saved here changes nothing of the released app's", not changed(r0, r1), changed(r0, r1)); o1 = files("vulti-blood"); ok("and is in our files", changed(o0, o1))
    # The released one works: ours stay.
    ok("the released one opens with its picture", released_opens(), d.lines()); time.sleep(1.5); o1 = files("vulti-blood"); d.key("ctrl+n"); time.sleep(1.5); at = (HALF + 518, 109)   # Save, at the top right of its form
    site = d.find("Site"); d.click(*site) if site else None; d.type("www.relsite.example"); d.key("Tab"); d.type("rolf"); d.key("Tab"); d.type("Rels-2!pass"); time.sleep(.8); d.click(*at); ok("a login saved there", sees("relsite.example"), d.lines()); time.sleep(2)
    o2 = files("vulti-blood"); ok("changes nothing of ours", not changed(o1, o2), changed(o1, o2))
    ok("each has its own logins alone", not d.find("oursite.example") and "relsite" not in repr([n["name"] for n in d.tree()]))
    # Lock in one is no lock in the other; what the session says reaches ours.
    d.mine.EmitSignal("org.freedesktop.login1.Session", "Lock", "", []); ok("the session locks: ours does", says("Unlock", 8))
    # Get here, and the clipboard: what the released app copies within our minute is not taken by it.
    d.tap("Site, App or File"); d.type("oursite"); d.tap("Get"); ok("Get here finds ours", says("olive")); d.tap("Copy password"); time.sleep(.5); ok("and copies it", d.pasted() == "Ours-1!pass", len(d.pasted())); copied = time.time(); d.tap("Clear"); d.tap("Site, App or File"); d.type("relsite"); d.tap("Get"); ok("and not the released one's", says("None found")); d.tap("Clear")
    time.sleep(max(0, 40 - (time.time() - copied))); look(W + "/page.png"); d.click(HALF + 516, 300); time.sleep(.6); ok("the released one copies its own over it", d.pasted() == "Rels-2!pass", len(d.pasted())); theirs = time.time()
    time.sleep(max(0, 66 - (time.time() - copied))); ok("our minute is over: what it copied is still there", d.pasted() == "Rels-2!pass", (len(d.pasted()), round(time.time() - theirs)))
    while d.pasted() == "Rels-2!pass" and time.time() - theirs < 80: time.sleep(.5)
    ok("and it takes its own away", d.pasted() != "Rels-2!pass"); print(f"      after {time.time() - theirs:.0f} s")
    d.click(HALF + 200, 50); d.key("ctrl+l"); ok("the released one locks by its own key", sees("Unlock", 10)); ours_opens(); d.click(HALF + 200, 50); d.key("ctrl+l"); time.sleep(1); ok("which is not ours", says("Lock", 1))
    # One ends, the other goes on; then both begin again.
    b.terminate(); b.wait(); time.sleep(1.5); ok("the released one ends: ours goes on, open as it was", a.poll() is None and says("Lock", 2) and says("oursite.example, olive", 2)); net[:] = [a.pid]; gone(False); b = start_released(); ok("and it comes back beside ours", b.poll() is None)
    d.close_window = None; i = next(i for c, i in windows().items() if is_ours(c)); d.run("wmctrl", "-i", "-c", i); r = a.wait(15); ok("ours is closed: the released one goes on", r == 0 and b.poll() is None and sees("Unlock"), r); r2 = files("vulti")
    net[:] = [b.pid]; gone(True); a = start_ours(); ok("both have what they had: ours", ours_opens() and any(n["name"].startswith("oursite.example, olive") for n in d.tree()), [n["name"] for n in d.tree()]); ok("and the released one", released_opens() and sees("relsite.example"), d.lines())
    man = [os.path.join(p, f) for p, _, fs in os.walk(W + "/made") for f in fs if "NativeMessagingHosts" in p or "native-messaging-hosts" in p]; print("      browser files:", sorted(os.path.relpath(m, W + "/made") for m in man))
except Exception as e: look("/tmp/together.png"); ok("it ran to its end", False, (repr(e)[:400], [n["name"] for n in d.tree()][:30], d.lines()[:400]))
finally:
    for p in ("a", "b"):
        if p in globals(): globals()[p].terminate()
    time.sleep(1); d.close(); shutil.rmtree(W, True)
print(f"{sum(done)} of {len(done)}"); sys.exit(not all(done))
