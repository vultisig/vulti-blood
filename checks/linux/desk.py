"""A desktop of its own for one test, and a person in front of it: Xvfb with openbox, or Sway without a screen; two buses; GNOME Keyring's daemon; stand-ins
for polkit's authority (its answer is set by the test, and what was asked is counted) and for logind. The person sees by tesseract, and clicks and types as one
does. Test vaults alone."""
import os, subprocess as sp, time, tempfile, shutil, re, json, sys
import dbus
from PIL import Image, ImageOps
here = os.path.dirname(os.path.abspath(__file__))

# Brings "lo" up (SIOCSIFFLAGS: UP and RUNNING), then becomes the program asked for.
LO_UP = "import fcntl,os,socket,struct,sys; s=socket.socket(); fcntl.ioctl(s,0x8914,struct.pack('16sH14x',b'lo',0x41)); s.close(); os.execvp(sys.argv[1],sys.argv[1:])"
class Desk:
    def __init__(s, how="x11", size=(1000, 900), keyring=True, keep=None):
        s.how, s.size, s.kids = how, size, []
        s.T = keep or tempfile.mkdtemp(prefix="vdesk"); os.chmod(s.T, 0o700); s.keep = bool(keep)
        s.env = {k: v for k, v in os.environ.items() if k not in ("DISPLAY", "WAYLAND_DISPLAY", "XDG_SESSION_ID", "LANGUAGE", "LC_ALL")}
        s.env.update(HOME=s.T, XDG_RUNTIME_DIR=s.T, XDG_DATA_HOME=s.T + "/data", XDG_CONFIG_HOME=s.T + "/config", USER="tester", LANG="en_US.UTF-8", DBUS_SESSION_BUS_ADDRESS=f"unix:path={s.T}/bus",
            DBUS_SYSTEM_BUS_ADDRESS=f"unix:path={s.T}/system", VK_ICD_FILENAMES="/usr/share/vulkan/icd.d/lvp_icd.json")
        for f in ("bus", "system"):
            if os.path.exists(f"{s.T}/{f}"): os.remove(f"{s.T}/{f}")
        open(s.T + "/conf", "w").write('<!DOCTYPE busconfig PUBLIC "-//freedesktop//DTD D-Bus Bus Configuration 1.0//EN" "http://www.freedesktop.org/standards/dbus/1.0/busconfig.dtd"><busconfig><listen>unix:tmpdir=/tmp</listen>'
            '<auth>EXTERNAL</auth><policy context="default"><allow send_destination="*" eavesdrop="true"/><allow eavesdrop="true"/><allow own="*"/></policy></busconfig>')
        for f in ("bus", "system"): s.start("dbus-daemon", f"--config-file={s.T}/conf", "--nofork", f"--address=unix:path={s.T}/{f}")
        s.wait(lambda: os.path.exists(s.T + "/bus") and os.path.exists(s.T + "/system"), "buses")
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
        return s.start("unshare", "--net", "/usr/bin/python3.12", "-Ic", LO_UP, *a, **k)
    def wait(s, f, what, t=15):
        end = time.time() + t
        while time.time() < end:
            if f(): return True
            time.sleep(0.03)
        raise RuntimeError(f"{what}: not there after {t} s; {open(s.T + '/err').read()[-500:]}")
    def mock(s, bus, name, path, iface):
        s.start("/usr/bin/python3.12", "-m", "dbusmock", "--" + bus, name, path, iface); b = getattr(s, bus); s.wait(lambda: b.name_has_owner(name), name)
        return dbus.Interface(b.get_object(name, path), "org.freedesktop.DBus.Mock")
    def person(s, yes): s.polkit.AddMethod("", "CheckAuthorization", "(sa{sv})sa{ss}us", "(bba{ss})", f"ret = ({yes}, False, dbus.Dictionary({{}}, signature='ss'))")
    def asked(s): return len([c for c in s.polkit.GetCalls() if c[1] == "CheckAuthorization"])

    def x11(s):
        n = next(i for i in range(200, 400) if not os.path.exists(f"/tmp/.X11-unix/X{i}")); s.env["DISPLAY"] = f":{n}"
        s.start("Xvfb", s.env["DISPLAY"], "-screen", "0", f"{s.size[0]}x{s.size[1]}x24", "-nolisten", "tcp"); s.wait(lambda: os.path.exists(f"/tmp/.X11-unix/X{n}"), "Xvfb"); time.sleep(0.2)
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
    def tell(s, t): s.hand.stdin.write(t + "\n"); s.hand.stdin.flush(); s.hand.stdout.readline()
    def run(s, *a, **k): return sp.run(a, env=s.env, text=True, capture_output=True, timeout=k.pop("timeout", 10), **k)

    # ---- the person
    def look(s, to=None):
        p = to or s.T + "/shot.png"
        if s.how == "x11": s.run("import", "-window", "root", p)
        else: s.run("grim", p)
        return p
    def words(s, scale=2):
        """What stands on the screen: (text, x, y, width, height) for each word."""
        im = Image.open(s.look()).convert("L"); im = im.resize((im.width * scale, im.height * scale), Image.LANCZOS); out = []; ps = []
        # Dark words on light, and light ones on a dark button: three readings, and what is read twice counts once.
        for n, (x, psm) in enumerate(((im, "3"), (ImageOps.invert(im).point(lambda v: 255 if v > 90 else 0), "11"), (im, "11"))):
            x.save(f"{s.T}/big{n}.png"); ps.append(sp.Popen(["tesseract", f"{s.T}/big{n}.png", "-", "--psm", psm, "-l", "eng", "tsv"], stdout=sp.PIPE, stderr=sp.DEVNULL, text=True, env={**os.environ, "OMP_THREAD_LIMIT": "1"}))
        for p in ps:
            for l in p.communicate()[0].split("\n")[1:]:
                c = l.split("\t")
                if len(c) != 12 or not c[11].strip() or float(c[10]) <= 30: continue
                w = (c[11].strip(), int(c[6]) // scale, int(c[7]) // scale, int(c[8]) // scale, int(c[9]) // scale)
                if not any(abs(w[1] - o[1]) < 8 and abs(w[2] - o[2]) < 8 for o in out): out.append(w)
        out.sort(key=lambda w: (round(w[2] / 12), w[1]))
        return out
    def lines(s): return " ".join(w[0] for w in s.words())
    def find(s, text, which=0):
        """The middle of a phrase whose words stand side by side; None."""
        want = text.split(); w = s.words(); hits = []
        clean = lambda t: re.sub(r"[^\w?+…'/@.-]", "", t).strip(".").lower()
        for i in range(len(w) - len(want) + 1):
            g = w[i:i + len(want)]
            if all(clean(a[0]) == clean(b) for a, b in zip(g, want)) and all(abs(a[2] - g[0][2]) < 12 for a in g): hits.append(((g[0][1] + g[-1][1] + g[-1][3]) // 2, g[0][2] + g[0][4] // 2))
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
    def close(s):
        for p in reversed(s.kids):
            if p.poll() is None: p.terminate()
        time.sleep(0.2)
        for p in s.kids:
            if p.poll() is None: p.kill()
            p.wait()
        if not s.keep: shutil.rmtree(s.T, ignore_errors=True)
