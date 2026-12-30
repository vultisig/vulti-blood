#!/usr/bin/env python3.12
"""Where the Linux app keeps the network's identity: in the system's keyring, and in no file.     identity.py PROGRAM
PROGRAM: the Linux app, built. On a bus, in a home and in a network of its own (nothing is in it: a test must not reach a public relay); it needs no display, since the identity is read before there is a window: the app
says on a terminal that it has none, and is ended then. A stand-in for the keyring, which speaks plainly and shows what it was asked: python3-dbus and python3-gi. Made-up words alone.
The real GNOME keyring is services.py's. Exit 1: something is not so."""
import os, pty, select, subprocess as sp, sys, tempfile, time
from pathlib import Path

ONE = '{"private_key":"privkey:made-up-1","preshared_key":"psk:made-up"}'
TWO = '{"private_key":"privkey:made-up-2","preshared_key":"psk:made-up"}'
S, C, I, P = ("org.freedesktop.Secret." + x for x in ("Service", "Collection", "Item", "Prompt"))
ROOT, HOME = "/org/freedesktop/secrets", "/org/freedesktop/secrets/collection/login"

def service(how, at):
    """The keyring: `how` is open, locked (nobody ever answers) or refuses (every write). Its item is in the file `at`."""
    import dbus, dbus.service
    from dbus.mainloop.glib import DBusGMainLoop
    from gi.repository import GLib
    DBusGMainLoop(set_as_default=True); bus = dbus.SessionBus(); at = Path(at)
    class Item(dbus.service.Object):
        @dbus.service.method(I, in_signature="o", out_signature="(oayays)")
        def GetSecret(self, s): return (dbus.ObjectPath(s), dbus.ByteArray(b""), dbus.ByteArray(at.read_bytes()), "text/plain")
    class Asks(dbus.service.Object):
        @dbus.service.method(P, in_signature="s")
        def Prompt(self, w): pass
    class Login(dbus.service.Object):
        @dbus.service.method("org.freedesktop.DBus.Properties", in_signature="ss", out_signature="v")
        def Get(self, i, n): return how == "locked"
        @dbus.service.method(C, in_signature="a{sv}(oayays)b", out_signature="oo")
        def CreateItem(self, about, secret, over):
            if how == "refuses": raise dbus.exceptions.DBusException("no", name="org.freedesktop.DBus.Error.AccessDenied")
            a = about["org.freedesktop.Secret.Item.Attributes"]
            assert over and a["app"] == "vulti-blood" and a["name"] == "tailcat.identity", a
            at.write_bytes(bytes(secret[2])); return (dbus.ObjectPath("/i"), dbus.ObjectPath("/"))
    class Ring(dbus.service.Object):
        @dbus.service.method(S, in_signature="sv", out_signature="vo")
        def OpenSession(self, way, x):
            if way != "plain": raise dbus.exceptions.DBusException("no", name="org.freedesktop.DBus.Error.NotSupported")
            return (dbus.String("", variant_level=1), dbus.ObjectPath("/s"))
        @dbus.service.method(S, in_signature="a{ss}", out_signature="aoao")
        def SearchItems(self, a):
            it = [dbus.ObjectPath("/i")] if at.exists() and a["name"] == "tailcat.identity" and a["app"] == "vulti-blood" and how != "locked" else []
            return (dbus.Array(it, signature="o"), dbus.Array([], signature="o"))
        @dbus.service.method(S, in_signature="ao", out_signature="aoo")
        def Unlock(self, all): return (dbus.Array([], signature="o"), dbus.ObjectPath("/p" if how == "locked" else "/"))
        @dbus.service.method(S, in_signature="s", out_signature="o")
        def ReadAlias(self, n): return dbus.ObjectPath(HOME)
        @dbus.service.method("org.freedesktop.DBus.Properties", in_signature="ss", out_signature="v")
        def Get(self, i, n): return dbus.Array([dbus.ObjectPath(HOME)], signature="o", variant_level=1)
    keep = [Ring(bus, ROOT), Login(bus, HOME), Item(bus, "/i"), Asks(bus, "/p"), dbus.service.BusName("org.freedesktop.secrets", bus)]
    print("up", flush=True); GLib.MainLoop().run()

