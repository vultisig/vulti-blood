"""The packaged app where a start takes minutes (another processor's program under qemu): the window, an unlock, a save, another unlock.
  /usr/bin/python3.12 slowly.py INSTALLED VAULT [TIMES [THEN]]     VAULT: the folder of vault.py, of which a copy is used. TIMES: how much longer than elsewhere each wait may be (20).
  THEN: an INSTALLED that runs here by itself; it opens afterwards what the slow one wrote. Test words alone, no network"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); import desk
TIMES, THEN = float((sys.argv[3:] or ["20"])[0]), sys.argv[4:]; sys.argv[3:] = ["x11"]
there, tap, wait = desk.Desk.there, desk.Desk.tap, desk.Desk.wait
desk.Desk.there = lambda s, n, role=None, t=12: there(s, n, role, t * TIMES); desk.Desk.tap = lambda s, n, role=None, t=12: tap(s, n, role, t * TIMES); desk.Desk.wait = lambda s, f, what, t=15: wait(s, f, what, t * TIMES)
import daily; from daily import *
SITE, PW = "larch.example", "Test-6!larch lamp"
def last(): time.sleep(1); return d.pasted() if hasattr(d, "pasted") else d.run("xclip", "-o", "-selection", "clipboard").stdout
def opened(what):
    t = time.time(); unlock(); ok("-", f"{what}: the vault opens", d.there("Lock", None, 5), None); print(f"      {time.time() - t:.0f} s")
def whole():
    r = d.there(SITE + ", bob", None, 5); ok("-", "the login is in the list", r); d.tap(SITE + ", bob"); d.tap("Copy password"); time.sleep(min(TIMES, 6)); ok("-", "with its password", last() == PW, "another one"); home()
try:
    t = time.time(); a = start(); ok("-", "the window is there", d.there("Unlock", None, 1)); print(f"      {time.time() - t:.0f} s"); opened("the first time"); d.look(W + "/open.png"); shutil.copy(W + "/open.png", "/tmp/slowly.png")
    login(SITE, "bob", PW); home(); whole(); d.tap("Lock"); d.there("Unlock"); opened("after a lock"); whole(); a.terminate(); a.wait(60)
    print("     ", [x for x in open(d.T + "/err").read().split("\n") if "vulti" in x.lower() or "panic" in x.lower() or "trap" in x.lower()][:5])
    if THEN: TIMES = 1; daily.APP = THEN[0] + "/bin/vulti-blood"; a = d.app(daily.APP); d.there("Unlock", None, 25); opened("the other program"); whole(); a.terminate()
except Exception as e: ok("-", "ran to its end", False, (repr(e)[:300], names()))
d.close(); shutil.rmtree(W, True); print(f"{sum(g for _, g in done)} of {len(done)}"); sys.exit(daily.bad > 0)
