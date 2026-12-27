#!/usr/bin/env python3.12
"""linux/ui_shell's services against the desktop's own programs, on a bus of its own.    services.py PROBE [part ...]
PROBE: linux/ui_shell/probe, built. Real here: dbus-daemon, GNOME Keyring's daemon, libsecret's secret-tool, xdg-desktop-portal with its GTK dialogs, polkitd
with its password check. Stand-ins (python3-dbusmock): logind, the notification service, the screen saver. Test words alone."""
import os, subprocess as sp, sys, tempfile, time, shutil, signal, dbus, dbusmock
probe, parts = os.path.abspath(sys.argv[1]), sys.argv[2:] or ["keyring", "lock", "notice", "portal"]
T = tempfile.mkdtemp(prefix="vsvc"); os.chmod(T, 0o700); kids = []; bad = 0
env = {k: v for k, v in os.environ.items() if k not in ("DISPLAY", "WAYLAND_DISPLAY", "XDG_SESSION_ID")}
env.update(HOME=T, XDG_RUNTIME_DIR=T, XDG_DATA_HOME=T + "/data", DBUS_SESSION_BUS_ADDRESS=f"unix:path={T}/bus", DBUS_SYSTEM_BUS_ADDRESS=f"unix:path={T}/system")
os.environ.update({k: env[k] for k in ("DBUS_SESSION_BUS_ADDRESS", "DBUS_SYSTEM_BUS_ADDRESS")})
def ok(name, good, saw=""):
    global bad; bad += not good; print(("PASS " if good else "FAIL ") + name + ("" if good else f": {saw!r}"), flush=True)
def go(*a, stdin=None, timeout=15):
    try: return sp.run(a, env=env, input=stdin, text=True, capture_output=True, timeout=timeout).stdout.strip()
    except sp.TimeoutExpired as e: return "TIMEOUT " + str(e.stdout)
def start(*a, **k): p = sp.Popen(a, env=env, text=True, stdout=k.pop("stdout", sp.PIPE), stderr=sp.DEVNULL, **k); kids.append(p); return p
def p(*a, **k): return go(probe, *a, **k)
def line(q, wait=5):
    import select
    # An enum says its type first: "Event.Sleep".
    return q.stdout.readline().strip().removeprefix("Event.").removeprefix("Heard.") if select.select([q.stdout], [], [], wait)[0] else ""

# A bus that starts no services by itself: what runs is what a test started.
open(T + "/conf", "w").write('<!DOCTYPE busconfig PUBLIC "-//freedesktop//DTD D-Bus Bus Configuration 1.0//EN" "http://www.freedesktop.org/standards/dbus/1.0/busconfig.dtd"><busconfig><listen>unix:tmpdir=/tmp</listen>'
    '<auth>EXTERNAL</auth><policy context="default"><allow send_destination="*" eavesdrop="true"/><allow eavesdrop="true"/><allow own="*"/></policy></busconfig>')
for at in ("bus", "system"):
    start("dbus-daemon", f"--config-file={T}/conf", "--nofork", f"--address=unix:path={T}/{at}")
    for _ in range(100):
        if os.path.exists(f"{T}/{at}"): break
        time.sleep(0.03)
session, system = dbus.bus.BusConnection(env["DBUS_SESSION_BUS_ADDRESS"]), dbus.bus.BusConnection(env["DBUS_SYSTEM_BUS_ADDRESS"])

