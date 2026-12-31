#!/usr/bin/env python3.12
"""linux/ui_shell's services against the desktop's own programs, on a bus of its own.    services.py PROBE [part ...]
PROBE: linux/ui_shell/probe, built. Real here: dbus-daemon, GNOME Keyring's daemon, libsecret's secret-tool, xdg-desktop-portal with its GTK dialogs, polkitd
with its password check. Stand-ins (python3-dbusmock): logind, the notification service, the screen saver. Test words alone."""
import os, subprocess as sp, sys, tempfile, time, shutil, signal, dbus, dbus.lowlevel, dbusmock
probe, parts = os.path.abspath(sys.argv[1]), sys.argv[2:] or ["keyring", "plain", "wifi", "lock", "notice", "portal"]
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
def buses():
    for at in ("bus", "system"):
        bus = start("dbus-daemon", f"--config-file={T}/conf", "--nofork",
                    f"--address=unix:path={T}/{at}", "--print-address=1")
        if not line(bus, 15):
            raise RuntimeError(f"Private D-Bus daemon did not start for {at}")
    return dbus.bus.BusConnection(env["DBUS_SESSION_BUS_ADDRESS"]), dbus.bus.BusConnection(env["DBUS_SYSTEM_BUS_ADDRESS"])

def keyring():
    ok("no keyring runs: it says so, and not that a key is missing", p("keyring", "get", "a") == "no keyring", p("keyring", "get", "a"))
    def daemon(): d = start("gnome-keyring-daemon", "--foreground", "--unlock", "--components=secrets", stdin=sp.PIPE); d.stdin.write("test-password"); d.stdin.close(); time.sleep(1); return d
    d = daemon()
    ok("nothing is there yet", p("keyring", "get", "a") == "missing", p("keyring", "get", "a"))
    ok("a secret is kept and read", (p("keyring", "put", "a", "test-word-1"), p("keyring", "get", "a")) == ("kept", "there test-word-1"), p("keyring", "get", "a"))
    st = lambda *a, **k: go("secret-tool", *a, **k)
    # What a program that reads the bus sees: the agreed way asked for, and neither secret. The same watch does see what is sent plainly.
    w = start("dbus-monitor", "--session", "--monitor"); time.sleep(0.3); p("keyring", "put", "seen", "Unseen-word-1"); p("keyring", "get", "seen"); m = dbus.lowlevel.SignalMessage("/x", "x.y", "Z"); m.append(dbus.ByteArray(b"Seen-word-2")); session.send_message(m); session.flush(); time.sleep(0.3); w.terminate(); saw = w.stdout.read()
    hexed = lambda s: " ".join(f"{c:02x}" for c in s.encode()); ok("nobody on the bus sees a secret", "dh-ietf1024-sha256-aes128-cbc-pkcs7" in saw and "Seen-word-2" in saw and "Unseen-word-1" not in saw and hexed("Unseen-word-1") not in " ".join(saw.split()) and saw.count("CreateItem") >= 1, saw[-300:])
    # One session in 256 has a shared number that begins with a zero byte: many sessions, each read right. One after another, as the app
    # opens them. GNOME Keyring 46.1 aborts by itself (signal 5, "assertion 'client' failed") about once in 10,000 to 20,000 sessions, and in most runs with four at
    # once, whichever code asks (reports/production/notices.md). So a daemon that ended so is started again, three times at most, and that session asked
    # once more; a wrong answer from a daemon that lives is a fault at once.
    gone = 0
    def read():
        nonlocal d, gone
        while True:
            if p("keyring", "get", "seen") == "there Unseen-word-1": return True
            time.sleep(0.3)
            if d.poll() != -signal.SIGTRAP or gone == 3: return False
            gone += 1; d = daemon()
    t = time.time(); n = 1200
    good = next((i for i in range(n) if not read()), n)   # the first that is wrong ends it
    ok(f"{n} sessions, each with a key of its own", good == n, good); print(f"      {1000 * (time.time() - t) / n:.1f} ms each, the program's start with it; the daemon ended by itself {gone} times"); p("keyring", "drop", "seen")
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

