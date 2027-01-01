"""A desktop of its own for one test, and a person in front of it: Xvfb with openbox, or Sway without a screen; two buses; GNOME Keyring's daemon; stand-ins
for polkit's authority (its answer is set by the test, and what was asked is counted) and for logind. The person sees by tesseract, and clicks and types as one
does. Test vaults alone."""
import socket, fcntl, os, subprocess as sp, time, tempfile, shutil, re, json, sys, select
from urllib.parse import quote
import dbus
from PIL import Image, ImageChops, ImageOps
PYTHON = os.environ.get("VB_LINUX_PYTHON", "/usr/bin/python3.12")
here = os.path.dirname(os.path.abspath(__file__))

# Brings "lo" up (SIOCSIFFLAGS: UP and RUNNING), then becomes the program asked for.
LO_UP = "import fcntl,os,socket,struct,sys; s=socket.socket(); fcntl.ioctl(s,0x8914,struct.pack('16sH14x',b'lo',0x41)); s.close(); os.execvp(sys.argv[1],sys.argv[1:])"
STATES = dict(active=1, checked=4, collapsed=5, editable=7, enabled=8, expandable=9, expanded=10, focusable=11, focused=12, modal=16, selectable=22, selected=23, sensitive=24, showing=25, visible=30, indeterminate=32, checkable=41, has_popup=42, read_only=43)
class Desk:
    def __init__(s, how="x11", size=(1000, 900), keyring=True, keep=None):
        s.how, s.size, s.kids = how, size, []
        s.T = keep or tempfile.mkdtemp(prefix="vdesk"); os.makedirs(s.T, exist_ok=True); os.chmod(s.T, 0o700); s.keep = bool(keep)
        s.env = {k: v for k, v in os.environ.items() if k not in ("DISPLAY", "WAYLAND_DISPLAY", "XDG_SESSION_ID", "LANGUAGE", "LC_ALL", "_JAVA_OPTIONS", "JAVA_TOOL_OPTIONS")}
        s.env.update(HOME=s.T, XDG_RUNTIME_DIR=s.T, XDG_DATA_HOME=s.T + "/data", XDG_CONFIG_HOME=s.T + "/config", USER="tester", GSETTINGS_BACKEND="memory", LANG="en_US.UTF-8", DBUS_SESSION_BUS_ADDRESS=f"unix:path={s.T}/bus",
            DBUS_SYSTEM_BUS_ADDRESS=f"unix:path={s.T}/system", VK_ICD_FILENAMES=os.environ.get("VK_ICD_FILENAMES", "/usr/share/vulkan/icd.d/lvp_icd.json"))
        for f in ("bus", "system"):
            if os.path.exists(f"{s.T}/{f}"): os.remove(f"{s.T}/{f}")
        open(s.T + "/conf", "w").write('<!DOCTYPE busconfig PUBLIC "-//freedesktop//DTD D-Bus Bus Configuration 1.0//EN" "http://www.freedesktop.org/standards/dbus/1.0/busconfig.dtd"><busconfig><listen>unix:tmpdir=/tmp</listen>'
            '<auth>EXTERNAL</auth><policy context="default"><allow send_destination="*" eavesdrop="true"/><allow eavesdrop="true"/><allow own="*"/></policy></busconfig>')
        # A socket path can exist before listen(). Wait for each daemon's
        # readiness line so a loaded builder doesn't race the first connection.
        for f in ("bus", "system"):
            bus = s.start("dbus-daemon", f"--config-file={s.T}/conf", "--nofork",
                          f"--address=unix:path={s.T}/{f}", "--print-address=1", stdout=sp.PIPE)
            if not select.select([bus.stdout], [], [], 15)[0] or not bus.stdout.readline().strip():
                s.close()
                raise RuntimeError(f"private {f} bus did not start")
        s.session, s.system = dbus.bus.BusConnection(s.env["DBUS_SESSION_BUS_ADDRESS"]), dbus.bus.BusConnection(s.env["DBUS_SYSTEM_BUS_ADDRESS"])
        if keyring:
            d = s.start("gnome-keyring-daemon", "--foreground", "--unlock", "--components=secrets", stdin=sp.PIPE); d.stdin.write("test-password"); d.stdin.close()
            s.wait(lambda: s.session.name_has_owner("org.freedesktop.secrets"), "keyring")
        s.polkit = s.mock("system", "org.freedesktop.PolicyKit1", "/org/freedesktop/PolicyKit1/Authority", "org.freedesktop.PolicyKit1.Authority")
        s.person(True)
        s.login = s.mock("system", "org.freedesktop.login1", "/org/freedesktop/login1", "org.freedesktop.login1.Manager"); s.me = "/org/freedesktop/login1/session/_31"
        for f, a in (("GetSession", "s"), ("GetSessionByPID", "u")): s.login.AddMethod("org.freedesktop.login1.Manager", f, a, "o", f'ret = dbus.ObjectPath("{s.me}")')
        s.login.AddObject(s.me, "org.freedesktop.login1.Session", {"LockedHint": False, "Active": True}, [])
        s.mine = dbus.Interface(s.system.get_object("org.freedesktop.login1", s.me), "org.freedesktop.DBus.Mock")
        getattr(s, how)()
    def start(s, *a, stdout=sp.DEVNULL, stderr=None, **k):
        p = sp.Popen(a, env={**s.env, **k.pop("env", {})}, text=True, stdout=stdout, stderr=stderr or open(s.T + "/err", "a"), **k); s.kids.append(p); return p
    def app(s, *a, **k):
        """The app under test, in a network of its own that has this computer's own address and nothing else: it must never reach a public relay from a test."""
        return s.start("unshare", "--net", PYTHON, "-Ic", LO_UP, *a, **k)
    def wait(s, f, what, t=15):
        end = time.time() + t
        while time.time() < end:
            if f(): return True
            time.sleep(0.03)
        raise RuntimeError(f"{what}: not there after {t} s; {open(s.T + '/err').read()[-500:]}")
    def mock(s, bus, name, path, iface):
        s.start(PYTHON, "-m", "dbusmock", "--" + bus, name, path, iface); b = getattr(s, bus); s.wait(lambda: b.name_has_owner(name), name)
        return dbus.Interface(b.get_object(name, path), "org.freedesktop.DBus.Mock")
    def person(s, yes): s.polkit.AddMethod("", "CheckAuthorization", "(sa{sv})sa{ss}us", "(bba{ss})", f"ret = ({yes}, False, dbus.Dictionary({{}}, signature='ss'))")
    def files(s, *paths):
        """What the person picks in the next file dialogs (a portal that answers by itself); none: they close them."""
        if not hasattr(s, "portal"): s.portal = s.mock("session", "org.freedesktop.portal.Desktop", "/org/freedesktop/portal/desktop", "org.freedesktop.portal.FileChooser")
        uris = "dbus.Array([" + ",".join(repr("file://" + quote(p)) for p in paths) + "], signature='s')"
        for f in ("OpenFile", "SaveFile"): s.portal.AddMethod("org.freedesktop.portal.FileChooser", f, "ssa{sv}", "o", "path = '/org/freedesktop/portal/desktop/request/x/' + args[2]['handle_token']\n"
            f"self.EmitSignalDetailed('org.freedesktop.portal.Request', 'Response', 'ua{{sv}}', [{0 if paths else 1}, {{'uris': {uris}}}], {{'path': path}})\nret = dbus.ObjectPath(path)")
    def asked(s): return len([c for c in s.polkit.GetCalls() if c[1] == "CheckAuthorization"])

    def x11(s):
        # A number that no other check has, in whichever network it runs: a server of another network does not see that one is taken, and both would be one screen.
        for n in range(100, 400):
            f = open(f"/tmp/vulti-screen-{n}", "w")
            try: fcntl.flock(f, fcntl.LOCK_EX | fcntl.LOCK_NB)
            except OSError: f.close(); continue
            # Ours now. What a server that was killed left behind goes; one that runs is somebody else's.
            at = f"/tmp/.X11-unix/X{n}"
            if not os.path.exists(f"/tmp/.X{n}-lock"):
                try: q = socket.socket(socket.AF_UNIX); q.connect(at); q.close()
                except OSError:
                    if os.path.exists(at): os.remove(at)
                    break
            f.close()
        else: sys.exit("no free screen")
        s.screen = f; n = str(n).encode(); x = s.start("Xvfb", ":" + n.decode(), "-screen", "0", f"{s.size[0]}x{s.size[1]}x24", "-nolisten", "tcp"); s.wait(lambda: os.path.exists("/tmp/.X11-unix/X" + n.decode()) or x.poll() is not None and sys.exit("no Xvfb"), "Xvfb")
        s.env["DISPLAY"] = ":" + n.decode().strip()
        os.makedirs(s.T + "/config/openbox", exist_ok=True); s.start("openbox"); time.sleep(0.5)
    def wayland(s):
        s.env.update(WLR_BACKENDS="headless", WLR_LIBINPUT_NO_DEVICES="1", WLR_RENDERER="pixman", GDK_BACKEND="wayland")
        open(s.T + "/sway", "w").write(f'output HEADLESS-1 resolution {s.size[0]}x{s.size[1]}\nxwayland disable\nfor_window [title=".*"] floating enable\ndefault_border none\n')
        s.start("sway", "-c", s.T + "/sway")
        find = lambda a: [f for f in os.listdir(s.T) if f.startswith(a) and not f.endswith(".lock")]
        s.wait(lambda: find("wayland-") and find("sway-ipc"), "sway"); s.env.update(WAYLAND_DISPLAY=find("wayland-")[0], SWAYSOCK=s.T + "/" + find("sway-ipc")[0])
        xml = here + "/wlr-virtual-pointer-unstable-v1.xml"
        for k, e in (("client-header", "h"), ("private-code", "c")): sp.run(["wayland-scanner", k, xml, f"{s.T}/virtual-pointer.{e}"], check=True)
        sp.run(["clang", "-O1", "-I" + s.T, here + "/wl_hand.c", s.T + "/virtual-pointer.c", "-o", s.T + "/hand", "-lwayland-client"], check=True)
        s.hand = s.start(s.T + "/hand", stdin=sp.PIPE, stdout=sp.PIPE); s.hand.stdout.readline(); s.tell(f"size {s.size[0]} {s.size[1]}")
        s.start("wtype", "-s", "100000000"); time.sleep(0.1)   # A keyboard that stays: each wtype brings its own and takes it away, and a window hears nothing of the first key of a seat's first keyboard.
    def tell(s, t): s.hand.stdin.write(t + "\n"); s.hand.stdin.flush(); s.hand.stdout.readline()
    def run(s, *a, **k): return sp.run(a, env=s.env, text=True, capture_output=True, timeout=k.pop("timeout", 10), **k)

    # ---- the screen reader: exact names and places, by AT-SPI
    def reader(s):
        """Turns accessibility on for this desktop, as a screen reader does; before the app starts, or while it runs."""
        s.start("/usr/libexec/at-spi-bus-launcher", "--launch-immediately"); s.wait(lambda: s.session.name_has_owner("org.a11y.Bus"), "accessibility bus")
        b = s.session.get_object("org.a11y.Bus", "/org/a11y/bus"); b.Set("org.a11y.Status", "IsEnabled", True, dbus_interface="org.freedesktop.DBus.Properties")
        s.a11y = dbus.bus.BusConnection(str(b.GetAddress(dbus_interface="org.a11y.Bus")))
    def _ax(s, ref, iface="org.a11y.atspi.Accessible"): return dbus.Interface(s.a11y.get_object(ref[0], ref[1], introspect=False), iface)
    def app_ref(s):
        """The app on the accessibility bus; None."""
        try: r = s._ax(("org.a11y.atspi.Registry", "/org/a11y/atspi/accessible/root")).GetChildren()
        except dbus.DBusException: return None
        return r[-1] if r else None
    def tree(s):
        """`tree_`, begun again where an element went while it was being read."""
        for _ in range(20):
            try: return s.tree_()
            except dbus.DBusException as e:
                if "not here" not in str(e): raise
            time.sleep(.05)
        return s.tree_()
    def tree_(s):
        """Every element: (role, name, description, states, (x, y, width, height), actions, ref), as a reader walks them."""
        out = []
        def go(ref, deep):
            o = s._ax(ref); p = s._ax(ref, "org.freedesktop.DBus.Properties").GetAll("org.a11y.atspi.Accessible"); st = o.GetState(); st = int(st[0]) | int(st[1]) << 32
            has = [str(i).rsplit(".", 1)[1] for i in o.GetInterfaces()]; acts = [str(a[0]) for a in s._ax(ref, "org.a11y.atspi.Action").GetActions()] if "Action" in has else []
            box = tuple(int(v) for v in s._ax(ref, "org.a11y.atspi.Component").GetExtents(dbus.UInt32(0))) if "Component" in has else None
            out.append(dict(deep=deep, role=str(o.GetRoleName()), name=str(p["Name"]), more=str(p["Description"]), states={n for n, b in STATES.items() if st >> b & 1}, box=box, acts=acts, ref=ref, has=has, id=str(p["AccessibleId"])))
            for k in o.GetChildren(): go(k, deep + 1)
        r = s.app_ref()
        if r: go(r, 0)
        return out
    def there(s, name, role=None, t=12):
        """The element of that name, waited for; None."""
        end = time.time() + t
        while True:
            try: hits = [n for n in s.tree() if n["name"] == name and (role is None or n["role"] == role)]
            except dbus.DBusException: hits = []   # gone while it was read
            if hits or time.time() > end: return hits[0] if hits else None
            time.sleep(0.1)
    def tap(s, name, role=None, t=12):
        """Clicks with the pointer where the element of that name says it is."""
        end = time.time() + t; last = end + 60; was = None
        while True:   # A person clicks what stands still. A turn of the wheel is a second on a busy computer, and takes none of the time: a minute of turning at most.
            n = s.there(name, role, max(0, end - time.time()))
            if not n: raise RuntimeError(f"no {name!r}: {[(x['role'], x['name']) for x in s.tree()]!r}")
            now = (n["box"], s.corner(), "sensitive" in n["states"])
            if now == was and now[1] and now[2]:
                turn = s.away(n)
                if not turn: break
                began = time.time(); s.wheel(*turn); was = None; end = min(last, end + time.time() - began + .4); time.sleep(.12); continue
            if time.time() > end: raise RuntimeError(f"{name!r} never stands still, or cannot be pressed: {now}")
            was = now; time.sleep(0.12)
        x, y, w, h = n["box"]; ox, oy = now[1]; s.click(x + ox + w // 2, y + oy + h // 2); return n
    def away(s, n):
        """What lies above or below what is in sight of the list or page it is in: where to turn the wheel, and how. None: it is in sight."""
        all = s.tree(); at = next((i for i, x in enumerate(all) if x["ref"] == n["ref"]), None)
        if at is None or not n["box"]: return None
        deep = n["deep"]; y = n["box"][1] + n["box"][3] / 2
        for x in reversed(all[:at]):
            if x["deep"] < deep:
                deep = x["deep"]
                if x["role"] == "scroll pane" and x["box"]:
                    X, Y, B, H = x["box"]
                    if not Y + 4 <= y <= Y + H - 4: return X + B // 2, Y + H // 2, 5 if y > Y else 4
        return None
    def wheel(s, x, y, button):
        ox, oy = s.corner(); x, y = x + ox, y + oy; s.move(x, y); time.sleep(0.05)
        if s.how == "x11": s.run("xdotool", "click", str(button))
        else: s.tell(f"wheel {1 if button == 5 else -1}")
        time.sleep(0.25)
    def corner(s):
        """Where a Wayland window's corner is: the window itself is not told. None: it is not on the screen yet, though a reader may have its tree."""
        if s.how == "x11": return 0, 0
        def find(n):
            if n.get("pid") and n.get("app_id") is not None and "chrom" not in n["app_id"]: return n["rect"]["x"] + n["window_rect"]["x"], n["rect"]["y"] + n["window_rect"]["y"]   # fill.py has a browser beside it
            for k in n.get("nodes", []) + n.get("floating_nodes", []):
                r = find(k)
                if r: return r
        return find(json.loads(s.run("swaymsg", "-t", "get_tree").stdout))

    # ---- the person
    def look(s, to=None):
        p = to or s.T + "/shot.png"
        if s.how == "x11": s.run("import", "-window", "root", p)
        else: s.run("grim", p)
        return p
    def words(s, scale=2):
        """What stands on the screen, read three ways (dark words on light; light ones on a dark button; words standing alone), each in the order it reads
        them: (text, x, y, width, height) for each word."""
        im = Image.open(s.look()).convert("L"); im = im.resize((im.width * scale, im.height * scale), Image.LANCZOS); ps = []
        for n, (x, psm) in enumerate(((im, "3"), (ImageOps.invert(im).point(lambda v: 255 if v > 90 else 0), "11"), (im, "11"))):
            x.save(f"{s.T}/big{n}.png"); ps.append(sp.Popen(["tesseract", f"{s.T}/big{n}.png", "-", "--psm", psm, "-l", "eng", "tsv"], stdout=sp.PIPE, stderr=sp.DEVNULL, text=True, env={**os.environ, "OMP_THREAD_LIMIT": "1"}))
        rows = [[l.split("\t") for l in p.communicate()[0].split("\n")[1:]] for p in ps]
        return s.buttons(scale) + [[(c[11].strip(), *(int(v) // scale for v in c[6:10])) for c in r if len(c) == 12 and c[11].strip() and float(c[10]) > 20] for r in rows]
    def buttons(s, scale):
        """The words on the app's brown buttons (#7D5A1D), each button read by itself."""
        im = Image.open(s.T + "/shot.png").convert("RGB"); r, g, b = im.split(); near = lambda c, v: c.point(lambda x: 255 if abs(x - v) < 16 else 0)
        m = ImageChops.multiply(ImageChops.multiply(near(r, 125), near(g, 90)), near(b, 29)).resize((im.width // 4, im.height // 4), Image.BOX); w, h = m.size; px = list(m.getdata()); out = []
        for i in range(w * h):
            if px[i] < 128: continue
            todo, xs, ys = [i], [], []; px[i] = 0
            while todo:
                k = todo.pop(); x, y = k % w, k // w; xs.append(x); ys.append(y)
                for n in ((k - 1) if x else k, (k + 1) if x < w - 1 else k, k - w, k + w):
                    if 0 <= n < w * h and px[n] >= 128: px[n] = 0; todo.append(n)
            x0, x1, y0, y1 = min(xs) * 4, max(xs) * 4 + 4, min(ys) * 4, max(ys) * 4 + 4
            if x1 - x0 < 60 or not 20 <= y1 - y0 <= 72 or len(xs) * 16 < (x1 - x0) * (y1 - y0) * 0.6: continue
            c = ImageOps.invert(im.crop((x0 + 14, y0 + 4, x1 - 14, y1 - 4)).convert("L")); c.resize((c.width * 3, c.height * 3), Image.LANCZOS).save(s.T + "/button.png")
            t = sp.run(["tesseract", s.T + "/button.png", "-", "--psm", "7", "-l", "eng"], capture_output=True, text=True, env={**os.environ, "OMP_THREAD_LIMIT": "1"}).stdout.split()
            if t: n = (x1 - x0) // len(t); out.append([(v, x0 + j * n, y0, n, y1 - y0) for j, v in enumerate(t)])
        return out
    def lines(s): return " | ".join(" ".join(w[0] for w in r) for r in s.words())
    def find(s, text, which=0):
        """The middle of a phrase whose words stand side by side; None."""
        want = text.split(); hits = []
        clean = lambda t: re.sub(r"[^\w?+…'/@.-]", "", t).strip(".").lower()
        for w in s.words():
            for i in range(len(w) - len(want) + 1):
                g = w[i:i + len(want)]
                if all(clean(a[0]) == clean(b) for a, b in zip(g, want)) and all(abs(a[2] - g[0][2]) < 12 for a in g):
                    at = ((g[0][1] + g[-1][1] + g[-1][3]) // 2, g[0][2] + g[0][4] // 2)
                    if not any(abs(at[0] - h[0]) < 12 and abs(at[1] - h[1]) < 12 for h in hits): hits.append(at)
        hits.sort(key=lambda h: (h[1], h[0]))
        return hits[which] if len(hits) > (which if which >= 0 else -which - 1) else None
    def see(s, text, t=12):
        end = time.time() + t
        while True:
            at = s.find(text)
            if at or time.time() > end: return at
            time.sleep(0.15)
    def move(s, x, y): s.run("xdotool", "mousemove", str(x), str(y)) if s.how == "x11" else s.tell(f"move {x} {y}")
    def click(s, x, y, button=1):
        s.move(x, y); time.sleep(0.05)
        if s.how == "x11": s.run("xdotool", "click", str(button))
        else: s.tell(f"down {button}"); time.sleep(0.03); s.tell(f"up {button}")
        time.sleep(0.15)
    def press(s, text, which=0, t=12):
        end = time.time() + t
        while time.time() < end:
            at = s.find(text, which)
            if at: s.click(*at); return True
            time.sleep(0.15)
        raise RuntimeError(f"no {text!r} on the screen: {s.lines()!r}")
    def type(s, text): s.run("xdotool", "type", "--delay", "8", text) if s.how == "x11" else s.run("wtype", text); time.sleep(0.15)
    def key(s, k):
        if s.how == "x11": s.run("xdotool", "key", k)
        else:
            *mods, last = k.split("+"); s.run("wtype", *sum((["-M", m] for m in mods), []), "-k", last)
        time.sleep(0.15)
    def pasted(s):
        r = s.run("xclip", "-o", "-selection", "clipboard") if s.how == "x11" else s.run("wl-paste", "-n"); return r.stdout if r.returncode == 0 else ""
    def mark(s, name):
        """Whether what is copied carries the word that keeps it out of a clipboard manager's list."""
        r = (s.run("xclip", "-o", "-selection", "clipboard", "-t", "x-kde-passwordManagerHint") if s.how == "x11" else s.run("wl-paste", "-n", "-t", "x-kde-passwordManagerHint")).stdout
        print(("PASS " if r == "secret" else "FAIL ") + name, flush=True)
    def close_window(s):
        if s.how == "x11": s.run("sh", "-c", "wmctrl -c Vulti || xdotool search --name '^Vulti$' windowquit")
        else: s.run("swaymsg", '[title="Vulti"] kill')
    def close(s):
        for p in reversed(s.kids):
            if p.poll() is None: p.terminate()
        time.sleep(0.2)
        for p in s.kids:
            if p.poll() is None: p.kill()
            p.wait()
        if not s.keep: shutil.rmtree(s.T, ignore_errors=True)
