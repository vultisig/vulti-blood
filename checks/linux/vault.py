"""One vault on the running Linux app, by the hands of a person who sees through the screen reader's tree: made with a code and a picture key, a login, then each of
SCENES from a copy of it, beside one another. Test words alone, no network.
  /usr/bin/python3.12 vault.py INSTALLED FOLDER [x11|wayland] [scene ...]     FOLDER keeps the vault that was made, for the next run"""
import os, shutil, subprocess as sp, sys, time
from concurrent.futures import ThreadPoolExecutor
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from desk import Desk
I, W = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2]); APP = I + "/bin/vulti-blood"
NAME, PHRASE, USER, PASS = "blood test one", "test phrase nine lamps", "ada@mail.example", "Test-1!amber lamp"
WAY = "This computer, a picture key and a QR code. Use the code or the key each time you open the vault"
class Bad(Exception): pass
def ok(name, good, saw=""):
    print(("PASS " if good else "FAIL ") + name + ("" if good else f": {saw!r}"), flush=True)
    if not good: Bad.any = True
Bad.any = False
def seen(d): return [(n["role"], n["name"]) for n in d.tree()]
def says(d, name, t=8): return bool(d.there(name, None, t))
def files(d, *p): d.files(*p)
def unlock(d, name=NAME, key="picture.png"): d.tap("Unlock"); files(d, f"{W}/keys/{key}"); d.tap("Choose your key"); d.tap("Vault name"); d.type(name); d.tap("Open")

def make():
    """The vault, by hand; about a minute, most of it the key that is hidden in a picture."""
    os.makedirs(W + "/keys"); d = Desk("x11", keep=W + "/made"); d.reader(); a = d.app(APP); d.tap("Got it"); d.tap("Add vault"); d.tap(WAY); d.tap("Continue")
    d.type(NAME); d.tap("Vault name again"); d.type(NAME); d.tap("Create vault"); d.tap("Passphrase"); d.type(PHRASE); d.tap("Repeat passphrase"); d.type(PHRASE); d.tap("Make code")
    files(d, W + "/keys/code.png"); d.tap("Save to Files"); d.wait(lambda: os.path.exists(W + "/keys/code.png"), "the code's file"); d.tap("Next"); time.sleep(3)
    files(d, W + "/keys/picture.png"); d.tap("Dunes picture 3"); d.tap("Save to Files", t=90); d.wait(lambda: os.path.exists(W + "/keys/picture.png"), "the key's file")
    ok("both keys' files are this account's alone", all(os.stat(f"{W}/keys/{f}").st_mode & 0o777 == 0o600 for f in ("code.png", "picture.png")))
    d.tap("Check both"); files(d, W + "/keys/code.png"); d.tap("Choose image"); d.tap("Passphrase"); d.type(PHRASE); d.tap("Check"); ok("the code's file opens the vault", says(d, "Check your picture key"))
    files(d, W + "/keys/picture.png"); d.tap("Choose image"); d.tap("Not now", t=30); d.tap("Got it")
    d.tap("Add"); d.tap("Login"); d.tap("Site"); d.type("www.amber.example"); d.key("Tab"); d.type(USER); d.key("Tab"); d.type(PASS); d.tap("Notes"); d.type("first note"); d.tap("Save")
    ok("a login is there after its save", says(d, f"amber.example, {USER}")); d.tap("Lock"); ok("locked", says(d, "Unlock")); time.sleep(1); a.terminate(); a.wait(); d.close()

def locked_get(d, a):
    n = d.asked(); d.tap("Site, App or File"); d.type("amber"); d.tap("Get"); ok("get: the login, while locked", says(d, USER)); ok("get: the person was asked once", d.asked() - n == 1, d.asked() - n)
    ok("get: the password is not told", PASS not in repr(d.tree())); d.tap("Copy password"); time.sleep(0.4); ok("get: copied", d.pasted() == PASS, d.pasted()); d.mark("get: marked as a password")
    t = time.time()
    while d.pasted() == PASS and time.time() - t < 70: time.sleep(1)
    ok("get: gone from the clipboard after a minute", 50 < time.time() - t < 66, time.time() - t)
def refused(d, a):
    d.person(False); d.tap("Site, App or File"); d.type("amber"); d.tap("Get"); time.sleep(2); ok("refused: nothing is shown", USER not in repr(seen(d)) and d.asked() > 0, seen(d)); d.look(d.T + "/refused.png"); d.key("Escape"); ok("refused: Esc empties the field and goes back to the start", says(d, "Unlock", 4)); d.person(True); d.tap("Site, App or File"); d.type("amber"); d.tap("Get"); ok("refused: asked again, and allowed", says(d, USER), seen(d))
