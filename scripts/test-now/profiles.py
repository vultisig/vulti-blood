#!/usr/bin/env python3
"""The provisioning profiles that are on this Mac already, and which of them the test build can be made with. For mac.sh. Reads; registers and downloads nothing.

  profiles.py TEAM ID OUT [--app FILE] [--autofill FILE] [--sign SHA1] [--group GROUP] [FILE or FOLDER ...]

Said, for installed.txt: every macOS profile of TEAM for ID or ID.autofill, and why one does not fit. Into the folder OUT: app.provisionprofile and
autofill.provisionprofile, those chosen, and sign, the certificate's SHA-1 that all of them allow. What is missing is not there, and is said in the last lines.
--group: the app and keychain group, where it is not TEAM.ID.shared (release/names.py --say SHARED). --app, --autofill: this one and no other; exit 1 when it does not fit. A profile fits when it is for that very identifier (a team's wildcard cannot carry AutoFill), allows AutoFill
and the keychain group, has not run out, names this Mac, and names a certificate whose key is here. No device's number and no person's name is written."""
import argparse, base64, datetime, hashlib, plistlib, re, shutil, subprocess, sys
from pathlib import Path

p = argparse.ArgumentParser(); p.add_argument("team"); p.add_argument("id"); p.add_argument("out", type=Path)
p.add_argument("--app"); p.add_argument("--autofill"); p.add_argument("--sign"); p.add_argument("--group"); p.add_argument("places", nargs="*")
a = p.parse_args()
AUTOFILL = "com.apple.developer.authentication-services.autofill-credential-provider"
group = a.group or f"{a.team}.{a.id}.shared"

def run(*args, text=True, **k): return subprocess.run(args, capture_output=True, text=text, **k).stdout
def sha1(b): return hashlib.sha1(b).hexdigest().upper()

def mine():
    """The certificates of the team with their keys here."""
    got = []
    for h, name in re.findall(r"\d+\) ([0-9A-F]{40}) \"(Apple Development[^\"]*)\"\s*$", run("security", "find-identity", "-v", "-p", "codesigning"), re.M):
        for pem in re.findall(r"-----BEGIN CERTIFICATE-----.*?-----END CERTIFICATE-----", run("security", "find-certificate", "-a", "-p", "-c", name), re.S):
            if sha1(base64.b64decode("".join(pem.splitlines()[1:-1]))) == h and re.search(r"OU\s*=\s*" + a.team + r"\b", run("openssl", "x509", "-noout", "-subject", input=pem)) and h not in got: got.append(h)
    return got
certs = [c for c in mine() if not a.sign or c == a.sign.upper()]
m = re.search(r"Provisioning UDID:\s*(\S+)", run("system_profiler", "SPHardwareDataType")); here = m and m.group(1)

def judge(f):
    """(which: "app", "autofill" or None, why not: a list, the certificates of ours it allows)"""
    try: d = plistlib.loads(run("security", "cms", "-D", "-i", str(f), text=False))
    except Exception: return None, ["it cannot be read"], []
    e = d.get("Entitlements", {}); app = e.get("com.apple.application-identifier", "")
    which = {f"{a.team}.{a.id}": "app", f"{a.team}.{a.id}.autofill": "autofill"}.get(app)
    if which is None: return None, [f"it is for {app or 'another system'}"], []
    why = []
    if "OSX" not in d.get("Platform", []): why.append("not for macOS")
    if e.get(AUTOFILL) is not True: why.append("AutoFill is not allowed in it")
    if not any(g == group or g.endswith("*") and group.startswith(g[:-1]) for g in e.get("keychain-access-groups", [])): why.append(f"not for the keychain group {group}")
    end = d.get("ExpirationDate")
    if end is None or end <= datetime.datetime.now(datetime.timezone.utc).replace(tzinfo=None): why.append(f"it ran out on {end:%Y-%m-%d}" if end else "it has no date")
    if not d.get("ProvisionsAllDevices") and here and here not in d.get("ProvisionedDevices", []): why.append("this Mac is not in it")
    ours = [c for c in certs if c in {sha1(bytes(x)) for x in d.get("DeveloperCertificates", [])}]
    if not ours: why.append("no certificate in it has its key on this Mac")
    return which, why, ours

a.out.mkdir(parents=True, exist_ok=True)
print(f"== profiles on this Mac for {a.id} and {a.id}.autofill; {len(certs)} Apple Development certificate(s) of {a.team} with a key here" + ("" if here else "; this Mac's number for profiles is not known, so it was not compared"))
fit, seen = {"app": [], "autofill": []}, set()
def look(f, only=None):
    b = Path(f).read_bytes()
    if only is None and sha1(b) in seen: return
    seen.add(sha1(b)); which, why, ours = judge(f)
    if only and which != only: why = why or [f"it is for the {which}"]; which = None
    if only and (why or which is None): print(f"{f}: does not fit: {'; '.join(why)}"); sys.exit(f"profiles: the one given for {only} does not fit: {'; '.join(why)}")
    if which is None: return
    print(f"{which}: {f}: {'does not fit: ' + '; '.join(why) if why else 'fits'}")
    if not why: fit[which].append((Path(f), ours))
for which in ("app", "autofill"):
    if getattr(a, which): look(getattr(a, which), which)
for place in map(Path, a.places):
    files = [place] if place.is_file() else sorted(place.glob("*.provisionprofile")) if place.is_dir() else []
    for f in files:
        # One that was named by hand is the only one of its kind.
        before = {k: list(v) for k, v in fit.items()}; look(f)
        for k in fit:
            if getattr(a, k): fit[k] = before[k]
# Both with one certificate, else the app's alone: AutoFill is of no use without it.
best = next(((x, y, c) for x, xs in fit["app"] for y, ys in fit["autofill"] for c in xs if c in ys), None) or next(((x, None, xs[0]) for x, xs in fit["app"]), None)
for n in ("app.provisionprofile", "autofill.provisionprofile", "sign"): (a.out / n).unlink(missing_ok=True)
if best:
    x, y, c = best
    shutil.copy(x, a.out / "app.provisionprofile"); (a.out / "sign").write_text(c + "\n")
    if y: shutil.copy(y, a.out / "autofill.provisionprofile")
wanted = "AutoFill Credential Provider, App Groups, Keychain Sharing; this Mac and its Apple Development certificate in it"
if not best: print(f"MISSING: a macOS development profile for {a.id} ({wanted}). Left out: Safari's extension, AutoFill, the installed app's vault and keys")
if best and not best[1]:
    print(f"MISSING: a macOS development profile for {a.id}.autofill ({wanted})" + (". One fits, but no certificate is in both" if fit["autofill"] else "") + ". Left out: AutoFill")
if best and best[1]: print("both are here: Safari's extension and AutoFill can be built")
