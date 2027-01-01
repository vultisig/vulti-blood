"""One vault on the running Linux app, by the hands of a person who sees through the screen reader's tree: made with a picture key alone and a backup, a login, then each of
SCENES from a copy of it, beside one another. Test words alone, no network.
  /usr/bin/python3.12 vault.py INSTALLED FOLDER [x11|wayland] [scene ...]     FOLDER keeps the vault that was made, for the next run"""
import os, shutil, subprocess as sp, sys, time
from concurrent.futures import ThreadPoolExecutor
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from desk import Desk
from PIL import Image
I, W = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2]); APP = I + "/bin/vulti-blood"
NAME, USER, PASS = "blood test one", "ada@mail.example", "Test-1!amber lamp"
WAY = "This computer and a picture key. Use the picture each time you open the vault"
class Bad(Exception): pass
def ok(name, good, saw=""):
    print(("PASS " if good else "FAIL ") + name + ("" if good else f": {saw!r}"), flush=True)
    if not good: Bad.any = True
Bad.any = False
def seen(d): return [(n["role"], n["name"]) for n in d.tree()]
def says(d, name, t=8): return bool(d.there(name, None, t))
def files(d, *p): d.files(*p)
def unlock(d, name=NAME, key="picture.png"): d.tap("Unlock"); files(d, f"{W}/keys/{key}"); d.tap("Choose your key"); d.tap("Vault name"); d.type(name); d.tap("Open")

def keyless(d, who):
    """A picture without a key; the app looks at it for some seconds before it says so."""
    Image.effect_noise((1200, 900), 60).convert("RGB").save(d.T + "/other.png"); files(d, d.T + "/other.png"); d.tap("Choose your key"); ok(f"{who}: a picture without a key opens nothing, and it says so", says(d, "This picture doesn't open a vault", 60), seen(d)); d.tap("Done")
def keyed(d, w):
    """From "Your key" to the open vault: a picture in two copies, one of them checked, and a backup. Into w/keys and w/kept."""
    for f in ("keys", "kept"): os.makedirs(f"{w}/{f}")
    there = lambda f: (lambda: os.path.exists(w + f)); d.tap("Dunes picture 3", t=30)
    files(d, w + "/keys/picture.png"); d.tap("Save to Files", t=300); d.wait(there("/keys/picture.png"), "the key's file"); n = d.there("Next")
    ok("key: one copy is not enough", "sensitive" not in n["states"], n["states"])
    files(d, w + "/kept/picture.png"); d.tap("Save a second copy"); d.wait(there("/kept/picture.png"), "the second copy"); d.tap("Next")
    ok("key: both copies are this account's alone", all(os.stat(f"{w}/{f}/picture.png").st_mode & 0o777 == 0o600 for f in ("keys", "kept")))
    files(d, w + "/kept/picture.png"); d.tap("Choose image"); ok("key: the second copy opens the vault, its backup is next", says(d, "Back up your vault", 30), seen(d))
    ok("key: no way round the backup", not says(d, "Not now", 1) and says(d, "Lock", 1), seen(d))
    files(d, w + "/kept/vault.backup"); d.tap("Save a backup…"); d.wait(there("/kept/vault.backup"), "the backup")
    # A restored vault, which has logins, shows the help first; a new one the offer of a second device.
    d.wait(lambda: d.there("Not now", None, 0) or d.there("Got it", None, 0), "what follows", 30)
    for n in ("Got it", "Not now", "Got it"): says(d, n, 2) and d.tap(n)
