#!/usr/bin/env python3.12
"""The Linux app built with VB_LINUX_TPM=1, on a TPM 2.0 in software: which keys it makes and where, a vault made with them and opened again, and what it does without.
  /usr/bin/python3.12 tpm_app.py INSTALLED OFF      INSTALLED: opt/vulti-blood with that build. OFF: the same without it. Needs what desk.py and tpm.py need; test words alone"""
import os, shutil, subprocess as sp, sys, tempfile, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from desk import Desk; from tpm_soft import Tpm
ON, OFF = (os.path.abspath(p) + "/bin/vulti-blood" for p in sys.argv[1:3]); W = tempfile.mkdtemp(prefix="vtpma"); bad = 0
def ok(name, good, saw=""):
    global bad; bad += not good; print(("PASS " if good else "FAIL ") + name + ("" if good else f": {saw!r}"), flush=True)
def names(d):
    """This device's keys that the keyring has: names alone. The network's identity is another matter (identity_new.py)."""
    o = sp.run(["secret-tool", "search", "--all", "app", "vulti-blood"], env=d.env, capture_output=True); t = (o.stdout + o.stderr).decode("latin1")
    return sorted(n for n in (l.split(" = ")[1] for l in t.split("\n") if l.startswith("attribute.name")) if not n.startswith("tailcat."))
def lookup(d, name): return sp.run(["secret-tool", "lookup", "app", "vulti-blood", "name", name], env=d.env, capture_output=True).stdout
T_ALL, S_ALL = ["identity.pq.v1", "keys.kind", "tpm.device.v1", "tpm.identity.v1"], ["soft.device.v1", "soft.identity.pq.v1", "soft.identity.v1"]
WAY = "This computer, a picture key and a QR code. Use the code or the key each time you open the vault"; NAME, PHRASE = "blood test one", "test phrase nine lamps"
def start(d, app): d.reader(); a = d.app(app); d.tap("Got it"); time.sleep(3); return a
def used(t): return [int.from_bytes(q[6:10], "big") for q, a in t.log]

d = Desk("x11", keep=W + "/one")
with Tpm(W + "/tpm") as t:
    a = start(d, ON); got = names(d); ok("a new device: its keys are the TPM's, and which it is is written down", got == T_ALL and lookup(d, "keys.kind") == b"tpm", got); kept = {n: lookup(d, n) for n in T_ALL}
    ok("it opened the TPM once, made two keys and tried both", used(t) == [0x131, 0x153, 0x153, 0x157, 0x154, 0x157, 0x15D], [hex(x) for x in used(t)]); n = len(t.log)
    d.tap("Add vault"); d.tap(WAY); d.tap("Continue"); d.type(NAME); d.tap("Vault name again"); d.type(NAME); d.tap("Create vault"); d.tap("Passphrase"); d.type(PHRASE); d.tap("Repeat passphrase"); d.type(PHRASE); d.tap("Make code")
    d.files(W + "/code.png"); d.tap("Save to Files"); d.wait(lambda: os.path.exists(W + "/code.png"), "the code's file"); d.tap("Next"); time.sleep(3)
    d.files(W + "/picture.png"); d.tap("Dunes picture 3"); d.tap("Save to Files", t=90); d.wait(lambda: os.path.exists(W + "/picture.png"), "the key's file")
    d.tap("Check both"); d.files(W + "/code.png"); d.tap("Choose image"); d.tap("Passphrase"); d.type(PHRASE); d.tap("Check"); d.there("Check your picture key", None, 15)
    d.files(W + "/picture.png"); d.tap("Choose image"); d.tap("Not now", t=30); d.tap("Got it"); d.tap("Add"); d.tap("Login"); d.tap("Site"); d.type("www.amber.example"); d.key("Tab"); d.type("ada@mail.example"); d.key("Tab"); d.type("Test-1!amber lamp"); d.tap("Save")
    ok("a vault is made and a login saved", bool(d.there("amber.example, ada@mail.example", None, 15))); ok("with the TPM", len(t.log) > n, len(t.log) - n)
    a.terminate(); a.wait(10)
def opened(d):
    d.tap("Unlock"); d.files(W + "/picture.png"); d.tap("Choose your key"); d.tap("Vault name"); d.type(NAME); d.tap("Open"); return bool(d.there("amber.example, ada@mail.example", None, 30))
with Tpm(W + "/tpm") as t:
    a = d.app(ON); d.there("Unlock"); time.sleep(1.5); ok("started again: the vault opens and the login is there", opened(d)); n = len(t.log)
    ok("with the same keys, and none made", 0x153 not in used(t) and {n: lookup(d, n) for n in T_ALL} == kept); a.terminate(); a.wait(10)
# The TPM is gone, though this device's keys are in it.
a = d.app(ON); time.sleep(6); got = names(d); ok("no TPM after that: no new keys, neither there nor in the keyring", got == T_ALL and {n: lookup(d, n) for n in T_ALL} == kept, got); a.terminate(); a.wait(10)
sp.run(["secret-tool", "clear", "app", "vulti-blood", "name", "tpm.device.v1"], env=d.env, check=True); left = [n for n in T_ALL if n != "tpm.device.v1"]
with Tpm(W + "/tpm") as t:
    a = d.app(ON); ok("the key that opens the vault is gone from the keyring: a page says so", bool(d.there("Start anew on this device", None, 10))); time.sleep(3); got = names(d)
    ok("and none is made, neither there nor in the TPM", got == left and 0x153 not in used(t), (got, [hex(x) for x in used(t)])); a.terminate(); a.wait(10)
d.close()

d = Desk("x11", keep=W + "/two"); a = start(d, ON); got = names(d); ok("a new device without a TPM: the keyring's keys", got == S_ALL, got); soft = {n: lookup(d, n) for n in S_ALL}; a.terminate(); a.wait(10)
with Tpm(W + "/tpm2") as t: a = d.app(ON); time.sleep(5); got = names(d); ok("a TPM comes later: this device keeps the keys that it has", got == S_ALL and {n: lookup(d, n) for n in S_ALL} == soft and not t.log, got); a.terminate(); a.wait(10)
d.close()
d = Desk("x11", keep=W + "/three")
with Tpm(W + "/tpm3", lambda q, a: a[:20] + bytes([a[20] ^ 1]) + a[21:] if q[6:10] == b"\0\0\1\x54" else a) as t: a = start(d, ON); got = names(d); ok("a TPM that computes wrongly is not taken: the keyring's keys", [n for n in got if n in S_ALL] == S_ALL and "keys.kind" not in got, got); a.terminate(); a.wait(10)
d.close()
d = Desk("x11", keep=W + "/four")
with Tpm(W + "/tpm4") as t: a = start(d, OFF); got = names(d); ok("the switch is off: the TPM is not even opened", got == S_ALL and not t.log, (got, len(t.log))); a.terminate(); a.wait(10)
d.close(); shutil.rmtree(W); sys.exit(1 if bad else 0)
