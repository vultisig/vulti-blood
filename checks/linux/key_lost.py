"""A vault is here and the key that this device opens it with is gone from the keyring: nothing is made, and a page says so. The keyring is GNOME's own.
  /usr/bin/python3.12 key_lost.py INSTALLED VAULT     VAULT: the folder of vault.py, of which a copy is used"""
import sys, os, time, shutil, tempfile, dbus
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from desk import Desk
KEY, P, S = "soft.device.v1", "org.freedesktop.DBus.Properties", "org.freedesktop.secrets"; bad = 0
def ok(name, good, saw=""):
    global bad; print(("PASS " if good else "FAIL ") + name + ("" if good else f": {saw!r}"), flush=True); bad += not good
for gone in (False, True):
    W = tempfile.mkdtemp(prefix="keylost"); shutil.copytree(sys.argv[2], W, dirs_exist_ok=True, ignore=lambda _, f: [x for x in f if x.endswith(".sock")])
    d = Desk("x11", keep=W + "/made"); d.reader(); it = lambda i, iface: dbus.Interface(d.session.get_object(S, i), iface)
    def items(): return {str(it(i, P).Get("org.freedesktop.Secret.Item", "Attributes").get("name", "?")): i for i in it("/org/freedesktop/secrets/collection/login", P).Get("org.freedesktop.Secret.Collection", "Items")}
    if gone: it(items()[KEY], "org.freedesktop.Secret.Item").Delete()
    was = set(items()); a = d.app(sys.argv[1] + "/bin/vulti-blood")
    if gone:
        ok("the page says that the key is missing", bool(d.there("Start anew on this device", None, 10)), [n["name"] for n in d.tree()]); time.sleep(3)
        ok("no key was made, and none taken", set(items()) == was, sorted(set(items()) ^ was))
    else: ok("with the key: the vault's home", bool(d.there("Unlock", None, 10)) and not d.there("Start anew on this device", None, 1)); time.sleep(3); ok("with the key: it is there afterwards", KEY in items())
    a.terminate(); a.wait(); d.close(); shutil.rmtree(W, True)
sys.exit(bad > 0)