if sys.argv[1:2] == ["--service"]: service(*sys.argv[2:]); sys.exit()
if len(sys.argv) != 2: sys.exit(__doc__)
app, bad = os.path.abspath(sys.argv[1]), 0

def ok(name, good, saw=""):
    global bad; bad += not good; print(("PASS " if good else "FAIL ") + name + ("" if good else f": {saw!r}"), flush=True)

def run(how, item, file, wait=15):
    """What is in the keyring and in the app's folder after a start, when it asked for a window (seconds), and every file of the home with a private key in it."""
    with tempfile.TemporaryDirectory(prefix="vid") as t:
        T = Path(t); own = T / "data/vulti-blood"; own.mkdir(parents=True, mode=0o700); (T / "run").mkdir(mode=0o700); at = T / "item"
        if item: at.write_text(item)
        if file: (own / "tailcat.identity").write_text(file)
        env = {k: v for k, v in os.environ.items() if k not in ("DISPLAY", "WAYLAND_DISPLAY")}
        env.update(HOME=t, XDG_DATA_HOME=t + "/data", XDG_RUNTIME_DIR=t + "/run", DBUS_SESSION_BUS_ADDRESS=f"unix:path={t}/bus", DBUS_SYSTEM_BUS_ADDRESS=f"unix:path={t}/none")
        bus = sp.Popen(["dbus-daemon", "--session", "--nofork", f"--address=unix:path={t}/bus", "--print-address=1"], stdout=sp.PIPE, stderr=sp.DEVNULL, env=env); bus.stdout.readline()
        ring = None
        try:
            if how != "none":
                ring = sp.Popen([sys.executable, __file__, "--service", how, at], stdout=sp.PIPE, env=env); assert ring.stdout.readline() == b"up\n"
            ours, its = pty.openpty(); said, took, t0 = b"", None, time.time()
            p = sp.Popen(["unshare", "--net" if os.geteuid() == 0 else "-rn", app], env=env, stdin=sp.DEVNULL, stdout=sp.DEVNULL, stderr=its); os.close(its)
            while time.time() - t0 < wait and took is None:
                if not select.select([ours], [], [], 0.2)[0]: continue
                try: said += os.read(ours, 4096)
                except OSError: break
                if b"window" in said: took = time.time() - t0
            p.kill(); p.wait(); os.close(ours)
        finally:
            for p in (ring, bus):
                if p: p.kill(); p.wait()
        left = [str(f.relative_to(T)) for f in T.rglob("*") if f.is_file() and f != at and b"privkey:" in f.read_bytes()]
        return at.read_text() if at.exists() else None, left, took

FILE = ["data/vulti-blood/tailcat.identity"]
item, left, took = run("open", None, ONE); ok("one that lay in a file goes into the keyring, and the file goes", (item, left) == (ONE, []) and took and took < 10, (item, left, took))
item, left, took = run("open", TWO, None); ok("one that is in the keyring stays there, and in no file", (item, left) == (TWO, []) and took and took < 10, (item, left, took))
item, left, took = run("open", TWO, ONE); ok("an old file does not go over the keyring's", (item, left) == (TWO, []) and took and took < 10, (item, left, took))
item, left, took = run("refuses", None, ONE); ok("a keyring that refuses it: the file stays", (item, left) == (None, FILE) and took and took < 10, (item, left, took))
item, left, took = run("none", None, ONE); ok("no keyring runs: the file stays", (item, left) == (None, FILE) and took and took < 10, (item, left, took))
item, left, took = run("locked", None, ONE, 60); ok("a locked one that nobody opens: the file stays, and the app goes on within half a minute", (item, left) == (None, FILE) and took and 15 < took < 30, (item, left, took))
sys.exit(1 if bad else 0)
