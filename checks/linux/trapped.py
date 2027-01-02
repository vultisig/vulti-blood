"""The packaged app fails by itself over an open vault: no core file, nothing of a value on its standard error, and the vault opens afterwards.
  /usr/bin/python3.12 trapped.py TRAP INSTALLED VAULT     TRAP: a package built with the release's flags and two lines more, of no branch: each reads beyond the end of an empty list, in main.blood
  where "trapnow" stands in Search, in jobs.blood (`.Save`, beside the window) where the vault has a login of trapnow.example. INSTALLED: the package itself. VAULT: the folder of vault.py, of which a copy is used. Test words alone, no network"""
import os, resource, signal, sys
TRAP = sys.argv[1] + "/bin/vulti-blood"; sys.argv[1:] = sys.argv[2:]; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from daily import *
import pty, subprocess as sp, threading
SITE, USER_, PW = "larch.example", "bob-in-the-larch", "Test-6!larch lamp"; CWD = W + "/cwd"; os.makedirs(CWD)
free = lambda: resource.setrlimit(resource.RLIMIT_CORE, (resource.RLIM_INFINITY, resource.RLIM_INFINITY))
def cores(): return sorted({os.path.join(r, f) for top in (W, d.T) for r, _, fs in os.walk(top) for f in fs if f == "core" or f.startswith("core.")})
c = sp.Popen(["sleep", "60"], cwd=CWD, preexec_fn=free); time.sleep(.3); c.send_signal(signal.SIGSEGV); c.wait(); ok("-", "another program that fails here does leave a core", cores(), c.returncode)
for x in cores(): os.remove(x)
def run(kind):
    """Its end, and what it wrote: to a file, as a desktop's journal takes it, or to a terminal."""
    said = []
    if kind == "terminal":
        m, s = pty.openpty(); a = sp.Popen(["unshare", "--net", TRAP], env=d.env, cwd=CWD, stdout=s, stderr=s, preexec_fn=free); os.close(s)
        def read():
            try:
                while b := os.read(m, 4096): said.append(b)
            except OSError: pass
        threading.Thread(target=read, daemon=True).start()
    else: f = open(W + "/said", "w+b"); a = sp.Popen(["unshare", "--net", TRAP], env=d.env, cwd=CWD, stdout=f, stderr=f, preexec_fn=free)
    d.kids.append(a); d.there("Unlock", None, 25); time.sleep(1.2); unlock()
    if kind == "terminal": login(SITE, USER_, PW); home()
    if kind == "beside the window":
        d.tap("Add"); d.tap("Login", role="menu item"); d.tap("Site"); d.type("trapnow.example"); fill("Username", USER_); fill("Password", PW); d.tap("Save")
    else: d.tap("Search"); d.type("trapnow")
    try: a.wait(15)
    except sp.TimeoutExpired: pass
    time.sleep(.5); out = b"".join(said) if kind == "terminal" else open(W + "/said", "rb").read(); return a.poll(), out
for kind in ("terminal", "file", "beside the window"):
    end, out = run(kind); t = out.decode("utf-8", "replace"); print(f"      {kind}: ended with {end}, {len(out)} bytes:", repr(t[-400:]))
    ok("-", f"{kind}: it failed by itself", end not in (None, 0), end); ok("-", f"{kind}: no core file", not cores(), cores())
    ok("-", f"{kind}: nothing of the vault, of its name or of what was typed", not [x for x in (SITE, USER_, PW, NAME, "trapnow", "example", "Test-", "mail.") if x in t], t[:300])
a = start(); unlock(); ok("-", "the vault opens afterwards", d.there("Lock")); ok("-", "without the login whose save failed", not d.there("trapnow.example, " + USER_, None, 1)); d.tap(f"{SITE}, {USER_}"); d.tap("Copy password"); time.sleep(.6); ok("-", "with what was saved before the first failure", d.pasted() == PW, "another one"); a.terminate()
d.close(); shutil.rmtree(W, True); print(f"{sum(g for _, g in done)} of {len(done)}"); sys.exit(bad > 0)