def saved(d, to): d.tap("Settings", t=30); d.tap("Backup and export"); files(d, to); d.tap("Save encrypted backup…"); return says(d, f"Backup saved as {os.path.basename(to)}.")
def make():
    """The vault, by hand; about a minute, most of it the key that is hidden in a picture."""
    d = Desk("x11", keep=W + "/made"); d.reader(); a = d.app(APP); d.tap("Continue"); d.tap("Add vault"); d.tap(WAY); d.tap("Continue")
    d.type(NAME); d.tap("Vault name again"); d.type(NAME); d.tap("Create vault"); keyed(d, W)
    d.tap("Add"); d.tap("Login"); d.tap("Site"); d.type("www.amber.example"); d.key("Tab"); d.type(USER); d.key("Tab"); d.type(PASS); d.tap("Notes"); d.type("first note"); d.tap("Save")
    ok("a login is there after its save", says(d, f"amber.example, {USER}")); saved(d, W + "/kept/later.backup"); d.tap("Back"); d.tap("Done"); d.tap("Lock"); ok("locked", says(d, "Unlock")); time.sleep(1); a.terminate(); a.wait(); d.close()

def locked_get(d, a):
    n = d.asked(); d.tap("Site, App or File"); d.type("amber"); d.tap("Get"); ok("get: the login, while locked", says(d, USER)); ok("get: the person was asked once", d.asked() - n == 1, d.asked() - n)
    ok("get: the password is not told", PASS not in repr(d.tree())); d.tap("Copy password"); time.sleep(0.4); ok("get: copied", d.pasted() == PASS, d.pasted()); d.mark("get: marked as a password")
    t = time.time()
    while d.pasted() == PASS and time.time() - t < 70: time.sleep(1)
    ok("get: gone from the clipboard after a minute", 50 < time.time() - t < 66, time.time() - t)
def refused(d, a):
    d.person(False); d.tap("Site, App or File"); d.type("amber"); d.tap("Get"); time.sleep(2); ok("refused: nothing is shown", USER not in repr(seen(d)) and d.asked() > 0, seen(d)); d.look(d.T + "/refused.png"); d.key("Escape"); n = d.asked(); d.person(True); d.tap("Get"); ok("refused: Esc left what was typed; asked again, and allowed", says(d, USER) and d.asked() > n, seen(d))
def opened(d, a):
    unlock(d); d.tap(f"amber.example, {USER}"); d.tap("Copy username"); time.sleep(0.4); ok("open: the username is copied", d.pasted() == USER, d.pasted())
    d.tap("Copy password"); time.sleep(0.4); ok("open: the password is copied", d.pasted() == PASS); d.tap("Reveal"); time.sleep(0.4); ok("open: shown, and not told to a reader", PASS not in repr(d.tree()))
    d.tap("Open site"); d.wait(lambda: os.path.exists(d.T + "/opened"), "the opener"); ok("open: its site, by the desktop's opener", open(d.T + "/opened").read().strip() == "https://www.amber.example/", open(d.T + "/opened").read())
    d.tap("Edit"); d.tap("Username"); d.key("ctrl+a"); d.type("bob"); d.tap("Save"); ok("open: edited", says(d, "bob")); d.tap("Back"); d.tap("Lock"); says(d, "Unlock"); unlock(d); ok("open: the edit is there after another unlock", says(d, "amber.example, bob"))
def session_lock(d, a):
    unlock(d); says(d, "Lock"); d.mine.EmitSignal("org.freedesktop.login1.Session", "Lock", "", []); ok("the session locks: so does the vault", says(d, "Unlock", 4))
    unlock(d); says(d, "Lock"); d.login.EmitSignal("org.freedesktop.login1.Manager", "PrepareForSleep", "b", [True]); ok("the computer sleeps: the vault locks", says(d, "Unlock", 4))
def wrong(d, a):
    d.tap("Unlock"); keyless(d, "wrong"); ok("wrong: and the home is there again", says(d, "Unlock", 5) and a.poll() is None, seen(d))
    d.tap("Unlock"); files(d); d.tap("Choose your key"); time.sleep(1); ok("wrong: a dialog that is closed changes nothing", says(d, "Choose your key", 2)); d.tap("Cancel")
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
    a = d.app(APP); ok("never: the next start says that it may not be saved", says(d, "Your last change may not be saved. Check it."), seen(d)); time.sleep(1); d.tap("OK"); unlock(d); ok("never: and the vault opens, as it was", says(d, f"amber.example, {USER}"), seen(d))
