#!/usr/bin/env python3.12
"""Where the Linux app keeps the network's identity: in the system's keyring, and in no file; and that the window waits for neither.     identity.py PROGRAM
On a desk of its own (desk.py: X11, a network with nothing in it), before a stand-in for the keyring, which speaks plainly and tells what it was asked: python3-dbus and
python3-gi. Made-up words alone. GNOME's own keyring is identity_new.py's. Exit 1: something is not so."""
import os, subprocess as sp, sys, time
from pathlib import Path
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
ONE = '{"private_key":"privkey:made-up-1","preshared_key":"psk:made-up"}'
TWO = '{"private_key":"privkey:made-up-2","preshared_key":"psk:made-up"}'
S, C, I, P = ("org.freedesktop.Secret." + x for x in ("Service", "Collection", "Item", "Prompt"))
ROOT, HOME, NAME = "/org/freedesktop/secrets", "/org/freedesktop/secrets/collection/login", "tailcat.identity"

def service(how, at):
    """The keyring, its items files of the folder `at`: open, refuses (the identity), or locked until there is a file `opened` (or `declined`: the person says no)."""
    import dbus, dbus.service
    from dbus.mainloop.glib import DBusGMainLoop
    from gi.repository import GLib
    DBusGMainLoop(set_as_default=True); bus = dbus.SessionBus(); at = Path(at); shut = lambda: how == "locked" and not (at / "opened").exists(); asked = []
    class Item(dbus.service.Object):
        def __init__(s, n): s.n = n; super().__init__(bus, "/i/" + n.encode().hex())
        @dbus.service.method(I, in_signature="o", out_signature="(oayays)")
        def GetSecret(s, x): return (dbus.ObjectPath(x), dbus.ByteArray(b""), dbus.ByteArray((at / s.n).read_bytes()), "text/plain")
    items = {}
    def item(n): items.setdefault(n, None) or items.__setitem__(n, Item(n)); return dbus.ObjectPath("/i/" + n.encode().hex())
    class Asks(dbus.service.Object):
        @dbus.service.method(P, in_signature="s")
        def Prompt(self, w): asked.append(1); (at / "asked").write_text(str(len(asked))); self.on = True
        @dbus.service.signal(P, signature="bv")
        def Completed(self, dismissed, result): pass
        on = False
    class Login(dbus.service.Object):
        @dbus.service.method("org.freedesktop.DBus.Properties", in_signature="ss", out_signature="v")
        def Get(self, i, n): return shut()
        @dbus.service.method(C, in_signature="a{sv}(oayays)b", out_signature="oo")
        def CreateItem(self, about, secret, over):
            a = about["org.freedesktop.Secret.Item.Attributes"]; assert over and a["app"] == "vulti-blood", a
            if how == "refuses" and a["name"] == NAME: raise dbus.exceptions.DBusException("no", name="org.freedesktop.DBus.Error.AccessDenied")
            (at / a["name"]).write_bytes(bytes(secret[2])); return (item(str(a["name"])), dbus.ObjectPath("/"))
    class Ring(dbus.service.Object):
        @dbus.service.method(S, in_signature="sv", out_signature="vo")
        def OpenSession(self, way, x):
            if way != "plain": raise dbus.exceptions.DBusException("no", name="org.freedesktop.DBus.Error.NotSupported")
            return (dbus.String("", variant_level=1), dbus.ObjectPath("/s"))
        @dbus.service.method(S, in_signature="a{ss}", out_signature="aoao")
        def SearchItems(self, a):
            it = [item(str(a["name"]))] if (at / a["name"]).exists() and a["app"] == "vulti-blood" else []
            return (dbus.Array([] if shut() else it, signature="o"), dbus.Array(it if shut() else [], signature="o"))
        @dbus.service.method(S, in_signature="ao", out_signature="aoo")
        def Unlock(self, all): return (dbus.Array([] if shut() else all, signature="o"), dbus.ObjectPath("/p" if shut() else "/"))
        @dbus.service.method(S, in_signature="s", out_signature="o")
        def ReadAlias(self, n): return dbus.ObjectPath(HOME)
        @dbus.service.method("org.freedesktop.DBus.Properties", in_signature="ss", out_signature="v")
        def Get(self, i, n): return dbus.Array([dbus.ObjectPath(HOME)], signature="o", variant_level=1)
    p = Asks(bus, "/p"); keep = [Ring(bus, ROOT), Login(bus, HOME), dbus.service.BusName("org.freedesktop.secrets", bus)]
    def look():
        for f, no in (("opened", False), ("declined", True)):
            if p.on and (at / f).exists(): p.on = False; p.Completed(no, dbus.Array([dbus.ObjectPath(HOME)], signature="o", variant_level=1))
        return True
    GLib.timeout_add(50, look); print("up", flush=True); GLib.MainLoop().run()

