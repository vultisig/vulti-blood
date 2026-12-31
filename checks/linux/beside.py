"""The released Linux app and this one on the same desktop, one after the other: Get while locked, unlock by the picture key, a login saved. X11, drawn by software.
  /usr/bin/python3.12 beside.py RELEASED RELEASED-HOME INSTALLED OUR-HOME [rounds] [large]
RELEASED: opt/vulti of its package, unpacked. A HOME: a folder with made/ (Desk's folder, where a vault "blood test one" with the login amber.example was made by hand,
one device with a picture key) and keys/picture.png. Each round has a copy of it. Needs python3-xlib, pkcheck, root for a mount namespace. Test words alone, no network.
large: the two vaults also have the same 5,000 logins, user0@mail.example to user4999 (the one of user4321 is junipertulip4321.example), brought in from a CSV by each app; then a search too.

A step's time: from the key or the click until the window looks as it stays, told from its pixels; so an animation counts, a caret does not. In brackets: until anything moves.
The person's yes comes at once: polkit's authority is a stand-in, which the released app asks by pkcheck and this one over D-Bus."""
import sys, os, time, shutil, subprocess, threading, statistics as st
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from desk import Desk
from PIL import Image, ImageChops
from Xlib import display, X
REL, RH, OUR, OH = map(os.path.abspath, sys.argv[1:5]); N = int(sys.argv[5]) if len(sys.argv) > 5 else 5; LARGE = sys.argv[6:7] == ["large"]
NAME, W = "blood test one", "/tmp/beside-%d" % os.getpid()
POLICY = "/usr/share/polkit-1/actions"
def released():
    """Its policy lies where an installed one does, for this program alone; and an agent by its name, for it looks for one."""
    pol = W + "/pol"; shutil.copytree(POLICY, pol) if os.path.isdir(POLICY) else os.makedirs(pol)
    shutil.copy(REL + "/lib/app/resources/packaging/org.vulti.desktop.policy", pol); f = W + "/app"
    open(f, "w").write(f"#!/bin/bash\n(exec -a lxpolkit sleep 100000) & A=$!\nunshare -m sh -c 'mount --bind {pol} {POLICY}; exec {REL}/bin/Vulti' & V=$!\ntrap 'kill $V $A' TERM; wait $V; kill $A\n"); os.chmod(f, 0o755); return f
def tree(pid):
    out = [pid]
    for p in sorted(int(x) for x in os.listdir("/proc") if x.isdigit()):
        try:
            if int(open(f"/proc/{p}/stat").read().rsplit(")", 1)[1].split()[1]) in out and p not in out: out.append(p)
        except OSError: pass
    return out
def cpu(pid):
    n = 0
    for p in tree(pid):
        try: n += sum(map(int, open(f"/proc/{p}/stat").read().rsplit(")", 1)[1].split()[11:15])) * 10
        except OSError: pass
    return n
class Eye:
    def __init__(s, d): s.x = display.Display(d.env["DISPLAY"]); s.r = s.x.screen().root; s.g = s.r.get_geometry()
    def grab(s): i = s.r.get_image(0, 0, s.g.width, s.g.height, X.ZPixmap, 0xffffffff); return Image.frombytes("RGB", (s.g.width, s.g.height), i.data, "raw", "BGRX").convert("L").reduce(2)
    def far(s, a, b): return sum(ImageChops.difference(a, b).histogram()[12:]) > 200      # of 225,000: more than a caret, less than a line of text
    def step(s, act, still=1.5, most=40):
        """(ms until it looks as it stays, ms until anything moves)"""
        was = s.grab(); seen = [(0, was)]; t0 = [None]
        def go(): t0[0] = time.time(); act()
        h = threading.Thread(target=go); h.start(); last = time.time(); moved = False
        while True:
            im = s.grab(); t = time.time()
            if s.far(im, seen[-1][1]): seen.append((t, im)); last = t; moved = True
            if (moved and t - last > still and not h.is_alive()) or t - t0[0] > most: break
        h.join(); return round((seen[-1][0] - t0[0]) * 1000), round((seen[1][0] - t0[0]) * 1000) if moved else None
