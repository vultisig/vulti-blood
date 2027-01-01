"""The running Linux app on a disk that is full: a save, an unlock, a Get and a locked Add with no room, with room for a part of it, and with room again.
  /usr/bin/python3.12 full.py INSTALLED VAULT [x11|wayland] [scene ...]     As root: the app's folder is a small disk of its own (tmpfs). VAULT: the folder of vault.py, of which a copy is used.
  Test words alone, no network"""
from daily import *
import daily, subprocess
HOME = W + "/made/data/vulti-blood"; KEEP = {"amber.example": "Test-1!amber lamp", "birch.example": "Birch pass 5!"}
shutil.move(HOME, W + "/was"); os.mkdir(HOME); subprocess.run(["mount", "-t", "tmpfs", "-o", "size=24m,mode=700", "tmpfs", HOME], check=True); subprocess.run(["cp", "-a", W + "/was/.", HOME], check=True)
BALLAST = HOME + "/.ballast"
def free(): s = os.statvfs(HOME); return s.f_bavail * s.f_frsize
def leave(n):
    """Fills the disk until `n` bytes are left."""
    room()
    with open(BALLAST, "wb") as f:
        while free() > n: f.write(b"\0" * min(4096, free() - n)); f.flush()
def room():
    if os.path.exists(BALLAST): os.remove(BALLAST)
def said(): return [x for x in names() if any(w in x.lower() for w in ("could not", "couldn't", "no space", "full", "not saved", "room", "not added", "not written"))]
def calm():
    """Whatever sheet or form is up is left, and nothing of it is kept."""
    for _ in range(6):
        if d.there("Lock", None, .4) and d.there("Settings", None, .2): return
        b = next((x for x in ("OK", "Done", "Cancel", "Discard", "Back", "Close") if d.there(x, None, .2)), None); d.tap(b) if b else d.key("Escape"); time.sleep(.5)
def password(site): d.tap(row(site)); d.tap("Copy password"); time.sleep(.35); return d.pasted()
def whole(what):
    """After another start, with room: the vault opens, and has what it had."""
    global a; room(); a.kill(); a.wait(); a = d.app(APP); d.there("Unlock", None, 30); time.sleep(1.5)
    if d.there("OK", None, .5): d.tap("OK"); time.sleep(.4)
    unlock(); calm(); got = {}
    for s in KEEP: got[s] = password(s); home()
    ok("M", f"{what}: after another start the vault opens with every login", got == KEEP, {k: v == KEEP[k] for k, v in got.items()})
def one(left):
    """A save with `left` bytes of room: it is told, or it is there."""
    global cedar; to = f"cedar {left}"; d.tap(row("cedar.example")); d.tap("Edit"); fill("Password", to); leave(left); d.tap("Save"); time.sleep(3); told = said(); calm(); open_ = says("Lock", 2); room(); time.sleep(.5); whole(f"{left} bytes left"); got = password("cedar.example"); home()
    good = got == to or (got == cedar and told); ok("M", f"{left} bytes left: the save is {'there' if got == to else 'refused, and it says so'}", good and open_, (got == to, got == cedar, told, open_)); print("      it said:", told[:2]); cedar = got
def saves():
    for n in (0, 4096, 20480, 65536, 200704, 1048576): one(n)
def again():
    """Refused, then room: the same form is saved."""
    global cedar; d.tap(row("cedar.example")); d.tap("Edit"); fill("Password", "cedar again"); leave(0); d.tap("Save"); time.sleep(3); told = said(); ok("M", "refused with no room, and told", bool(told), names()); room()
    if d.there("OK", None, .5): d.tap("OK"); time.sleep(.4)
    still = d.there("Save", None, 1); ok("M", "the form is there still, with what was typed", bool(still)); d.tap("Save") if still else None; time.sleep(2.5); calm(); got = password("cedar.example"); ok("M", "with room again the same form is saved", got == "cedar again", got == "cedar again"); cedar = got; home()
def locked():
    lock(); leave(0); get("birch"); n = names(); ok("M", "Get with no room: refused, for its limit cannot be kept", any("Too many tries" in x for x in n) and "bob" not in repr(n), n); d.tap("OK"); time.sleep(.4)
    room(); get("birch"); ok("M", "and at once again with room", says("bob")); d.tap("Copy password"); time.sleep(.4); ok("M", "the right password", d.pasted() == KEEP["birch.example"]); leave(0)
    if d.there("Clear", None, .4): d.tap("Clear")
    d.tap("Add"); d.tap("Login", role="menu item"); d.tap("Site"); d.type("www.dogwood.example"); fill("Username", "dee"); fill("Password", "pw dog 1"); d.tap("Save"); time.sleep(2.5); n = names(); told = said(); kept = any("Saved" in x for x in n); ok("M", "a locked Add with no room is refused, and told", told and not kept, n); print("      it said:", told[:2])
    for _ in range(5):
        if d.there("Get", None, .4) and d.there("Unlock", None, .2): break
        b = next((x for x in ("OK", "Cancel", "Discard", "Done") if d.there(x, None, .2)), None); d.tap(b) if b else d.key("Escape"); time.sleep(.5)
    unlock(); time.sleep(1.5); told = said(); print("      an unlock with no room says:", told[:2]); d.tap("OK") if d.there("OK", None, .3) else None; ok("M", "an unlock with no room opens the vault", says("Lock", 3) and row("amber.example"), names()); got = password("amber.example"); ok("M", "and its logins can be read", got == KEEP["amber.example"]); home(); whole("used with no room")
def alike():
    """What is said on a full disk, step by step, in the vault and in its decoy: the same, or it tells one from the other."""
    for s in KEEP: d.tap(row(s)); d.tap("Show in decoy"); time.sleep(.6); home()
    lock(); heard = []
    for who in (None, "some other name"):
        h = []; heard.append(h)
        def hear(): time.sleep(2.2); e = d.there("OK", None, .2); h.append([x for x in names() if x not in ("Vulti", "software key", "Error", "OK")][0] if e else ""); d.tap("OK") if e else None; time.sleep(.4)
        for late in (False, True):
            room(); late or leave(0); unlock(who); time.sleep(2); late and leave(0); hear()
            for s in ("amber.example", "birch.example", "amber.example"): d.tap(row(s)); hear(); home()
            lock(); hear()
        room()
    ok("M", "on a full disk the vault and its decoy say the same, step by step", heard[0] == heard[1], heard); print("      ", heard[0]); unlock()
a = start(); unlock(); login("www.birch.example", "bob", KEEP["birch.example"]); home(); login("www.cedar.example", "cy", "cedar 0"); home(); cedar = "cedar 0"
try:
    for f in [f for f in (saves, again, locked, alike) if not ONLY or f.__name__ in ONLY]: print("--", f.__name__, flush=True); f()
except Exception as e: d.look("/tmp/full.png"); ok("-", "it ran to its end", False, (repr(e)[:300], names()))
finally: a.kill(); a.wait(); d.close(); subprocess.run(["umount", "-l", HOME]); shutil.rmtree(W, True)
print(f"{sum(g for _, g in done)} of {len(done)}"); sys.exit(daily.bad > 0)