def keyring():
    ok("no keyring runs: it says so, and not that a key is missing", p("keyring", "get", "a") == "no keyring", p("keyring", "get", "a"))
    d = start("gnome-keyring-daemon", "--foreground", "--unlock", "--components=secrets", stdin=sp.PIPE); d.stdin.write("test-password"); d.stdin.close(); time.sleep(1)
    ok("nothing is there yet", p("keyring", "get", "a") == "missing", p("keyring", "get", "a"))
    ok("a secret is kept and read", (p("keyring", "put", "a", "test-word-1"), p("keyring", "get", "a")) == ("kept", "there test-word-1"), p("keyring", "get", "a"))
    st = lambda *a, **k: go("secret-tool", *a, **k)
    ok("libsecret reads it", st("lookup", "app", "vulti-test", "name", "a") == "test-word-1", st("lookup", "app", "vulti-test", "name", "a"))
    ok("written again, there is one", p("keyring", "put", "a", "test-word-2") == "kept" and st("search", "--all", "app", "vulti-test").count("secret =") == 1 and p("keyring", "get", "a") == "there test-word-2", st("search", "--all", "app", "vulti-test"))
    st("store", "--label=Vulti", "app", "vulti-test", "name", "b", "xdg:schema", "org.vulti.Desktop", stdin="from libsecret")
    ok("and it reads libsecret's", p("keyring", "get", "b") == "there from libsecret", p("keyring", "get", "b"))
    long = "x" * 60000
    ok("60,000 bytes", p("keyring", "put", "c", long) == "kept" and p("keyring", "get", "c") == "there " + long)
    ok("dropped, it is missing, and the others stay", p("keyring", "drop", "a") == "gone" and p("keyring", "get", "a") == "missing" and p("keyring", "get", "b") == "there from libsecret")
    ok("dropping what is not there is no fault", p("keyring", "drop", "a") == "gone")
    d.kill(); d.wait(); time.sleep(0.3)
    # Locked again and nobody to type the password: never "missing", or a new key would be made over the old one.
    e = start("gnome-keyring-daemon", "--foreground", "--components=secrets"); time.sleep(1)
    r = go(probe, "keyring", "get", "b", timeout=20)
    ok("a locked keyring that nobody opens is not a missing key", r not in ("missing",) and "from libsecret" not in r, r); e.kill()

def mock(bus, name, path, iface): start("/usr/bin/python3.12", "-m", "dbusmock", "--" + bus, name, path, iface); time.sleep(0.8); return (session if bus == "session" else system).get_object(name, path)

def lock():
    q = start(probe, "lock", "system"); ok("without logind it listens all the same", line(q) == "listening"); q.kill()
    root = mock("system", "org.freedesktop.login1", "/org/freedesktop/login1", "org.freedesktop.login1.Manager"); m = dbus.Interface(root, "org.freedesktop.DBus.Mock")
    me = "/org/freedesktop/login1/session/_31"
    for f in ("GetSession", "GetSessionByPID"): m.AddMethod("org.freedesktop.login1.Manager", f, "s" if f == "GetSession" else "u", "o", f'ret = dbus.ObjectPath("{me}")')
    m.AddObject(me, "org.freedesktop.login1.Session", {"LockedHint": False, "Active": True}, []); s = dbus.Interface(system.get_object("org.freedesktop.login1", me), "org.freedesktop.DBus.Mock")
    q = start(probe, "lock", "system"); ok("it finds its session", line(q) == "listening " + me)
    def after(f): f(); return line(q, 1.5)
    ok("the screen locks (Super+L sets the hint)", after(lambda: s.UpdateProperties("org.freedesktop.login1.Session", {"LockedHint": True})) == "ScreenLocked")
    ok("unlocking is nothing", after(lambda: s.UpdateProperties("org.freedesktop.login1.Session", {"LockedHint": False})) == "")
    ok("loginctl lock-session", after(lambda: s.EmitSignal("org.freedesktop.login1.Session", "Lock", "", [])) == "ScreenLocked")
    ok("another session takes the screen", after(lambda: s.UpdateProperties("org.freedesktop.login1.Session", {"Active": False})) == "OtherAccount")
    ok("sleep", after(lambda: m.EmitSignal("org.freedesktop.login1.Manager", "PrepareForSleep", "b", [True])) == "Sleep")
    ok("waking is nothing", after(lambda: m.EmitSignal("org.freedesktop.login1.Manager", "PrepareForSleep", "b", [False])) == ""); q.kill()
    v = dbus.Interface(mock("session", "org.freedesktop.ScreenSaver", "/org/freedesktop/ScreenSaver", "org.freedesktop.ScreenSaver"), "org.freedesktop.DBus.Mock")
    q = start(probe, "lock", "session"); line(q)
    ok("a screen saver that logind does not hear of", after(lambda: v.EmitSignal("org.freedesktop.ScreenSaver", "ActiveChanged", "b", [True])) == "ScreenLocked"); q.kill()

