"""The breach check of the running Linux app, against a server on this computer that answers as Have I Been Pwned does, and as it should not (web_stand.py).
  /usr/bin/python3.12 web.py INSTALLED VAULT [x11|wayland]     VAULT: the folder of vault.py, of which a copy is used
The app runs in an empty network, and sees a hosts file and a list of trusted roots of its own; nothing in the app knows of the test. No public address is reached."""
import hashlib, os, re, shutil, subprocess as sp, sys, tempfile, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from desk import Desk, PYTHON
APP, VAULT, HOW = sys.argv[1] + "/bin/vulti-blood", sys.argv[2], (sys.argv[3:] or ["x11"])[0]; W = tempfile.mkdtemp(prefix="vweb"); bad = 0; HOST = "api.pwnedpasswords.com"; S = W + "/stand"
def ok(name, good, saw=""):
    global bad; bad += not good; print(("PASS " if good else "FAIL ") + name + ("" if good else f": {saw!r}"), flush=True)
def make(folder):
    """A CA of this test, one nobody trusts, and the certificates by them."""
    os.makedirs(folder + "/ranges"); run = lambda *a: sp.run(a, check=True, capture_output=True, cwd=folder)
    for ca in ("ca", "ca2"): run("openssl", "req", "-x509", "-newkey", "ec", "-pkeyopt", "ec_paramgen_curve:P-256", "-nodes", "-days", "2", "-subj", f"/CN=test {ca}", "-keyout", ca + ".key", "-out", ca + ".crt", "-addext", "keyUsage=critical,keyCertSign")
    for n, ca, name, more in (("good", "ca", HOST, ()), ("other", "ca2", HOST, ()), ("name", "ca", "example.org", ()), ("old", "ca", HOST, ("-not_before", "20250101000000Z", "-not_after", "20250201000000Z"))):
        run("openssl", "req", "-newkey", "ec", "-pkeyopt", "ec_paramgen_curve:P-256", "-nodes", "-subj", "/CN=" + name, "-keyout", n + ".key", "-out", n + ".csr"); open(f"{folder}/ext", "w").write(f"subjectAltName=DNS:{name},DNS:vulti.org\nextendedKeyUsage=serverAuth\nbasicConstraints=CA:FALSE\n" if n != "name" else f"subjectAltName=DNS:{name}\nextendedKeyUsage=serverAuth\nbasicConstraints=CA:FALSE\n")
        if more:
            open(folder + "/db", "w").close(); open(folder + "/serial", "w").write("01"); open(folder + "/conf", "w").write("[ca]\ndefault_ca=c\n[c]\ndatabase=db\nserial=serial\nnew_certs_dir=.\ndefault_md=sha256\npolicy=p\n[p]\ncommonName=supplied\n")
            run("openssl", "ca", "-batch", "-config", "conf", "-cert", ca + ".crt", "-keyfile", ca + ".key", "-in", n + ".csr", "-out", n + ".crt", "-extfile", "ext", "-startdate", "20250101000000Z", "-enddate", "20250201000000Z", "-notext")
        else: run("openssl", "x509", "-req", "-in", n + ".csr", "-CA", ca + ".crt", "-CAkey", ca + ".key", "-CAcreateserial", "-days", "1", "-extfile", "ext", "-out", n + ".crt")
        open(f"{folder}/{n}.pem", "w").write(open(f"{folder}/{n}.key").read() + open(f"{folder}/{n}.crt").read())
    open(folder + "/hosts", "w").write(f"127.0.0.1 localhost {HOST} vulti.org\n"); open(folder + "/roots", "w").write(open("/etc/ssl/certs/ca-certificates.crt").read() + open(folder + "/ca.crt").read())
def inside(folder, *app):
    """The words that start `app` beside the server, in the network that Desk.app makes."""
    here = os.path.dirname(os.path.abspath(__file__))
    return ("unshare", "-m", "sh", "-c", f'mount --bind {folder}/hosts /etc/hosts; mount --bind {folder}/roots /etc/ssl/certs/ca-certificates.crt; {PYTHON} -I {here}/web_stand.py {folder} & P=$!; sleep 1; "$@"; kill $P', "sh", *app)
