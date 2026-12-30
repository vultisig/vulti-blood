#!/usr/bin/env python3
"""The toolkit's Linux host against other programs of the desktop, in a window: secret copies, files dropped, idle time, look.
   host.py BLOOD_SRC x11|wayland      BLOOD_SRC: vultisig/blood at vulti/ui-linux. Needs clang-23, Xvfb and openbox, or sway (wtype for its keyboard check).
  VB_LINUX_CC and VB_LINUX_PYTHON override the compiler and Python used for test helpers.
Test words alone. Prints a line for each check; ends with 1 when one failed."""
import os, subprocess as sp, sys, tempfile, time, queue, threading, shutil, json, signal
PYTHON = os.environ.get("VB_LINUX_PYTHON", "/usr/bin/python3.12")
CC = os.environ.get("VB_LINUX_CC", "clang-23")
src, how = sys.argv[1], sys.argv[2]
hand = None; here = os.path.dirname(os.path.abspath(__file__))
T = tempfile.mkdtemp(prefix="vhost"); L = os.path.join(src, "pkg/ui/linux"); kids = []; bad = 0
with open(L + "/shell_linux.c") as shell:
    has_images = "uint64_t blood_linux_clipboard_image(" in shell.read()
env = {k: v for k, v in os.environ.items() if k not in ("DISPLAY", "WAYLAND_DISPLAY", "SWAYSOCK")}
env["XDG_RUNTIME_DIR"] = T; os.chmod(T, 0o700)
env["VK_ICD_FILENAMES"] = os.environ.get("VK_ICD_FILENAMES", "/usr/share/vulkan/icd.d/lvp_icd.json")

def run(*a, e=None, timeout=8, **k):
    try: return sp.run(a, env=e or env, text=True, capture_output=True, timeout=timeout, **k)
    except sp.TimeoutExpired: return sp.CompletedProcess(a, 124, "", "no answer in time")
def ok(name, good, saw=""):
    global bad
    if not good: bad += 1
    print(("PASS " if good else "FAIL ") + name + ("" if good else f": {saw!r}"), flush=True)

def build():
    pc = run("pkg-config", "--cflags", "dbus-1", "freetype2", "harfbuzz").stdout.split()
    fl = ["-std=c23", "-O1", "-Wall", "-Wextra", "-Werror", "-I" + L, "-I" + L + "/third_party", "-I" + src + "/pkg/ui/mac", "-I/usr/local/include", *pc]
    if os.environ.get("HOST_ASAN"): fl += ["-fsanitize=address,undefined", "-fno-omit-frame-pointer"]
    if has_images: fl += ["-DHOST_IMAGE"]
    ps = []
    for f in ["shell_linux", "wgpu_linux", "text_linux", "a11y_linux", "protocols_linux"]: ps.append(sp.Popen([CC, *fl, "-c", f"{L}/{f}.c", "-o", f"{T}/{f}.o"]))
    ps.append(sp.Popen([CC, *fl, "-c", here + "/host_probe.c", "-o", T + "/probe.o"]))
    if any(p.wait() for p in ps): sys.exit("it does not compile")
    r = sp.run([CC, *[x for x in fl if "sanitize" in x], *[f"{T}/{x}.o" for x in ("shell_linux", "wgpu_linux", "text_linux", "a11y_linux", "protocols_linux", "probe")], "-o", T + "/probe",
        "-L/usr/local/lib", "-Wl,-rpath,/usr/local/lib", *"-lwayland-client -lxkbcommon -lxcb -lxcb-randr -lwgpu_native -lharfbuzz -lfontconfig -lfreetype -ldbus-1 -lm -lpthread".split()])
    if r.returncode: sys.exit("it does not link")

class Kid:
    def __init__(s, *a, e=None):
        s.p = sp.Popen(a, env=e or env, stdin=sp.PIPE, stdout=sp.PIPE, stderr=open(T + "/err", "a"), text=True, bufsize=1); s.q = queue.Queue(); kids.append(s.p)
        threading.Thread(target=lambda: [s.q.put(l.rstrip("\n")) for l in s.p.stdout], daemon=True).start()
    def say(s, t): s.p.stdin.write(t + "\n"); s.p.stdin.flush()
    def until(s, start, wait=5.0):
        end = time.time() + wait; s.seen = []
        while time.time() < end:
            try: l = s.q.get(timeout=max(0.01, end - time.time()))
            except queue.Empty: break
            s.seen.append(l)
            if l.startswith(start): return l
        return ""
    def ask(s, t, wait=5.0): s.say(t); return s.until(t.split()[0], wait)
    def drain(s, wait=0.4):
        time.sleep(wait); out = []
        while not s.q.empty(): out.append(s.q.get())
        return out