def opened(d, a):
    unlock(d); d.tap(f"amber.example, {USER}"); d.tap("Copy username"); time.sleep(0.4); ok("open: the username is copied", d.pasted() == USER, d.pasted())
    d.tap("Copy password"); time.sleep(0.4); ok("open: the password is copied", d.pasted() == PASS); d.tap("Reveal"); time.sleep(0.4); ok("open: shown, and not told to a reader", PASS not in repr(d.tree()))
    d.tap("Open site"); d.wait(lambda: os.path.exists(d.T + "/opened"), "the opener"); ok("open: its site, by the desktop's opener", open(d.T + "/opened").read().strip() == "https://www.amber.example/", open(d.T + "/opened").read())
    d.tap("Edit"); d.tap("Username"); d.key("ctrl+a"); d.type("bob"); d.tap("Save"); ok("open: edited", says(d, "bob")); d.tap("Back"); d.tap("Lock"); says(d, "Unlock"); unlock(d); ok("open: the edit is there after another unlock", says(d, "amber.example, bob"))
def session_lock(d, a):
    unlock(d); says(d, "Lock"); d.mine.EmitSignal("org.freedesktop.login1.Session", "Lock", "", []); ok("the session locks: so does the vault", says(d, "Unlock", 4))
    unlock(d); says(d, "Lock"); d.login.EmitSignal("org.freedesktop.login1.Manager", "PrepareForSleep", "b", [True]); ok("the computer sleeps: the vault locks", says(d, "Unlock", 4))
def wrong(d, a):
    d.tap("Unlock"); files(d, W + "/keys/code.png"); d.tap("Choose your key"); time.sleep(2); ok("wrong: the code where the picture is wanted opens nothing", "Lock" not in [n for _, n in seen(d)] and a.poll() is None, seen(d))
    d.tap("Cancel"); d.tap("Unlock"); files(d); d.tap("Choose your key"); time.sleep(1); ok("wrong: a dialog that is closed changes nothing", says(d, "Choose your key", 2)); d.tap("Cancel")
    unlock(d, "another name"); says(d, "Lock"); time.sleep(1); ok("wrong: another name opens the decoy, without the login", "amber.example" not in repr(seen(d)), seen(d))
def closed(d, a):
    unlock(d); d.tap(f"amber.example, {USER}"); d.tap("Copy password"); time.sleep(0.4); had = d.pasted(); d.close_window(); r = a.wait(8); ok("closed: the app ends well", r == 0, r); ok("closed: it takes the password from the clipboard", had == PASS and d.pasted() != PASS, d.pasted())
def join(d, a):
    """A network added by hand, and Join on its page, before a stand-in for NetworkManager."""
    import dbus
    N = "org.freedesktop.NetworkManager"; R = "/org/freedesktop/NetworkManager"; S = N + ".Settings"; m = d.mock("system", N, R, N); at = lambda x: dbus.Interface(d.system.get_object(N, R + x), "org.freedesktop.DBus.Mock")
    m.AddMethod(N, "GetDevices", "", "ao", f"ret = [dbus.ObjectPath('{R}/Devices/2')]"); m.AddObject(R + "/Devices/2", N + ".Device", {"DeviceType": dbus.UInt32(2)}, [])
    m.AddObject(R + "/Settings", S, {}, [("GetConnectionByUuid", "s", "o", "raise dbus.exceptions.DBusException('no', name='org.freedesktop.NetworkManager.Settings.InvalidConnection')"), ("AddConnection", "a{sa{sv}}", "o", f"ret = dbus.ObjectPath('{R}/Settings/9')")])
    m.AddObject(R + "/Settings/9", S + ".Connection", {}, [("Update", "a{sa{sv}}", "", ""), ("Delete", "", "", "")]); m.AddObject(R + "/Active/3", N + ".Connection.Active", {"State": dbus.UInt32(2)}, []); m.AddMethod(N, "ActivateConnection", "ooo", "o", f"ret = dbus.ObjectPath('{R}/Active/3')")
    # The app asks once, at its start: this one began without NetworkManager.
    def add(): unlock(d); d.tap("Add"); d.tap("Wi-Fi"); d.tap("Network name"); d.type("Amber net"); d.tap("Password"); d.type("test-pass-9"); d.tap("Save"); time.sleep(1.5)
    add(); names = [n for _, n in seen(d)]; ok("join: without NetworkManager at the start there is no button", "Show QR" in names and "Join" not in names, names); d.close_window(); a.wait(8)
    b = d.app(APP); unlock(d); d.tap("Amber net, Wi-Fi"); d.tap("Join"); ok("join: it says that it joined", says(d, "Joined Amber net"), seen(d))
    got = [x for x in at("/Settings").GetCalls() if x[1] == "AddConnection"][-1][2][0]; ok("join: NetworkManager is given the network's name and password", bytes(got["802-11-wireless"]["ssid"]) == b"Amber net" and got["802-11-wireless-security"]["psk"] == "test-pass-9"); b.terminate()
