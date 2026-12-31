"""The daily reminder, by the running app and by the desktop's timer (`vulti-blood --remind`), with a notification service that answers by itself.
  /usr/bin/python3.12 reminder.py INSTALLED"""
import os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from desk import Desk
# The notice comes after ten in the morning alone. Run earlier in the day, the test lives where it is afternoon: nothing of it is left out.
if time.localtime().tm_hour < 11: os.environ["TZ"] = f"Etc/GMT{time.gmtime().tm_hour - 14:+d}"; time.tzset()
bad = 0; app = os.path.abspath(sys.argv[1]) + "/bin/vulti-blood"
def ok(name, good, saw=""):
    global bad
    bad += not good; print(("PASS " if good else "FAIL ") + name + ("" if good else f": {saw!r}"), flush=True)
d = Desk("x11"); N = "org.freedesktop.Notifications"; F = d.T + "/data/vulti-blood"
try:
    m = d.mock("session", N, "/org/freedesktop/Notifications", N); m.AddMethod(N, "Notify", "susssasa{sv}i", "u", "ret = dbus.UInt32(7)"); m.AddMethod(N, "CloseNotification", "u", "", "")
    said = lambda: [c for c in m.GetCalls() if c[1] == "Notify"]; os.makedirs(F, 0o700, exist_ok=True)
    now = time.time(); ten = time.mktime(time.localtime(now)[:3] + (10, 0, 0, 0, 0, -1)); passed = now >= ten
    def put(oldest, fired=None):
        open(F + "/reminder", "w").write(f"{int(oldest)}\n2 passwords wait")
        if fired is None and os.path.exists(F + "/reminder.fired"): os.remove(F + "/reminder.fired")
        if fired is not None: open(F + "/reminder.fired", "w").write(str(int(fired)))
    def remind(wait=4):
        n = len(said()); p = d.app(app, "--remind"); t = time.time()
        while time.time() - t < wait and p.poll() is None and len(said()) == n: time.sleep(0.05)
        return p, len(said()) - n
    p, n = remind(); ok("nothing waits: nothing is shown, and it ends", n == 0 and p.wait(3) == 0)
    put(ten - 11 * 3600); p, n = remind(); ok("less than twelve hours at ten: nothing", n == 0 and p.wait(3) == 0)
    if passed:
        put(ten - 13 * 3600, ten - 3600)
        for failure in ("ret = dbus.UInt32(0)", "raise dbus.exceptions.DBusException('no', name='org.freedesktop.DBus.Error.AccessDenied')"):
            m.AddMethod(N, "Notify", "susssasa{sv}i", "u", failure)
            p, n = remind()
            ok("a refused notice leaves the earlier marker intact", n == 1 and p.wait(5) == 0 and open(F + "/reminder.fired").read() == str(int(ten - 3600)))
        m.AddMethod(N, "Notify", "susssasa{sv}i", "u", "ret = dbus.UInt32(7)")
    else:
        put(ten - 13 * 3600)
    p, n = remind(); ok("more than twelve hours: one notice, after ten alone", n == (1 if passed else 0), n)
    if passed:
        c = said()[-1][2]; ok("its words, and nothing else", (str(c[3]), str(c[4])) == ("Vulti", "2 passwords wait"), c); time.sleep(0.3); ok("it stays for a click", p.poll() is None)
        q, n = remind(1); ok("a second look that day shows none", n == 0 and q.wait(3) == 0)
        m.EmitSignal(N, "NotificationClosed", "uu", [8, 2]); time.sleep(0.3); ok("another program's notice is not ours", p.poll() is None); m.EmitSignal(N, "NotificationClosed", "uu", [7, 2]); ok("closed: it ends", p.wait(3) == 0)
        put(ten - 13 * 3600, ten - 3600); p, n = remind(); ok("yesterday's does not stop today's", n == 1); d.reader(); m.EmitSignal(N, "ActionInvoked", "us", [7, "default"])
        ok("clicked: the timer process keeps the app open", bool(d.there("Continue", t=8)) and p.poll() is None)
        d.close_window(); ok("closing the window ends the timer process", p.wait(8) == 0)
        put(ten - 13 * 3600); a = d.app(app); n = len(said()); d.there("Continue")
        # An app without a vault has nothing that waits: it takes the note away at its first count.
        time.sleep(2); print("      with the app running:", len(said()) - n, "shown;", "note there" if os.path.exists(F + "/reminder") else "note gone"); q, k = remind(1); ok("beside a running app the timer's look is over at once", k == 0 and q.wait(3) == 0)
except Exception as e: ok("ran to its end", False, repr(e)); print(open(d.T + "/err").read()[-500:])
finally: d.close(); os.system(f"pkill -f '^{app}$'")
sys.exit(bad > 0)