def desk():
    if how == "x11":
        n = next(i for i in range(90, 200) if not os.path.exists(f"/tmp/.X11-unix/X{i}"))
        env["DISPLAY"] = f":{n}"
        kids.append(sp.Popen(["Xvfb", env["DISPLAY"], "-screen", "0", "1200x900x24", "-nolisten", "tcp"], env=env, stderr=sp.DEVNULL))
        for _ in range(100):
            if os.path.exists(f"/tmp/.X11-unix/X{n}"): break
            time.sleep(0.05)
        kids.append(sp.Popen(["openbox"], env=env, stderr=sp.DEVNULL, stdout=sp.DEVNULL)); time.sleep(0.7)
    else:
        env.update(WLR_BACKENDS="headless", WLR_LIBINPUT_NO_DEVICES="1", WLR_RENDERER="pixman", GDK_BACKEND="wayland")
        open(T + "/sway", "w").write("output HEADLESS-1 resolution 1200x900\nxwayland disable\nfloating_modifier none\nfor_window [title=\".*\"] floating enable\ndefault_border none\n")
        kids.append(sp.Popen(["sway", "-c", T + "/sway"], env=env, stderr=open(T + "/sway.log", "w"), stdout=sp.DEVNULL))
        for _ in range(100):
            w = [f for f in os.listdir(T) if f.startswith("wayland-") and not f.endswith(".lock")]; s = [f for f in os.listdir(T) if f.startswith("sway-ipc")]
            if w and s: env["WAYLAND_DISPLAY"] = w[0]; env["SWAYSOCK"] = T + "/" + s[0]; break
            time.sleep(0.05)
        else: sys.exit("no compositor: " + open(T + "/sway.log").read()[-600:])
        time.sleep(0.3); hand_of_wayland()
        # Keep the seat's first keyboard alive between wtype calls, as in desk.py.
        if shutil.which("wtype"):
            kids.append(sp.Popen(["wtype", "-s", "100000000"], env=env))
            time.sleep(0.1)

def hand_of_wayland():
    global hand
    xml = here + "/wlr-virtual-pointer-unstable-v1.xml"
    run("wayland-scanner", "client-header", xml, T + "/virtual-pointer.h"); run("wayland-scanner", "private-code", xml, T + "/virtual-pointer.c")
    r = run(CC, "-O1", "-I" + T, here + "/wl_hand.c", T + "/virtual-pointer.c", "-o", T + "/hand", "-lwayland-client")
    if r.returncode: sys.exit(r.stderr)
    hand = Kid(T + "/hand"); hand.until("ready")

def sway(*a): r = run("swaymsg", *a); return r.stdout
def place(title, x, y):
    if how == "x11":
        w = run("xdotool", "search", "--sync", "--name", "^" + title + "$").stdout.split()[-1]
        run("xdotool", "windowmove", "--sync", w, str(x), str(y)); run("xdotool", "windowactivate", "--sync", w); time.sleep(0.2)
        # Not xdotool's own answer: with a frame around the window it counts the frame twice.
        g = run("xwininfo", "-id", w).stdout; at = lambda k: int(g.split(k)[1].split()[0]); return at("Absolute upper-left X:"), at("Absolute upper-left Y:")
    def find(n):
        if n.get("name") == title: return n["rect"]
        for c in n.get("nodes", []) + n.get("floating_nodes", []):
            if r := find(c): return r
    # The host has opened before the compositor necessarily sees the first frame.
    deadline = time.monotonic() + 10
    while find(json.loads(sway("-t", "get_tree"))) is None:
        if time.monotonic() >= deadline: sys.exit(f"Sway did not map {title} in 10 seconds")
        time.sleep(0.1)
    sway(f'[title="^{title}$"] focus, move absolute position {x} {y}'); time.sleep(0.3)
    r = find(json.loads(sway("-t", "get_tree")))
    if r is None: sys.exit(f"Sway lost {title} after the move")
    return r["x"], r["y"]
def move(x, y): run("xdotool", "mousemove", str(x), str(y)) if how == "x11" else (hand.say(f"move {x} {y}"), hand.until("done"))
def button(down, number=1):
    if how == "x11": run("xdotool", "mousedown" if down else "mouseup", str(number))
    else: hand.say(("down " if down else "up ") + str(number)); hand.until("done")
def paste():
    r = run("xclip", "-o", "-selection", "clipboard", timeout=5) if how == "x11" else run("wl-paste", "-n", timeout=5); return r.stdout if r.returncode == 0 else ""