def plain():
    """A service that knows no other way than the plain one, and one that refuses for another reason."""
    m = dbus.Interface(mock("session", "org.freedesktop.secrets", "/org/freedesktop/secrets", "org.freedesktop.Secret.Service"), "org.freedesktop.DBus.Mock")
    S = "org.freedesktop.Secret.Service"; m.AddMethod(S, "SearchItems", "a{ss}", "aoao", "ret = ([dbus.ObjectPath('/i')], [])"); m.AddObject("/i", "org.freedesktop.Secret.Item", {}, [("GetSecret", "o", "(oayays)", "ret = (dbus.ObjectPath('/s'), dbus.ByteArray(b''), dbus.ByteArray(b'plain-word'), 'text/plain')")])
    how = lambda e: m.AddMethod(S, "OpenSession", "sv", "vo", f"if args[0] != 'plain': raise dbus.exceptions.DBusException('no', name='{e}')\nret = (dbus.String('', variant_level=1), dbus.ObjectPath('/s'))")
    how("org.freedesktop.DBus.Error.NotSupported"); ok("a service that does not know the way is spoken to plainly", p("keyring", "get", "a") == "there plain-word", p("keyring", "get", "a"))
    how("org.freedesktop.DBus.Error.AccessDenied"); ok("any other refusal is one: nothing goes plainly", p("keyring", "get", "a") == "no keyring", p("keyring", "get", "a"))
    m.AddMethod(S, "OpenSession", "sv", "vo", "ret = (dbus.ByteArray(b'\\x01', variant_level=1), dbus.ObjectPath('/s'))"); ok("a service that would make the key 1 is refused", p("keyring", "get", "a") == "no keyring", p("keyring", "get", "a"))

def mock(bus, name, path, iface):
    child = start(sys.executable, "-m", "dbusmock", "--" + bus, name, path, iface)
    connection = session if bus == "session" else system
    deadline = time.monotonic() + 10
    while not connection.name_has_owner(name):
        if child.poll() is not None or time.monotonic() >= deadline:
            raise RuntimeError(f"Private D-Bus mock did not acquire {name}")
        time.sleep(0.03)
    return connection.get_object(name, path)

