"""The window comes to the front for a code that a browser puts into a login of the open vault, and for no save: another window is before it, or it is minimised.
  /usr/bin/python3.12 front.py INSTALLED VAULT [x11|wayland]     VAULT: the folder of vault.py, of which a copy is used. Test words alone, no network. On Wayland it is looked at alone."""
import json, os, struct, subprocess as sp, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from daily import *
HOST = os.path.dirname(APP) + "/vulti-native-host"; CODE = "GEZDGNBVGY3TQOJQ"
OTHER = "import os; os.environ['NO_AT_BRIDGE'] = '1'; import gi; gi.require_version('Gtk', '3.0'); from gi.repository import Gtk; w = Gtk.Window(title='other'); w.set_default_size(900, 800); w.connect('destroy', Gtk.main_quit); w.show_all(); Gtk.main()"
def say(o):
    b = json.dumps(o).encode()
    out = sp.run([HOST], input=struct.pack("=I", len(b)) + b, env=d.env, capture_output=True, timeout=30).stdout
    return json.loads(out[4:]) if len(out) > 4 else None
def prop(w, p): return d.run("xprop", *(["-root"] if w is None else ["-id", str(w)]), p).stdout
def nodes(n):
    yield n
    for k in n.get("nodes", []) + n.get("floating_nodes", []): yield from nodes(k)
def top():
    """Which window has the keyboard, and which lies over the others."""
    if HOW != "x11": return next((n["name"] for n in nodes(json.loads(d.run("swaymsg", "-t", "get_tree").stdout)) if n.get("focused")), None),
    act = d.run("xdotool", "getactivewindow", "getwindowname").stdout.strip(); last = prop(None, "_NET_CLIENT_LIST_STACKING").split("#")[-1].split(",")[-1].strip()
    return act, d.run("xdotool", "getwindowname", str(int(last, 16))).stdout.strip() if last.startswith("0x") else ""
def ours(t): return all("Vulti" in x for x in t)
def theirs(t): return all(x == "other" for x in t)
def settle(f, t=6):
    end = time.time() + t
    while time.time() < end and not f(top()): time.sleep(.1)
    return top()
def minimised(): return "Iconic" in prop(mine, "WM_STATE")
a = start(); unlock(); home(); login("elm.example", "ada", "Test-3!elm lamp"); home()
mine = d.run("xdotool", "getactivewindow").stdout.strip() if HOW == "x11" else None
o = d.start("/usr/bin/python3.12", "-c", OTHER); t = settle(theirs); ok("-", "another window is in front", theirs(t), t)
r = say({"type": "save", "host": "oak.example", "username": "bob", "password": "Test-4!oak lamp"}); time.sleep(2.5); t = top(); ok("-", "a save leaves it there", r and r.get("ok") and theirs(t), (r, t))
r = say({"type": "add-code", "host": "elm.example", "username": "ada", "text": CODE}); t = settle(ours)
if HOW == "x11":
    ok("-", "a code brings the app to the front", r and r.get("ok") and ours(t), (r, t)); ok("-", "with the login it is in", says("Edit") and has("elm.example") and has("One-time code"))
    d.run("xdotool", "windowactivate", "--sync", d.run("xdotool", "search", "--name", "^other$").stdout.split()[-1]); t = settle(theirs); time.sleep(3); t = top(); ok("-", "put behind again it stays there", theirs(t), t)
    home_ = d.run("xdotool", "windowminimize", mine); time.sleep(1.5); ok("-", "minimised", minimised(), prop(mine, "WM_STATE"))
    r = say({"type": "save", "host": "fir.example", "username": "bob", "password": "Test-5!fir lamp"}); time.sleep(2.5); ok("-", "a save leaves it minimised", r and r.get("ok") and minimised(), r)
    r = say({"type": "add-code", "host": "oak.example", "username": "bob", "text": CODE}); t = settle(ours); ok("-", "a code brings it back, and to the front", r and r.get("ok") and ours(t) and not minimised(), (r, t))
else: print("      after a code:", r, t); ok("-", "the code is in the login", r and r.get("ok"), r)
a.terminate(); d.close(); shutil.rmtree(W, True); print(f"{sum(g for _, g in done)} of {len(done)}"); sys.exit(bad > 0)
