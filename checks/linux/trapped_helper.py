"""The browsers' helper of the package fails by itself with a login in its hands: no core file, nothing of a value on its standard error, and the app and its vault go on.
  /usr/bin/python3.12 trapped_helper.py TRAP INSTALLED VAULT     TRAP: a package built with the release's flags and one line more in native_host.blood, of no branch: once the app has answered a
  message of the host trapnow.example it reads beyond the end of an empty list. INSTALLED: the package itself. VAULT: the folder of vault.py, of which a copy is used. Test words alone, no network"""
import json, os, pty, resource, struct, subprocess as sp, sys, threading, time
TRAP = os.path.abspath(sys.argv[1]); sys.argv[1:] = sys.argv[2:]; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from daily import *
HOST = TRAP + "/bin/vulti-native-host"; APP = __import__("daily").APP = TRAP + "/bin/vulti-blood"; CWD = W + "/cwd"; os.makedirs(CWD)
free = lambda: resource.setrlimit(resource.RLIMIT_CORE, (resource.RLIM_INFINITY, resource.RLIM_INFINITY))
def cores(): return sorted({os.path.join(r, f) for top in (W, d.T) for r, _, fs in os.walk(top) for f in fs if f == "core" or f.startswith("core.")})
def say(o, err): b = json.dumps(o).encode(); r = sp.run([HOST], input=struct.pack("=I", len(b)) + b, env=d.env, cwd=CWD, stdout=sp.PIPE, stderr=err, preexec_fn=free, timeout=30); return r.returncode, r.stdout
def both(user, pw):
    """Once with its standard error in a file, as a browser's goes to a journal, once in a terminal."""
    f = open(W + "/said", "w+b"); end, out = say({"type": "save", "host": "trapnow.example", "username": user, "password": pw}, f); f.seek(0); yield "a file", end, out, f.read()
    m, s = pty.openpty(); end, out = say({"type": "save", "host": "trapnow.example", "username": user, "password": pw}, s); os.close(s); got = b""
    try:
        while b := os.read(m, 4096): got += b
    except OSError: pass
    yield "a terminal", end, out, got
U, P = "kim-of-the-helper", "Test-7!helper lamp"
c = sp.Popen(["sleep", "60"], cwd=CWD, preexec_fn=free); time.sleep(.3); c.send_signal(11); c.wait(); ok("-", "another program that fails here does leave a core", cores()); [os.remove(x) for x in cores()]
a = start(); unlock(); home(); end, out = say({"type": "status"}, sp.DEVNULL); ok("-", "the helper is heard", end == 0 and b'"ok":true' in out, (end, out))
for where, end, out, got in both(U, P):
    t = got.decode("utf-8", "replace"); print(f"      {where}: ended with {end}, answered {len(out)} bytes, wrote {len(got)}:", repr(t[:300]))
    ok("-", f"{where}: it failed by itself", end not in (0, None), end); ok("-", f"{where}: no core file", not cores(), cores()); ok("-", f"{where}: nothing of the login", not [x for x in (U, P, "trapnow", "Test-", NAME) if x in t], "something of it")
ok("-", "the app goes on", a.poll() is None and bool(d.there("Lock", None, 3))); end, out = say({"type": "status"}, sp.DEVNULL); ok("-", "and hears the next one", end == 0 and b'"ok":true' in out, (end, out)); a.terminate(); a.wait(20)
__import__("daily").APP = os.path.abspath(sys.argv[1]) + "/bin/vulti-blood"; a = start(); unlock(); ok("-", "the vault opens afterwards", bool(d.there("Lock"))); ok("-", "and has the login that the app had taken", has(f"trapnow.example, {U}")); a.terminate()
d.close(); shutil.rmtree(W, True); print(f"{sum(g for _, g in done)} of {len(done)}"); sys.exit(not all(g for _, g in done))