def sha(p): return hashlib.sha1(p.encode()).hexdigest().upper()
if __name__ == "__main__":
    shutil.copytree(VAULT, W, dirs_exist_ok=True, ignore=lambda _, f: [x for x in f if x.endswith((".sock", "-x11", "-wayland"))]); make(S); P = sha("Test-1!amber lamp")
    open(f"{S}/ranges/{P[:5]}", "w").write(f"{'0' * 34}1:0\r\n{P[5:]}:37\r\n"); mode = lambda m: open(S + "/mode", "w").write(m); mode("good"); asked = lambda: open(S + "/asked.log").read().splitlines() if os.path.exists(S + "/asked.log") else []
    came = lambda: len(open(S + "/came.log").read().splitlines()) if os.path.exists(S + "/came.log") else 0
    d = Desk(HOW, keep=W + "/made"); d.person(True); d.reader(); names = lambda: [n["name"] for n in d.tree()]; says = lambda n, t=8: bool(d.there(n, None, t))
    def seen(t, s=8):
        end = time.time() + s
        while time.time() < end:
            if any(t in n for n in names()): return True
            time.sleep(.2)
        return False
    a = d.app(*inside(S, APP)); HALF = "Breach check incomplete"
    try:
        d.there("Unlock", None, 25); time.sleep(1.5); d.tap("Unlock"); d.files(W + "/keys/picture.png"); d.tap("Choose your key"); d.tap("Vault name", t=40); d.type("blood test one"); d.tap("Open"); says("Lock", 40); time.sleep(2)
        ok("off by default: nothing is asked", came() == 0, asked())
        row = [n for n in names() if n.startswith("Password health")]; print("     ", row); d.tap(row[0]); ok("the page says that the check is off", seen("Turn on the breach check in Settings."), names()); d.tap("Back")
        def switch(): d.tap("Settings"); d.tap("Password health"); d.tap("Check for breached passwords"); time.sleep(2); d.tap("Back"); d.tap("Done")
        switch(); ok("on: five digits of the hash are asked for, padded, and nothing else is said", asked() == [f"{HOST} /range/{P[:5]} padding=true agent=Vulti rest=[]"], asked())
        page = lambda: d.tap([n for n in names() if n.startswith("Password health")][0]); page(); ok("the login is under Breached, with the count", seen("Seen 37 times in leaked password lists") and seen("Breached (1)") and says("1 of 1 logins", 1), names()); d.look("/tmp/web-page.png"); ok("and the check is whole", not seen(HALF, .5), names()); d.tap("Back")
        for m, what, reaches in (("busy", "503", True), ("away", "a redirect", True), ("long", "more than 1 MiB", True), ("cut", "a reply cut short", True), ("other", "a certificate of a CA that is not trusted", False), ("name", "a certificate for another name", False), ("old", "a certificate that is over", False), ("tls12", "TLS 1.2 alone", False)):
            switch(); mode(m); n, c = len(asked()), came(); switch(); page(); got = asked()[n:]
            ok(f"{what}: the check says that it is incomplete", seen(HALF) and came() > c, (names(), got)); ok(f"{what}: " + ("asked once, not again" if reaches else "the hash is not sent"), len(got) == (1 if reaches else 0), got); ok(f"{what}: no count is shown", not seen("Seen 37", .3))
            if m == "tls12": mode("chunks"); d.tap("Try again"); ok("Try again, and the server is well: the count, and no warning", seen("Seen 37 times") and not seen(HALF, .5), names())
            d.tap("Back"); mode("good")
        # A server that never answers: the app goes on, and Lock lets go of it.
        switch(); mode("hang"); switch(); t = time.time(); d.files(); d.tap("Add"); d.tap("Login"); ok("a server that says nothing holds up nothing", says("Site", 3) and time.time() - t < 4); d.key("Escape")
        if says("Discard", 1): d.tap("Discard")
        lines = lambda: sp.run(["sh", "-c", "for p in $(pgrep -x vulti-blood); do nsenter -t $p -n ss -Htnp state established; done | grep vulti-blood"], capture_output=True, text=True).stdout.strip(); was = lines()
        d.tap("Lock"); ok("and it locks", says("Unlock")); time.sleep(1); ok("which lets go of the connection", was and not lines(), (was, lines()))
        ok("no other place was asked", all(x.startswith((HOST + " /range/", "vulti.org /help.json")) for x in asked()), asked())
    except Exception as e: d.look("/tmp/web.png"); ok("ran to its end", False, (repr(e)[:900], names()))
    finally: a.terminate(); a.wait(); sp.run(["pkill", "-f", S]); d.close(); shutil.rmtree(W, True)
    sys.exit(bad > 0)