def wifi():
    """Join, before a stand-in for NetworkManager. The real one has not been asked: no radio is here."""
    ok("no NetworkManager: no Join", p("wifi") == "false" and p("wifi", "Amber", "x") == "NetworkManager is not available", p("wifi", "Amber", "x"))
    N = "org.freedesktop.NetworkManager"; R = "/org/freedesktop/NetworkManager"; root = mock("system", N, R, N); m = dbus.Interface(root, "org.freedesktop.DBus.Mock"); S = N + ".Settings"
    m.AddMethod(N, "GetDevices", "", "ao", f"ret = [dbus.ObjectPath('{R}/Devices/1')]"); m.AddObject(R + "/Devices/1", N + ".Device", {"DeviceType": dbus.UInt32(1)}, [])
    ok("NetworkManager is there", p("wifi") == "true"); ok("a cable alone: no adapter", p("wifi", "Amber", "x") == "No Wi-Fi adapter")
    m.AddMethod(N, "GetDevices", "", "ao", f"ret = [dbus.ObjectPath('{R}/Devices/1'), dbus.ObjectPath('{R}/gone'), dbus.ObjectPath('{R}/Devices/2')]"); m.AddObject(R + "/Devices/2", N + ".Device", {"DeviceType": dbus.UInt32(2)}, [])
    m.AddObject(R + "/Settings", S, {}, [("GetConnectionByUuid", "s", "o", "raise dbus.exceptions.DBusException('no', name='org.freedesktop.NetworkManager.Settings.InvalidConnection')"), ("AddConnection", "a{sa{sv}}", "o", f"ret = dbus.ObjectPath('{R}/Settings/9')")])
    m.AddObject(R + "/Settings/9", S + ".Connection", {}, [("Update", "a{sa{sv}}", "", ""), ("Delete", "", "", "")]); s, c = (dbus.Interface(system.get_object(N, R + x), "org.freedesktop.DBus.Mock") for x in ("/Settings", "/Settings/9"))
    m.AddObject(R + "/Active/3", N + ".Connection.Active", {"State": dbus.UInt32(2)}, []); active = dbus.Interface(system.get_object(N, R + "/Active/3"), "org.freedesktop.DBus.Mock"); m.AddMethod(N, "ActivateConnection", "ooo", "o", f"ret = dbus.ObjectPath('{R}/Active/3')")
    last = lambda o, f: [x for x in o.GetCalls() if x[1] == f][-1][2]; count = lambda o, f: len([x for x in o.GetCalls() if x[1] == f])
    r = p("wifi", "Amber né", "test-pass-9"); ok("joined", r == "joined", r); got = last(s, "AddConnection")[0]; ok("on the radio, not the cable", str(last(m, "ActivateConnection")[1]) == R + "/Devices/2")
    ok("what NetworkManager is given", bytes(got["802-11-wireless"]["ssid"]).decode() == "Amber né" and got["802-11-wireless-security"] == {"key-mgmt": "wpa-psk", "psk": "test-pass-9"} and got["connection"]["id"] == "Amber né" and set(got) == {"connection", "802-11-wireless", "802-11-wireless-security", "ipv4", "ipv6"})
    p("wifi", "Open", ""); bare = last(s, "AddConnection")[0]; ok("without a password it is open", "802-11-wireless-security" not in bare and "security" not in bare["802-11-wireless"])
    s.AddMethod(S, "GetConnectionByUuid", "s", "o", f"ret = dbus.ObjectPath('{R}/Settings/9')"); n = count(s, "AddConnection"); r = p("wifi", "Amber né", "another-one")
    ok("a second time, with another password: its own is changed, none is added or deleted", r == "joined" and last(c, "Update")[0]["802-11-wireless-security"]["psk"] == "another-one" and n == count(s, "AddConnection") and not count(c, "Delete") and last(s, "GetConnectionByUuid")[0] == got["connection"]["uuid"], r)
    active.UpdateProperties(N + ".Connection.Active", {"State": dbus.UInt32(4)}); ok("a wrong password: it says it did not connect", p("wifi", "Amber né", "test-pass-9") == "it did not connect")
    active.UpdateProperties(N + ".Connection.Active", {"State": dbus.UInt32(1)}); q = start(probe, "wifi", "Amber né", "test-pass-9"); time.sleep(1.5); active.UpdateProperties(N + ".Connection.Active", {"State": dbus.UInt32(2)}); ok("it waits while it connects", line(q) == "joined")
    m.AddMethod(N, "ActivateConnection", "ooo", "o", "raise dbus.exceptions.DBusException('Insufficient privileges', name='org.freedesktop.NetworkManager.PermissionDenied')"); ok("refused: NetworkManager's own words", p("wifi", "Amber né", "test-pass-9") == "Insufficient privileges")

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
    ok("no notification service after window failure", start(probe, "window-error").wait(10) == 0)
    ok("nobody shows notices: no number", p("notice", "words") == "shown 0 0", p("notice", "words"))
    m = dbus.Interface(mock("session", "org.freedesktop.Notifications", "/org/freedesktop/Notifications", "org.freedesktop.Notifications"), "org.freedesktop.DBus.Mock")
    m.AddMethod("", "Notify", "susssasa{sv}i", "u", "ret = args[1] or 7"); m.AddMethod("", "CloseNotification", "u", "", "self.EmitSignal('', 'NotificationClosed', 'uu', [args[0], 3])")
    q = start(probe, "notice", "test words"); ok("shown, and the second in the first one's place", line(q) == "shown 7 7")
    c = [x for x in m.GetCalls() if x[1] == "Notify"][-1][2]
    ok("what is sent", list(c[:5]) == ["Vulti", 7, "vulti-blood", "Vulti", "test words again"] and list(c[5]) == ["default", "Open Vulti"] and dict(c[6]) == {"desktop-entry": "vulti-blood"} and c[7] == 0, c)
    m.EmitSignal("", "ActionInvoked", "us", [8, "default"]); m.EmitSignal("", "ActionInvoked", "us", [7, "default"])
    ok("a click on it is heard, on another's is not; and it is closed", (line(q), line(q)) == ("Clicked", "Closed"))

    p("window-error")
    c = [x for x in m.GetCalls() if x[1] == "Notify"][-1][2]
    ok("window failure has no action, private detail or persistent reminder", list(c[:5]) == [
        "Vulti", 0, "vulti-blood", "Vulti could not open a window",
        "Check your desktop session and Vulkan graphics driver, then try again."
    ] and not c[5] and dict(c[6]) == {"desktop-entry": "vulti-blood"} and c[7] == -1, c)