def ended(d, a):
    """The session ends, or the computer is shut down, a moment after Save: on a disk that takes a second, on one that never answers, and with nothing to save."""
    def slow(d, a):
        a.terminate(); a.wait(); open(d.T + "/hang.c", "w").write(HANG); sp.run(["clang", "-shared", "-fPIC", d.T + "/hang.c", "-o", d.T + "/hang.so"], check=True)
        a = d.app(APP, env={"LD_PRELOAD": d.T + "/hang.so", "HANG_AT": "/slots/", "HANG_WHILE": d.T + "/away"}); d.there("Unlock"); time.sleep(1.5); unlock(d); d.tap(f"amber.example, {USER}"); d.tap("Edit"); d.tap("Username"); d.key("ctrl+a"); return a
    a = slow(d, a); d.type("bob"); open(d.T + "/away", "w").close(); d.tap("Save"); time.sleep(0.2); a.terminate(); time.sleep(1); ok("ended: it waits for the save", a.poll() is None, a.poll()); os.remove(d.T + "/away")
    t = time.time(); r = a.wait(12); ok("ended: then it ends, by that signal", r == -15 and time.time() - t < 3, (r, time.time() - t)); a = d.app(APP); d.there("Unlock"); time.sleep(1.5); unlock(d); ok("ended: what was saved is there", says(d, "amber.example, bob"), seen(d))
    a.terminate(); t = time.time(); r = a.wait(12); ok("ended: with nothing to save it is gone at once", r == -15 and time.time() - t < 1, (r, time.time() - t)); print(f"      after {time.time() - t:.2f} s")
    a = d.app(APP); d.there("Unlock"); time.sleep(1); a.terminate(); t = time.time(); r = a.wait(12); ok("ended: and locked, too", r == -15 and time.time() - t < 1, (r, time.time() - t))
    a = d.app(APP, env={"LD_PRELOAD": d.T + "/hang.so", "HANG_AT": "/slots/", "HANG_WHILE": d.T + "/away"}); d.there("Unlock"); time.sleep(1.5); unlock(d); d.tap("amber.example, bob"); d.tap("Edit"); d.tap("Username"); d.key("ctrl+a"); d.type("eve"); open(d.T + "/away", "w").close(); d.tap("Save"); time.sleep(0.2)
    a.terminate(); t = time.time(); r = a.wait(20); ok("ended: a disk that never answers holds it for some seconds, not for ever", r == -15 and 2 < time.time() - t < 12, (r, time.time() - t)); print(f"      after {time.time() - t:.1f} s")
def quits(d, a):
    """The window is closed a moment after Save, on a disk that takes two seconds, and on one that never answers."""
    a.terminate(); a.wait(); open(d.T + "/hang.c", "w").write(HANG); sp.run(["clang", "-shared", "-fPIC", d.T + "/hang.c", "-o", d.T + "/hang.so"], check=True)
    def begun(old, new):
        a = d.app(APP, env={"LD_PRELOAD": d.T + "/hang.so", "HANG_AT": "/slots/", "HANG_WHILE": d.T + "/away"}); d.there("Unlock"); time.sleep(1.5); unlock(d); d.tap(f"amber.example, {old}"); d.tap("Edit"); d.tap("Username"); d.key("ctrl+a"); d.type(new); open(d.T + "/away", "w").close(); d.tap("Save"); time.sleep(0.1); d.close_window(); return a
    a = begun(USER, "bob"); time.sleep(2); ok("quits: it waits for the save", a.poll() is None, a.poll()); os.remove(d.T + "/away"); r = a.wait(8); ok("quits: and ends well", r == 0, r)
    a = d.app(APP); d.there("Unlock"); time.sleep(1.5); unlock(d); ok("quits: what was saved is there", says(d, "amber.example, bob"), seen(d)); d.close_window(); a.wait(8)
    a = begun("bob", "eve"); t = time.time(); r = a.wait(40); took = time.time() - t; ok("quits: a disk that never answers holds it for some seconds, not for ever", took < 22, (r, took)); print(f"      after {took:.1f} s"); os.remove(d.T + "/away"); time.sleep(1)
    a = d.app(APP); ok("quits: the next start says that it may not be saved", says(d, "Your last change may not be saved. Check it."), seen(d)); d.tap("OK"); unlock(d); ok("quits: and the vault opens, as it was", says(d, "amber.example, bob"), seen(d))