HANG = r"""#define _GNU_SOURCE
#include <dlfcn.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
static void hangs(const char *to) { const char *w = getenv("HANG_AT"), *f = getenv("HANG_WHILE"); while (to && w && f && strstr(to, w) && !access(f, F_OK)) usleep(20000); }
int rename(const char *a, const char *b) { int (*real)(const char *, const char *) = dlsym(RTLD_NEXT, "rename"); hangs(b); return real(a, b); }
int renameat(int x, const char *a, int y, const char *b) { int (*real)(int, const char *, int, const char *) = dlsym(RTLD_NEXT, "renameat"); hangs(b); return real(x, a, y, b); }
int renameat2(int x, const char *a, int y, const char *b, unsigned f) { int (*real)(int, const char *, int, const char *, unsigned) = dlsym(RTLD_NEXT, "renameat2"); hangs(b); return real(x, a, y, b, f); }
"""
def never(d, a):
    """The disk does not answer in the middle of a save, and the screen is locked."""
    a.terminate(); a.wait(); open(d.T + "/hang.c", "w").write(HANG); sp.run(["clang", "-shared", "-fPIC", d.T + "/hang.c", "-o", d.T + "/hang.so"], check=True)
    a = d.app(APP, env={"LD_PRELOAD": d.T + "/hang.so", "HANG_AT": "/slots/", "HANG_WHILE": d.T + "/away"}); d.there("Unlock"); time.sleep(1.5); unlock(d); d.tap(f"amber.example, {USER}"); d.tap("Edit"); d.tap("Username"); d.key("ctrl+a"); d.type("bob")
    open(d.T + "/away", "w").close(); t = time.time(); d.tap("Save"); time.sleep(1)
    # The form stands over the Lock button while it saves: the person locks the screen.
    d.mine.EmitSignal("org.freedesktop.login1.Session", "Lock", "", []); told = d.there("Could not save the vault", None, 25); took = time.time() - t; ok("never: it gives up and says so", bool(told) and took < 20, (took, seen(d))); print(f"      after {took:.0f} s")
    d.tap("OK"); ok("never: and the vault is locked", says(d, "Unlock") and "Lock" not in [n for _, n in seen(d)], seen(d))
    t = time.time(); d.close_window(); r = a.wait(25); ok("never: and the app still ends", time.time() - t < 20, r); print("      with", r); os.remove(d.T + "/away"); time.sleep(6)
    a = d.app(APP); ok("never: the next start says that it was not saved", says(d, "Could not save the vault"), seen(d)); time.sleep(1); d.tap("OK"); unlock(d); ok("never: and the vault opens, as it was", says(d, f"amber.example, {USER}"), seen(d))
def backup(d, a):
    unlock(d); os.makedirs(d.T + "/safe"); files(d, d.T + "/safe/one.backup"); d.tap("Back up"); time.sleep(1); print("     ", [n for r, n in seen(d) if r == "push button"])
SCENES = dict(locked_get=locked_get, refused=refused, opened=opened, session_lock=session_lock, wrong=wrong, closed=closed, never=never, backup=backup, join=join)
def scene(name, how):
    T = f"{W}/{name}-{how}"; shutil.rmtree(T, ignore_errors=True); shutil.copytree(W + "/made/data", T + "/data"); os.chmod(T, 0o700); os.makedirs(T + "/bin")
    open(T + "/bin/xdg-open", "w").write(f'#!/bin/sh\necho "$1" > {T}/opened\n'); os.chmod(T + "/bin/xdg-open", 0o755)
    d = Desk(how, keep=T); d.env["PATH"] = T + "/bin:" + d.env["PATH"]
    try: d.reader(); a = d.app(APP); d.there("Unlock"); time.sleep(1.5); SCENES[name](d, a)   # one looks before one clicks: with four of these at once the first moments are slow
    except Exception as e: ok(f"{name}: ran to its end", False, repr(e)); d.look(T + "/shot.png")
    finally: d.close()
if __name__ == "__main__":
    if sys.argv[3:4] == ["scene"]: scene(sys.argv[4], sys.argv[5]); sys.exit(Bad.any)
    how = [x for x in sys.argv[3:] if x in ("x11", "wayland")] or ["x11"]; which = [x for x in sys.argv[3:] if x in SCENES] or list(SCENES)
    if not os.path.isdir(W + "/made"): make()
    with ThreadPoolExecutor(4) as x: rs = list(x.map(lambda n: sp.run([sys.executable, __file__, I, W, "scene", *n], capture_output=True, text=True), [(n, h) for h in how for n in which]))
    out = "".join(r.stdout + r.stderr[-300:] * (r.returncode > 1) for r in rs); print(out, end=""); print(out.count("PASS "), "pass,", out.count("FAIL "), "fail"); sys.exit(any(r.returncode for r in rs) or Bad.any)