if sys.argv[1:2] == ["--service"]: service(*sys.argv[2:]); sys.exit()
if len(sys.argv) != 2: sys.exit(__doc__)
from desk import Desk
app, bad = os.path.abspath(sys.argv[1]), 0
def ok(name, good, saw=""):
    global bad; bad += not good; print(("PASS " if good else "FAIL ") + name + ("" if good else f": {saw!r}"), flush=True)
class Run:
    """A start: what the keyring and the folder have before it."""
    def __init__(s, how, item, file):
        s.d = d = Desk("x11", keyring=False); s.own = Path(d.T) / "data/vulti-blood"; s.own.mkdir(parents=True, mode=0o700); s.at = Path(d.T) / "ring"; s.at.mkdir()
        if item: (s.at / NAME).write_text(item)
        if file: (s.own / NAME).write_text(file)
        if how != "none": s.p = d.start(sys.executable, __file__, "--service", how, s.at, stdout=sp.PIPE); assert s.p.stdout.readline() == "up\n"
        d.reader(); t = time.time(); s.a = d.app(app); s.shown = bool(d.there("Add vault", None, 30)); s.took = time.time() - t
    def item(s): return (s.at / NAME).read_text() if (s.at / NAME).exists() else None
    def left(s): return [f.name for f in Path(s.d.T).rglob("*") if f.is_file() and s.at not in f.parents and b"privkey:" in f.read_bytes()]
    def asked(s): return int((s.at / "asked").read_text()) if (s.at / "asked").exists() else 0
    def until(s, f, t=10):
        end = time.time() + t
        while time.time() < end and not f(): time.sleep(0.1)
        return f()
    def end(s): s.a.terminate(); s.a.wait(10); s.d.close()
def quick(name, how, item, file, want):
    r = Run(how, item, file); r.until(lambda: (r.item(), r.left()) == want, 6); time.sleep(1.5); got = (r.item(), r.left(), r.took); ok(name, got[:2] == want and r.took < 5, got); r.end()
quick("one that lay in a file goes into the keyring, and the file goes", "open", None, ONE, (ONE, []))
quick("one that is in the keyring stays there, and in no file", "open", TWO, None, (TWO, []))
quick("an old file does not go over the keyring's", "open", TWO, ONE, (TWO, []))
quick("a keyring that refuses it: the file stays", "refuses", None, ONE, (None, [NAME]))
quick("no keyring runs: the file stays", "none", None, ONE, (None, [NAME]))
r = Run("locked", None, ONE); ok("a locked one: the window is there at once", r.shown and r.took < 5, r.took); r.until(lambda: r.asked() > 0); time.sleep(12)
ok("the person is asked once, and nothing is touched meanwhile", (r.asked(), r.item(), r.left()) == (1, None, [NAME]), (r.asked(), r.item(), r.left())); ok("the app answers meanwhile", (r.d.tap("Add vault"), bool(r.d.there("Continue", None, 5)))[1])
(r.at / "opened").touch(); ok("they open it: the identity goes in and its file goes, with no second question", r.until(lambda: (r.item(), r.left()) == (ONE, []), 15) and r.asked() == 1, (r.asked(), r.item(), r.left())); r.end()
r = Run("locked", None, ONE); r.until(lambda: r.asked() > 0); (r.at / "declined").touch(); time.sleep(12); ok("they say no: they are not asked over and over, and the file stays", r.asked() == 1 and (r.item(), r.left()) == (None, [NAME]) and r.a.poll() is None, (r.asked(), r.left()))
n = r.asked(); (r.at / "declined").unlink(); [r.d.type(x[1:]) if x[0] == "=" else r.d.tap(x) for x in ("Add vault", "This computer and two phones. Recommended. Any two of them open the vault", "Continue", "=blood test two", "Vault name again", "=blood test two")]
ok("going through the first screens asks nothing", r.asked() == n, r.asked()); r.d.tap("Create vault"); ok("they press something that needs a key: they are asked again, once", r.until(lambda: r.asked() == n + 1, 6) and (time.sleep(5), r.asked())[1] == n + 1, (n, r.asked())); r.end()
sys.exit(1 if bad else 0)