def types(): return (run("xclip", "-o", "-selection", "clipboard", "-t", "TARGETS").stdout if how == "x11" else run("wl-paste", "-l").stdout).split("\n")
def of_type(t): return (run("xclip", "-o", "-selection", "clipboard", "-t", t) if how == "x11" else run("wl-paste", "-n", "-t", t)).stdout
def image_paste(k):
    # Encodings of the same synthetic 2x2 tile, no external files or image libraries required.
    from base64 import b64decode
    fixtures = {
        "png": "iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAIAAAD91JpzAAAAFklEQVR42mNkKnRmYGBgYmBgYGBgAAAIcQC6LcsCdwAAAABJRU5ErkJggg==",
        "jpeg": "/9j/4AAQSkZJRgABAQAAAQABAAD/2wBDAAgGBgcGBQgHBwcJCQgKDBQNDAsLDBkSEw8UHRofHh0aHBwgJC4nICIsIxwcKDcpLDAxNDQ0Hyc5PTgyPC4zNDL/2wBDAQkJCQwLDBgNDRgyIRwhMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjL/wAARCAACAAIDASIAAhEBAxEB/8QAFQABAQAAAAAAAAAAAAAAAAAAAAb/xAAUEAEAAAAAAAAAAAAAAAAAAAAA/8QAFQEBAQAAAAAAAAAAAAAAAAAAAwb/xAAUEQEAAAAAAAAAAAAAAAAAAAAA/9oADAMBAAIRAxEAPwCKAGkX/9k=",
        "gif": "R0lGODdhAgACAIEAAAJxQwAAAAAAAAAAACwAAAAAAgACAAAIBgABCAQQEAA7",
        "bmp": "Qk1GAAAAAAAAADYAAAAoAAAAAgAAAAIAAAABABgAAAAAABAAAADEDgAAxA4AAAAAAAAAAAAAQ3ECQ3ECAABDcQJDcQIAAA==",
        "webp": "UklGRjQAAABXRUJQVlA4ICgAAABwAQCdASoCAAIAAUAmJaACdAF1AAD+896/3v/n5n/+GH//hh/RIAAA",
    }
    def offer(t, data, command=None):
        args = ["xclip", "-i", "-selection", "clipboard"] if how == "x11" else ["wl-copy"]
        sp.run([*args, "-t", t], input=data, env=env, stdout=sp.DEVNULL, stderr=sp.DEVNULL, check=True, timeout=5)
        time.sleep(0.2)
        return k.ask(command or "image " + data.hex())
    for fmt, encoded in fixtures.items():
        data = b64decode(encoded)
        result = offer("image/" + fmt, data)
        ok(fmt + " exact copy, short buffer and PNG-only compatibility",
           result == f"image 1 {len(data)} 1 {len(data) if fmt == 'png' else 0}", result)
    # Exercise a transfer larger than an ordinary X11 property or a Wayland pipe.
    import struct
    pixels = bytes(range(256)) * 1200
    bmp = struct.pack("<2sI4xIIiiHHII16x", b"BM", 54 + len(pixels), 54, 40, 320, 320, 1, 24, 0, len(pixels))
    result = offer("image/bmp", bmp + pixels, "bitmap")
    ok("a large bitmap survives the text-first read and binary transfer", result == "bitmap 1", result)
    for t, data in [("image/jpeg", b"no image here"), ("application/octet-stream", b64decode(fixtures["png"]))]:
        result = offer(t, data)
        ok("ignore unrelated clipboard data in " + t, result == "image 1 0 0 0", result)

def copy(text): sp.run(["xclip", "-i", "-selection", "clipboard"] if how == "x11" else ["wl-copy"], input=text, text=True, env=env, stdout=sp.DEVNULL, stderr=sp.DEVNULL)
HINT = "x-kde-passwordManagerHint"