def portal():
    ok("no portal: nobody", p("open", "one") == "nobody"); ok("no portal: nobody says dark or light", p("dark") == "nobody says")
    # A portal that answers by itself, for what the dialogs give back; the real one is driven in portal.py.
    m = dbus.Interface(mock("session", "org.freedesktop.portal.Desktop", "/org/freedesktop/portal/desktop", "org.freedesktop.portal.FileChooser"), "org.freedesktop.DBus.Mock")
    portal_service = kids[-1]
    def answers(code, uris):
        u = "dbus.Array([" + ",".join(repr(x) for x in uris) + "], signature='s')"
        for f in ("OpenFile", "SaveFile"): m.AddMethod("org.freedesktop.portal.FileChooser", f, "ssa{sv}", "o",
            "path = '/org/freedesktop/portal/desktop/request/' + kwargs_sender + '/' + args[2]['handle_token']".replace("kwargs_sender", "'x'") + f"\nself.EmitSignalDetailed('org.freedesktop.portal.Request', 'Response', 'ua{{sv}}', [{code}, {{'uris': {u}}}], {{'path': path}})\nret = dbus.ObjectPath(path)")
    answers(0, ["file:///home/a/b%20c.png", "file:///tmp/%C3%BC.jpg"]); ok("two files", p("open", "many") == "path /home/a/b c.png\npath /tmp/ü.jpg", p("open", "many"))
    c = [x for x in m.GetCalls() if x[1] == "OpenFile"][-1][2]
    ok("what is asked for", bool(c[2]["multiple"]) and not c[2]["directory"] and str(c[2]["filters"][0][1][0][1]) == "*.[pP][nN][gG]", c)
    for kind in ("one", "folder"):
        ok("refuse two paths for " + kind, p("open", kind) == "nobody")
    ok("refuse two save destinations", p("save", "x.csv") == "nobody")
    answers(0, ["FiLe://LOCALHOST/home/a/Bild%20A.png", "FILE:/tmp/%C3%BC.jpg"])
    ok("local file URIs preserve filename case", p("open", "many") == "path /home/a/Bild A.png\npath /tmp/ü.jpg")
    for uri in ("file://host/path", "FILE://LOCALHOST.eXample/x", "file:///x%00y", "file:///bad%"):
        answers(0, ["file:///tmp/first.png", uri, "file:///tmp/last.png"])
        ok("refuse incomplete selection with " + uri, p("open", "many") == "nobody")
    answers(0, []); ok("empty success has no path", p("open", "many") == "nobody")
    answers(0, ["file:///tmp/only.png"]); ok("a single path is valid for multiple", p("open", "many") == "path /tmp/only.png")
    answers(0, ["file:///tmp/Folder%20A"]); ok("one folder", p("open", "folder") == "path /tmp/Folder A")
    answers(1, []); ok("the person closes it", p("open", "one") == "cancelled", p("open", "one"))
    answers(2, []); ok("it breaks off", p("open", "one") == "nobody")
    answers(0, ["file:///home/a/x.csv"]); ok("where to save", p("save", "x.csv") == "path /home/a/x.csv")
    ok("with the name it begins with", str([x for x in m.GetCalls() if x[1] == "SaveFile"][-1][2][2]["current_name"]) == "x.csv")
    m.AddMethod("org.freedesktop.portal.Settings", "Read", "ss", "v", "ret = dbus.UInt32(1, variant_level=1)"); ok("dark, by an old portal", p("dark") == "dark", p("dark"))
    ok("appearance falls back to Read", p("appearance") == "1")
    m.AddMethod("org.freedesktop.portal.Settings", "ReadOne", "ss", "v", "ret = dbus.UInt32(2)"); ok("light, by a new one", p("dark") == "light", p("dark"))
    ok("appearance falls back to ReadOne", p("appearance") == "0")
    m.AddMethod("org.freedesktop.portal.Settings", "ReadAll", "as", "a{sa{sv}}",
                "ret = {'org.freedesktop.appearance': {'color-scheme': dbus.UInt32(1), 'reduced-motion': dbus.UInt32(1)}}")
    ok("dark and reduced motion together", p("appearance") == "3")
    keys = [x for x in m.GetCalls() if x[1] == "ReadAll"][-1][2][0]
    ok("appearance and GNOME interface requested", list(keys) == ["org.freedesktop.appearance", "org.gnome.desktop.interface"])
    m.AddMethod("org.freedesktop.portal.Settings", "ReadAll", "as", "a{sa{sv}}",
                "ret = {'org.gnome.desktop.interface': {'gtk-theme': dbus.String('Adwaita-dark')}}")
    ok("GNOME theme alone", p("appearance") == "1")
    m.AddMethod("org.freedesktop.portal.Settings", "ReadAll", "as", "a{sa{sv}}",
                "ret = {'org.freedesktop.appearance': {'color-scheme': dbus.UInt32(2)}, 'org.gnome.desktop.interface': {'gtk-theme': dbus.String('Adwaita-dark')}}")
    ok("explicit light wins over a dark theme", p("appearance") == "0")
    m.AddMethod("org.freedesktop.portal.Settings", "ReadAll", "as", "a{sa{sv}}",
                "ret = {'org.gnome.desktop.interface': {'enable-animations': dbus.Boolean(False)}}")
    ok("GNOME disabled animations", p("appearance") == "2")
    m.AddMethod("org.freedesktop.portal.Settings", "ReadAll", "as", "a{sa{sv}}",
                "ret = {'org.freedesktop.appearance': {'reduced-motion': dbus.UInt32(1)}, 'org.gnome.desktop.interface': {'enable-animations': dbus.Boolean(True)}}")
    ok("portal motion reduction wins", p("appearance") == "2")

    # Open dialogs outlive the method call. If the desktop portal itself
    # goes away, it can no longer send the signal that normally ends them.
    m.ClearCalls()
    for member in ("OpenFile", "SaveFile"):
        m.AddMethod("org.freedesktop.portal.FileChooser", member, "ssa{sv}", "o",
                    "ret = dbus.ObjectPath('/org/freedesktop/portal/desktop/request/x/' + args[2]['handle_token'])")
    dialogs = [start(probe, "open", "one"), start(probe, "save", "fixture.csv")]
    deadline = time.monotonic() + 10
    while not {"OpenFile", "SaveFile"} <= {str(x[1]) for x in m.GetCalls()}:
        if time.monotonic() >= deadline:
            raise RuntimeError("Pending mock file dialogs did not start")
        time.sleep(0.03)
    ok("pending dialogs wait for the portal", all(q.poll() is None for q in dialogs))
    portal_service.terminate()
    portal_service.wait(5)
    for name, q in zip(("Open", "Save"), dialogs):
        ok(name + " finishes when the portal exits", line(q) == "nobody")

try:
    session, system = buses()
    for x in parts: globals()[x]()
finally:
    for k in reversed(kids): k.poll() is None and k.kill()
    shutil.rmtree(T, ignore_errors=True)
print("all good" if not bad else f"{bad} failed"); sys.exit(bad > 0)