def backup(d, a):
    to = d.T + "/two.backup"; unlock(d); r = saved(d, to); ok("backup: it says which file it is", r, seen(d))
    b = open(to, "rb").read(); ok("backup: this account's alone, and nothing in it to read", os.stat(to).st_mode & 0o777 == 0o600 and not any(w.encode() in b for w in (NAME, USER, PASS, "amber")), oct(os.stat(to).st_mode))
def restore(d, a):
    """A new computer: the backup and the picture are the whole vault."""
    def begin(): d.tap("Add vault"); files(d, W + "/kept/later.backup"); d.tap("Import backup"); r = says(d, "Backup loaded"); d.tap(WAY); d.tap("Continue"); return r
    d.tap("Continue"); ok("restore: the backup is read", begin(), seen(d)); keyless(d, "restore"); begin(); files(d, W + "/keys/picture.png"); d.tap("Choose your key"); d.tap("Vault name", t=30); d.type(NAME); d.tap("Open"); keyed(d, d.T + "/new"); ok("restore: the login is there", says(d, f"amber.example, {USER}", 20), seen(d))
SCENES = dict(locked_get=locked_get, refused=refused, opened=opened, session_lock=session_lock, wrong=wrong, closed=closed, never=never, ended=ended, quits=quits, backup=backup, restore=restore, join=join)
def scene(name, how):
    T = f"{W}/{name}-{how}"; shutil.rmtree(T, ignore_errors=True); os.makedirs(T + "/data") if name == "restore" else shutil.copytree(W + "/made/data", T + "/data"); os.chmod(T, 0o700); os.makedirs(T + "/bin")
    open(T + "/bin/xdg-open", "w").write(f'#!/bin/sh\necho "$1" > {T}/opened\n'); os.chmod(T + "/bin/xdg-open", 0o755)
    d = Desk(how, keep=T); d.env["PATH"] = T + "/bin:" + d.env["PATH"]
    try: d.reader(); a = d.app(APP); d.there("Continue" if name == "restore" else "Unlock"); time.sleep(1.5); SCENES[name](d, a)   # one looks before one clicks: with four of these at once the first moments are slow
    except Exception as e: ok(f"{name}: ran to its end", False, repr(e)); d.look(T + "/shot.png")
    finally: d.close()
if __name__ == "__main__":
    if sys.argv[3:4] == ["scene"]: scene(sys.argv[4], sys.argv[5]); sys.exit(Bad.any)
    how = [x for x in sys.argv[3:] if x in ("x11", "wayland")] or ["x11"]; which = [x for x in sys.argv[3:] if x in SCENES] or list(SCENES)
    if not os.path.isdir(W + "/made"): make()
    with ThreadPoolExecutor(4) as x: rs = list(x.map(lambda n: sp.run([sys.executable, __file__, I, W, "scene", *n], capture_output=True, text=True), [(n, h) for h in how for n in which]))
    out = "".join(r.stdout + r.stderr[-300:] * (r.returncode > 1) for r in rs); print(out, end=""); print(out.count("PASS "), "pass,", out.count("FAIL "), "fail"); sys.exit(any(r.returncode for r in rs) or Bad.any)
