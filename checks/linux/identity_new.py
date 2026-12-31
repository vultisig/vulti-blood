#!/usr/bin/env python3.12
"""An identity of the network's that the app makes itself, kept in GNOME's own keyring and used again.     identity_new.py INSTALLED RELAY
RELAY: relay/main.go, built with the go.mod of checks/net/derp. As root: all of it runs in a network that has nothing but itself, where every address is this
computer's, so the built-in relays' names lead to RELAY and nothing can go out; and with files of its own in the place of the hosts and the roots."""
import datetime, ipaddress, json, os, subprocess as sp, sys, tempfile, time
if os.environ.get("VB_INSIDE") != "1":
    os.environ["VB_INSIDE"] = "1"; os.execvp("unshare", ["unshare", "--net", "--mount", sys.executable, *sys.argv])
from cryptography import x509
from cryptography.x509.oid import ExtendedKeyUsageOID, NameOID
from cryptography.hazmat.primitives import hashes, serialization as ser
from cryptography.hazmat.primitives.asymmetric import ec
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from desk import Desk
for k in list(os.environ):
    if k.lower().endswith("_proxy"): del os.environ[k]
app, relay = os.path.abspath(sys.argv[1]) + "/bin/vulti-blood", os.path.abspath(sys.argv[2]); bad = 0
def ok(name, good, saw=""):
    global bad; bad += not good; print(("PASS " if good else "FAIL ") + name + ("" if good else f": {saw!r}"), flush=True)
sp.run("ip link set lo up && ip route add local default dev lo", shell=True, check=True)
T = tempfile.mkdtemp(prefix="vnew"); names = [f"tc30{i}a.ipn.dev" for i in range(1, 10)]; key = ec.generate_private_key(ec.SECP256R1()); now = datetime.datetime.now(datetime.timezone.utc)
own = lambda n: x509.Name([x509.NameAttribute(NameOID.COMMON_NAME, n)]); top = ec.generate_private_key(ec.SECP256R1())
def signed(who, k, *more):
    c = x509.CertificateBuilder().subject_name(own(who)).issuer_name(own("a root for a test")).public_key(k.public_key()).serial_number(x509.random_serial_number()).not_valid_before(now - datetime.timedelta(days=1)).not_valid_after(now + datetime.timedelta(days=2))
    for e, critical in more: c = c.add_extension(e, critical)
    return c.sign(top, hashes.SHA256()).public_bytes(ser.Encoding.PEM)
use = dict(content_commitment=False, key_encipherment=False, data_encipherment=False, key_agreement=False, encipher_only=False, decipher_only=False)
pem = signed("a root for a test", top, (x509.BasicConstraints(True, None), True), (x509.KeyUsage(digital_signature=False, key_cert_sign=True, crl_sign=True, **use), True))
leaf = signed("a relay for a test", key, (x509.BasicConstraints(False, None), True), (x509.SubjectAlternativeName([x509.DNSName(n) for n in names]), False), (x509.KeyUsage(digital_signature=True, key_cert_sign=False, crl_sign=False, **use), True), (x509.ExtendedKeyUsage([ExtendedKeyUsageOID.SERVER_AUTH]), False))
open(T + "/cert", "wb").write(leaf + pem); open(T + "/key", "wb").write(key.private_bytes(ser.Encoding.PEM, ser.PrivateFormat.PKCS8, ser.NoEncryption()))
ROOTS = "/etc/ssl/certs/ca-certificates.crt"; open(T + "/roots", "wb").write(open(ROOTS, "rb").read() + pem); open(T + "/hosts", "w").write("127.0.0.1 localhost\n" + "".join(f"127.0.0.1 {n}\n" for n in names))
for a, b in (("roots", ROOTS), ("hosts", "/etc/hosts")): sp.run(["mount", "--bind", f"{T}/{a}", b], check=True)
r = sp.Popen([relay, T + "/cert", T + "/key"], stderr=sp.DEVNULL); d = Desk("x11", keep=T + "/home"); d.reader()
def kept(): return sp.run(["secret-tool", "lookup", "app", "vulti-blood", "name", "tailcat.identity"], env=d.env, capture_output=True).stdout.strip()
def whole(b):
    try: v = json.loads(b); return bool(v["private_key"] and v["preshared_key"])
    except (ValueError, KeyError, TypeError): return False
def wait(t=40):
    end = time.time() + t
    while time.time() < end and not kept(): time.sleep(0.5)
    return kept()
def shows():
    """A vault of three devices is begun, as far as the code for the second one: the app takes an address of its own at the relay then, not before."""
    for x in ("Add vault", "This computer and two phones. Recommended. Any two of them open the vault", "Continue", "=blood test two", "Vault name again", "=blood test two", "Create vault"): d.type(x[1:]) if x[0] == "=" else d.tap(x)
    d.there("Vulti code", None, 15)
def lies():
    """Files of the home that have the private key in them, the keyring's own apart, which is encrypted."""
    k = json.loads(first)["private_key"].split(":")[-1].encode()
    return [p for w, _, fs in os.walk(d.T) for f in fs if os.path.isfile(p := os.path.join(w, f)) and k in open(p, "rb").read()]
try:
    ok("before the first start the keyring has none", not kept()); a = d.start(app); d.tap("Continue"); shows(); first = wait()
    ok("one is made and goes into the keyring, with both keys", whole(first), len(first))
    if whole(first):
        ok("and into no file", not lies(), lies()); a.terminate(); a.wait(10)
        a = d.start(app); shows(); time.sleep(12); second = kept(); same = whole(second) and all(json.loads(first)[k] == json.loads(second)[k] for k in ("private_key", "preshared_key"))
        ok("the next start has the same one", same); a.terminate(); a.wait(10)
        # Without it, another is made: what was the same above was read and not made alike.
        sp.run(["secret-tool", "clear", "app", "vulti-blood", "name", "tailcat.identity"], env=d.env, check=True); a = d.start(app); shows(); third = wait(); ok("where it was taken away, another is made", whole(third) and json.loads(third)["private_key"] != json.loads(first)["private_key"]); a.terminate(); a.wait(10)
finally: d.close(); r.terminate(); sp.run(["rm", "-rf", T])
sys.exit(1 if bad else 0)
