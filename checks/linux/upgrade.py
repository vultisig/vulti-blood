"""An installed Linux app taken over by a newer package: a vault and a login made with the one that is installed in ROOT, the package's own upgrade there, and the same vault opened
by what is installed then. As root.
  /usr/bin/python3.12 upgrade.py ROOT OLD NEW     ROOT: a clean system to install in (debootstrap), and nowhere else. OLD, NEW: both .deb (by apt) or both .rpm (by rpm)"""
import os, shutil, subprocess as sp, sys, tempfile, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); ROOT, OLD, NEW = map(os.path.abspath, sys.argv[1:4]); W = tempfile.mkdtemp(prefix="vup"); I = ROOT + "/opt/vulti-blood"; DEB = OLD.endswith(".deb")
assert os.path.isfile(ROOT + "/etc/debian_version") and ROOT != "/" and not os.path.exists(I), "ROOT has to be a clean system without the app"
sys.argv = [sys.argv[0], I, W]; import vault; from desk import Desk
done = []
def ok(name, good, saw=""): done.append(bool(good)); print(("PASS " if good else "FAIL ") + name + ("" if good else f": {saw!r}"), flush=True)
def inside(*a): return sp.run(["chroot", ROOT, "env", "DEBIAN_FRONTEND=noninteractive", *a], capture_output=True, text=True)
def put(p):
    shutil.copy(p, ROOT + "/root/"); n = "/root/" + os.path.basename(p); r = inside("apt-get", "install", "-y", n) if DEB else inside("rpm", "-U", "--nodeps", n); os.remove(ROOT + n); return r
def version(): return (inside("dpkg-query", "-W", "-f", "${Version}", "vulti-blood") if DEB else inside("rpm", "-q", "--qf", "%{VERSION}-%{RELEASE}", "vulti-blood")).stdout
try:
    r = put(OLD); was = version(); ok(f"installed: {was}", r.returncode == 0 and os.path.exists(I + "/bin/vulti-blood"), r.stderr[-300:])
    vault.make(); made = not vault.Bad.any; ok("a vault and a login, by the installed one", made)
    r = put(NEW); now = version(); ok(f"taken over as an upgrade: {was} to {now}", r.returncode == 0 and now != was and (not DEB or "1 upgraded" in r.stdout), (r.stdout[-300:], r.stderr[-300:]))
    d = Desk("x11", keep=W + "/made"); d.person(True); d.reader(); a = d.app(I + "/bin/vulti-blood"); ok("the new one starts, and knows the vault", vault.says(d, "Unlock", 25), vault.seen(d)); shown = [n for _, n in vault.seen(d) if n.startswith("Version")]; print("     ", shown); time.sleep(1)
    vault.unlock(d); ok("it opens, with the login in it", vault.says(d, f"amber.example, {vault.USER}", 40), vault.seen(d)); d.tap(f"amber.example, {vault.USER}"); d.tap("Copy password"); time.sleep(.5); ok("and its password", d.pasted() == vault.PASS); d.tap("Back"); d.tap("Lock"); ok("and locks", vault.says(d, "Unlock")); a.terminate(); a.wait(); d.close()
finally:
    inside(*(("apt-get", "purge", "-y", "vulti-blood") if DEB else ("rpm", "-e", "vulti-blood"))); ok("removed again", not os.path.exists(I)); shutil.rmtree(W, True)
print(f"{sum(done)} of {len(done)}"); sys.exit(not all(done))