def main():
    build(); desk()
    k = Kid(T + "/probe")
    ok("the window opens", k.until("open", 20) == "open " + how, open(T + "/err").read()[-400:])
    x, y = place("probe", 500, 200)
    move(x + 50, y + 50); button(1); button(0); k.drain()
    # The row menu needs the secondary button and window-local coordinates on both compositors.
    move(x + 80, y + 95); button(1, 3); button(0, 3)
    right = [k.until("right "), k.until("right ")]
    ok("right click reaches the row at its own coordinates", right == ["right down 80 95", "right up 80 95"], right)
    if how == "x11" or shutil.which("wtype"):
        if how == "x11": run("xdotool", "key", "F10", "Shift+F10")
        else: run("wtype", "-k", "F10", "-M", "shift", "-k", "F10", "-m", "shift")
        keys = [k.until("key "), k.until("key ")]
        ok("the row shortcut receives F10 with Shift distinct from bare F10", keys == ["key 63245 0", "key 63245 2"], keys)
    # Copies
    ok("a plain copy", k.ask("plain just text") == "plain 1" and paste() == "just text", paste())
    ok("a plain copy carries no mark", HINT not in types(), types())
    ok("a secret copy", k.ask("secret 60000 test-word-1") == "secret 1" and paste() == "test-word-1", paste())
    ok("it is marked for clipboard managers", HINT in types() and of_type(HINT) == "secret", (types(), of_type(HINT)))
    ok("forget takes it back", k.ask("forget") == "forget 1" and paste() == "", paste())
    ok("forget has nothing to take the second time", k.ask("forget") == "forget 0")
    k.ask("secret 1200 test-word-2"); early = paste(); time.sleep(1.6)
    ok("a secret goes when its time is over", early == "test-word-2" and paste() == "", (early, paste()))
    k.ask("secret 1000 test-word-3"); copy("somebody else's"); time.sleep(1.4)
    ok("what another program copied since stays", paste() == "somebody else's", paste())
    ok("forget leaves it alone too", k.ask("forget") == "forget 0" and paste() == "somebody else's", paste())
    ok("it reads another program's copy", k.ask("read") == "read somebody else's")
    if has_images: image_paste(k)
    # A compositor takes a copy only from the program the person touched last: as with a Copy button.
    button(1); button(0); k.ask("secret 1000 test-word-4"); k.ask("plain later words"); time.sleep(1.4)
    ok("a plain copy after a secret one stays", paste() == "later words", paste())
    ok("no time, too long a time and no text are refused", [k.ask(f"secret {n} w") for n in (0, 3600001)] == ["secret 0"] * 2)
    # Look and idle
    # Drawn by the software driver, as here, a window asks for less motion (2) by itself; older toolkits do not.
    still = 2 if "ui_gpu_by_cpu" in open(L + "/ui_linux.h").read() else 0
    if still: ok("drawn by the processor: it is told once", k.ask("next") == "next 5 3" and k.ask("next") == "next 0 0")
    else: ok("no look before it is told", k.ask("next") == "next 0 0")
    ok("the look", k.ask("look 1") == f"look 1 {1 | still}"); ok("news of it once", k.ask("next") == "next 5 3" and k.ask("next") == "next 0 0")
    ok("the same look is no news", k.ask("look 1") == f"look 0 {1 | still}" and k.ask("next") == "next 0 0")
    move(x + 60, y + 60); time.sleep(0.8); a = int(k.ask("idle").split()[1]); move(x + 70, y + 60); time.sleep(0.2); b = int(k.ask("idle").split()[1])
    ok("idle time grows, and a move ends it", 600 <= a <= 5000 and b < 600, (a, b))
    # Drops
    open(T + "/a b.txt", "w").write("x"); f = ["file://" + T + "/a%20b.txt", "file://localhost" + T + "/%C3%BC.pdf", "https://example.com/x", "file://elsewhere/etc/x"]
    g = Kid(PYTHON, here + "/gtk_drag.py", *f); g.until("ready", 20); time.sleep(0.8)
    gx, gy = place("dragsource", 100, 200)
    def drag(before_drop=lambda: None):
        k.drain(0.1); g.drain(0.1); move(gx + 100, gy + 75); button(1)
        for i in range(1, 6): move(gx + 100 + i * 12, gy + 75); time.sleep(0.06)
        for i in range(1, 6): move(x + 40 * i, y + 30 * i); time.sleep(0.08)
        before_drop(); time.sleep(0.25); button(0); return k.drain(1.0), g.drain(0.3)
    got, end = drag(); ok("a window that takes no files hears of no drag", not [l for l in got if l.startswith("drop")], got)
    ok("it takes files now", k.ask("accept 1") == "accept 1")
    got, end = drag(); d = [l for l in got if l.startswith("drop")]; p = [l for l in got if l.startswith("path")]
    ok("it hears of a drag over it", "drop over 200 150" in d, d)
    ok("the files of this computer, decoded, and no others", p == [f"path {T}/a b.txt", f"path {T}/ü.pdf"], p)
    ok("where they fell", d[-1:] == ["drop files 200 150"], d)
    ok("the other program hears that they were copied", any(l.startswith("ended 2") for l in end), end)
    got, end = drag(lambda: k.say("verdict 0")); ok("a view that wants none gets none", not [l for l in got if l.startswith("path")] and "drop leave 200 150" in got, got)
    got, end = drag(); ok("the next drag begins anew", len([l for l in got if l.startswith("path")]) == 2, got)
    # The end
    move(x + 50, y + 50); button(1); button(0); k.ask("secret 60000 test-word-5"); was = paste(); k.say("die"); k.p.wait(); time.sleep(0.3)
    ok("a program that dies takes its secret with it", was == "test-word-5" and paste() == "", (was, paste()))
    if "ERROR: AddressSanitizer" in open(T + "/err").read(): ok("no fault of memory", False, open(T + "/err").read()[-3000:])

try: main()
finally:
    for p in reversed(kids):
        if p.poll() is None: p.terminate()
    time.sleep(0.2)
    for p in kids:
        if p.poll() is None: p.kill()
    shutil.rmtree(T, ignore_errors=True)
print(f"{how}: {'all good' if not bad else str(bad) + ' failed'}"); sys.exit(bad > 0)
