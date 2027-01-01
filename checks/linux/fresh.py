"""The Linux app's first start for an account that has nothing yet: no ~/.local/share, or a data folder that is named and is not there. It is a new device: the first page, a
vault made, and after another start opened. Nothing is made for it beforehand; the keyring of this desktop has its folder elsewhere.
  /usr/bin/python3.12 fresh.py INSTALLED [x11|wayland]     Test words alone, no network"""
import os, shutil, sys, tempfile, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); sys.argv += ["x11"][:max(0, 3 - len(sys.argv))]
W = tempfile.mkdtemp(prefix="vfresh"); sys.argv = [sys.argv[0], sys.argv[1], W + "/vault", sys.argv[2]]; import vault; from vault import keyed, unlock, seen, says
from desk import Desk
APP = sys.argv[1] + "/bin/vulti-blood"; HOW = sys.argv[3]; done = []
def ok(name, good, saw=""): done.append(bool(good)); print(("PASS " if good else "FAIL ") + name + ("" if good else f": {saw!r}"), flush=True)
def case(name, *env):
    """`env`: what the app's environment has instead of this desktop's. Its home is empty."""
    d = Desk(HOW, keep=f"{W}/{name}"); d.person(True); d.reader(); home = f"{W}/{name}-home"; os.mkdir(home, 0o700)
    begin = lambda: d.app("env", "-u", "XDG_DATA_HOME", "-u", "XDG_CONFIG_HOME", "-u", "XDG_STATE_HOME", "-u", "XDG_CACHE_HOME", "HOME=" + home, *[e.replace("~", home) for e in env], APP)
    ok(f"{name}: nothing is there before the first start", os.listdir(home) == []); a = begin()
    for _ in range(60):
        n = [x[1] for x in seen(d)]
        if "Continue" in n or "Add vault" in n or "OK" in n or "Done" in n: break
        time.sleep(.5)
    time.sleep(1); n = [x[1] for x in seen(d)]; ok(f"{name}: a new device's first page, and nothing is said of a vault", "Welcome to Vulti" in n and "Error" not in n and not any("can't be opened" in x or "could not" in x.lower() for x in n), n)
    d.look(f"/tmp/fresh-{name}.png"); print("      made by then:", sorted(os.path.relpath(os.path.join(p, x), home) for p, ds, fs in os.walk(home) for x in ds if ".cache" not in os.path.join(p, x))[:14])
    if not done[-1]: d.close(); return
    try:
        d.tap("Continue"); d.tap("Add vault"); time.sleep(.5); print("     ", [x[1] for x in seen(d)][:14]); one = next(x[1] for x in seen(d) if x[1].startswith("This computer and a picture key")); d.tap(one); d.tap("Continue"); d.tap("Vault name"); d.type(vault.NAME); d.tap("Vault name again"); d.type(vault.NAME); d.tap("Create vault")
        w = f"{W}/{name}-w"; os.makedirs(w); keyed(d, w); ok(f"{name}: a vault is made", says(d, "Lock", 30), seen(d)); time.sleep(2); d.tap("Lock"); a.terminate(); a.wait(); a = begin(); ok(f"{name}: after another start it is there", says(d, "Unlock", 25), seen(d)); time.sleep(1)
        d.tap("Unlock"); d.files(w + "/keys/picture.png"); d.tap("Choose your key"); d.tap("Vault name", t=40); d.type(vault.NAME); d.tap("Open"); ok(f"{name}: and opens", says(d, "Lock", 40), seen(d)); d.look(f"/tmp/fresh-{name}-open.png")
    except Exception as e: ok(f"{name}: it ran to its end", False, (repr(e)[:400], seen(d)))
    a.terminate(); a.wait(); d.close()
case("no-folders"); case("named-folder", "XDG_DATA_HOME=~/data/not/there"); case("named-near", "XDG_DATA_HOME=~/mydata")
shutil.rmtree(W, True); print(f"{sum(done)} of {len(done)}"); sys.exit(not all(done))