def notice():
    ok("nobody shows notices: no number", p("notice", "words") == "shown 0 0", p("notice", "words"))
    m = dbus.Interface(mock("session", "org.freedesktop.Notifications", "/org/freedesktop/Notifications", "org.freedesktop.Notifications"), "org.freedesktop.DBus.Mock")
    m.AddMethod("", "Notify", "susssasa{sv}i", "u", "ret = args[1] or 7"); m.AddMethod("", "CloseNotification", "u", "", "self.EmitSignal('', 'NotificationClosed', 'uu', [args[0], 3])")
    q = start(probe, "notice", "test words"); ok("shown, and the second in the first one's place", line(q) == "shown 7 7")
    c = [x for x in m.GetCalls() if x[1] == "Notify"][-1][2]
    ok("what is sent", list(c[:5]) == ["Vulti", 7, "vulti-blood", "Vulti", "test words again"] and list(c[5]) == ["default", "Open Vulti"] and dict(c[6]) == {"desktop-entry": "vulti-blood"} and c[7] == 0, c)
    m.EmitSignal("", "ActionInvoked", "us", [8, "default"]); m.EmitSignal("", "ActionInvoked", "us", [7, "default"])
    ok("a click on it is heard, on another's is not; and it is closed", (line(q), line(q)) == ("Clicked", "Closed"))

def portal():
    ok("no portal: nobody", p("open", "one") == "nobody"); ok("no portal: nobody says dark or light", p("dark") == "nobody says")
    # A portal that answers by itself, for what the dialogs give back; the real one is driven in portal.py.
    m = dbus.Interface(mock("session", "org.freedesktop.portal.Desktop", "/org/freedesktop/portal/desktop", "org.freedesktop.portal.FileChooser"), "org.freedesktop.DBus.Mock")
    def answers(code, uris):
        u = "dbus.Array([" + ",".join(repr(x) for x in uris) + "], signature='s')"
        for f in ("OpenFile", "SaveFile"): m.AddMethod("org.freedesktop.portal.FileChooser", f, "ssa{sv}", "o",
            "path = '/org/freedesktop/portal/desktop/request/' + kwargs_sender + '/' + args[2]['handle_token']".replace("kwargs_sender", "'x'") + f"\nself.EmitSignalDetailed('org.freedesktop.portal.Request', 'Response', 'ua{{sv}}', [{code}, {{'uris': {u}}}], {{'path': path}})\nret = dbus.ObjectPath(path)")
    answers(0, ["file:///home/a/b%20c.png", "file:///tmp/%C3%BC.jpg"]); ok("two files", p("open", "many") == "path /home/a/b c.png\npath /tmp/ü.jpg", p("open", "many"))
    c = [x for x in m.GetCalls() if x[1] == "OpenFile"][-1][2]
    ok("what is asked for", bool(c[2]["multiple"]) and not c[2]["directory"] and str(c[2]["filters"][0][1][0][1]) == "*.[pP][nN][gG]", c)
    answers(1, []); ok("the person closes it", p("open", "one") == "cancelled", p("open", "one"))
    answers(2, []); ok("it breaks off", p("open", "one") == "nobody")
    answers(0, ["file:///home/a/x.csv"]); ok("where to save", p("save", "x.csv") == "path /home/a/x.csv")
    ok("with the name it begins with", str([x for x in m.GetCalls() if x[1] == "SaveFile"][-1][2][2]["current_name"]) == "x.csv")
    m.AddMethod("org.freedesktop.portal.Settings", "Read", "ss", "v", "ret = dbus.UInt32(1, variant_level=1)"); ok("dark, by an old portal", p("dark") == "dark", p("dark"))
    m.AddMethod("org.freedesktop.portal.Settings", "ReadOne", "ss", "v", "ret = dbus.UInt32(2)"); ok("light, by a new one", p("dark") == "light", p("dark"))

try:
    for x in parts: globals()[x]()
finally:
    for k in reversed(kids): k.poll() is None and k.kill()
    shutil.rmtree(T, ignore_errors=True)
print("all good" if not bad else f"{bad} failed"); sys.exit(bad > 0)