def key(d, k): return lambda: subprocess.run(["xdotool", "key", k], env=d.env)
def one(ours):
    home = f"{W}/{'o' if ours else 'r'}"; shutil.rmtree(home, True); shutil.copytree(OH if ours else RH, home, ignore=lambda _, f: [x for x in f if x.endswith(".sock")])
    d = Desk("x11", keep=home + "/made"); d.person(True); out = {}
    if ours: d.reader()
    a = d.app(OUR + "/bin/vulti-blood" if ours else released()); e = Eye(d); pic = home + "/keys/picture.png"
    def timed(name, act, **k): c = cpu(a.pid); out[name] = (*e.step(act, **k), cpu(a.pid) - c)
    if ours: d.there("Unlock", None, 20)
    else: d.see("Unlock", 30)
    time.sleep(4)
    if ours: d.tap("Site, App or File")
    else: d.click(200, 308)
    d.type("amber"); time.sleep(1); timed("Get, locked", key(d, "Return")); time.sleep(.5)
    ok = d.there("ada@mail.example", None, 2) if ours else d.find("ada@mail.example"); assert ok, "Get found nothing: " + d.lines()
    if ours: d.tap("Clear"); time.sleep(1); d.tap("Unlock"); d.files(pic); d.there("Choose your key", None, 5); time.sleep(1); b = d.there("Choose your key", None, 1)["box"]; timed("Picture read, to the name", lambda: d.click(b[0] + b[2] // 2, b[1] + b[3] // 2), still=4)
    else:
        d.key("Escape"); time.sleep(1); d.press("Unlock", -1); time.sleep(1.5); d.press("Choose your key"); time.sleep(3); d.key("ctrl+l"); time.sleep(.6); d.key("ctrl+a"); d.type(pic); time.sleep(.6); timed("Picture read, to the name", key(d, "Return"), still=4)
    if ours: d.tap("Vault name")
    else: d.press("Vault name")
    d.type(NAME); time.sleep(1); timed("Name typed, to the vault", key(d, "Return"), still=9 if LARGE else 2.5); time.sleep(.5)
    ok = d.there("Lock", None, 2) if ours else d.find("Lock"); assert ok, "not open"
    if LARGE:
        if ours: d.tap("Search")
        else: d.press("Search")
        d.type("user432"); time.sleep(1.5); timed("Search, the last letter", key(d, "1")); ok = d.find("junipertulip4321.example"); assert ok, "not found: " + d.lines()
        d.key("ctrl+a"); d.key("BackSpace"); time.sleep(1.5)
        if ours: d.tap("Cancel")
    if ours: d.tap("Add"); d.tap("Login"); d.tap("Site")
    else: d.key("ctrl+n"); time.sleep(1.5); d.click(330, 188)
    d.type("www.birch.example"); d.key("Tab"); d.type("bob@mail.example"); d.key("Tab"); d.type("Test-2!birch lamp"); time.sleep(1)
    if ours: b = d.there("Save", None, 2)["box"]; at = b[0] + b[2] // 2, b[1] + b[3] // 2
    else: at = 543, 116
    timed("Save, to what follows", lambda: d.click(*at), still=9 if LARGE else 2.5)
    ok = d.find("birch.example"); assert ok, "not saved: " + d.lines()
    a.terminate()
    try: a.wait(8)
    except Exception: a.kill()
    e.x.close(); d.close(); time.sleep(1); return out
if __name__ == "__main__":
    os.makedirs(W); R = {"released 26.9": [], "blood": []}
    try:
        for i in range(N):
            for k in R:
                shutil.rmtree(W + "/pol", True); r = one(k == "blood"); R[k].append(r); print(k, r, flush=True)
    finally: shutil.rmtree(W, True)
    for s in R["blood"][0]:
        print(f"{s:28}", " | ".join(f"{k}: {st.median(r[s][0] for r in v):.0f} ms ({st.median(r[s][1] or 0 for r in v):.0f}), processor {st.median(r[s][2] for r in v):.0f} ms" for k, v in R.items()))
