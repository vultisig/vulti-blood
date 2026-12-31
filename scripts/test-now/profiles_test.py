#!/usr/bin/env python3
"""profiles.py on any machine with openssl: made-up profiles and certificates, and a made-up `security` and `system_profiler` that hand them out. python3 profiles_test.py"""
import datetime, hashlib, os, plistlib, subprocess, sys, tempfile
from pathlib import Path
here = Path(__file__).resolve().parent; w = Path(tempfile.mkdtemp()); T = "243DQ8379V"; I = "org.vulti.blood"; bad = 0
def cert(name, team):
    subprocess.run(["openssl", "req", "-x509", "-newkey", "rsa:2048", "-nodes", "-keyout", w / "k", "-out", w / f"{name}.pem", "-days", "9", "-subj", f"/CN=Apple Development: {name}/OU={team}"], check=True, capture_output=True)
    return subprocess.run(["openssl", "x509", "-in", w / f"{name}.pem", "-outform", "DER"], check=True, capture_output=True).stdout
one, two, other = cert("one", T), cert("two", T), cert("other", "AAAAAAAAAA")
sha = lambda b: hashlib.sha1(b).hexdigest().upper()
(w / "bin").mkdir()
names = {"one": one, "two": two, "other": other}
(w / "ids").write_text("".join(f'  {i}) {sha(c)} "Apple Development: {n}"\n' for i, (n, c) in enumerate(names.items(), 1)))
(w / "bin/security").write_text(f"""#!/bin/sh
case $1 in cms) cat "$4" ;; find-identity) cat {w}/ids ;; find-certificate) n=${{5#Apple Development: }}; cat "{w}/$n.pem" ;; *) echo "asked for $1" >> {w}/other; exit 1 ;; esac
""")
(w / "bin/system_profiler").write_text("#!/bin/sh\necho '      Provisioning UDID: 00006000-0000000000000001'\n")
for f in (w / "bin").iterdir(): f.chmod(0o755)
def profile(name, id, certs=(one,), days=30, auto=True, groups=(T + ".*",), devices=("00006000-0000000000000001",), platform="OSX"):
    d = w / "p"; d.mkdir(exist_ok=True); f = d / f"{name}.provisionprofile"
    e = {"com.apple.application-identifier": f"{T}.{id}", "keychain-access-groups": list(groups)}
    if auto: e["com.apple.developer.authentication-services.autofill-credential-provider"] = True
    f.write_bytes(plistlib.dumps({"Platform": [platform], "ExpirationDate": datetime.datetime.now() + datetime.timedelta(days=days), "DeveloperCertificates": list(certs), "ProvisionedDevices": list(devices), "Entitlements": e})); return f
def case(what, want, *more, made=(), ok=True, says=""):
    global bad
    for f in (w / "p").glob("*") if (w / "p").exists() else []: f.unlink()
    given = [str(m()) if callable(m) else m for m in more]
    for m in made: profile(*m[0], **m[1])
    r = subprocess.run([sys.executable, here / "profiles.py", T, I, w / "out", *given, w / "p"], capture_output=True, text=True, env={**os.environ, "PATH": f"{w / 'bin'}:{os.environ['PATH']}"})
    got = {n.split(".")[0] for n in ("app.provisionprofile", "autofill.provisionprofile", "sign") if (w / "out" / n).exists()} if r.returncode == 0 else None
    good = (r.returncode == 0) == ok and (not ok or got == set(want.split())) and says in r.stdout + r.stderr and "00006000" not in r.stdout
    print(("ok   " if good else "FAIL ") + what); bad += not good
    if not good: print(r.stdout, r.stderr, got)
P = lambda *x, **k: (x, k)
A, F = P("a", I), P("f", I + ".autofill")
case("nothing there", "", says="MISSING: a macOS development profile for org.vulti.blood (")
case("both", "app autofill sign", made=[A, F], says="both are here")
case("the app's alone", "app sign", made=[A], says="MISSING: a macOS development profile for org.vulti.blood.autofill")
case("AutoFill's alone is of no use", "", made=[F], says="MISSING: a macOS development profile for org.vulti.blood (")
case("no certificate in both", "app sign", made=[A, P("f", I + ".autofill", certs=(two,))], says="no certificate is in both")
case("the certificate that both have", "app autofill sign", made=[P("a", I, certs=(one, two)), P("f", I + ".autofill", certs=(two,))])
if (w / "out/sign").read_text().strip() != sha(two): print("FAIL the wrong certificate"); bad += 1
case("run out", "", made=[P("a", I, days=-1)], says="it ran out on")
case("another Mac's", "", made=[P("a", I, devices=("x",))], says="this Mac is not in it")
case("without AutoFill the app would be ended at its start", "", made=[P("a", I, auto=False)], says="AutoFill is not allowed")
case("another keychain group", "", made=[P("a", I, groups=(T + ".org.other",))], says="keychain group")
case("a certificate without its key here", "", made=[P("a", I, certs=(b"x",))], says="no certificate in it")
case("another team's certificate", "", made=[P("a", I, certs=(other,))], says="no certificate in it")
case("the iPhone's", "", made=[P("a", I, platform="iOS")], says="not for macOS")
case("the trial's, the released app's", "", made=[P("a", I + ".try"), P("b", "org.vulti.app")])
case("the one that fits out of three", "app autofill sign", made=[P("a", I, days=-1), P("b", I), F])
case("one given by hand that does not fit", "", "--app", lambda: profile("../given", I, days=-1), ok=False, says="ran out")
case("one given by hand", "app sign", "--app", lambda: profile("../given", I))
case("AutoFill's given as the app's", "", "--app", lambda: profile("../given", I + ".autofill"), ok=False)
if (w / "other").exists(): print("FAIL something else was asked of security:", (w / "other").read_text()); bad += 1
sys.exit(bad and f"{bad} wrong")
