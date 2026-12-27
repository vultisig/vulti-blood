"""A screen reader's side of a11y.py: libatspi, as Orca uses it. Says what it finds in the app named Probe, then what it hears until its input ends."""
import gi, sys, threading; gi.require_version("Atspi", "2.0"); from gi.repository import Atspi, GLib
Atspi.init(); desk = Atspi.get_desktop(0); app = next(a for a in (desk.get_child_at_index(i) for i in range(desk.get_child_count())) if a and a.get_name() == "Probe"); f = app.get_child_at_index(0); h = f.get_child_at_index(0)
def on(e): v = e.any_data if isinstance(e.any_data, str) and e.any_data else (e.source.get_name() if e.source else ""); print(e.type, e.detail1, v, flush=True)
l = Atspi.EventListener.new(on)
for k in ("object:property-change", "object:state-changed", "window:activate", "object:announcement"): l.register(k)
print("app", app.get_name(), f.get_role_name(), f.get_name(), h.get_role_name(), h.get_name(), flush=True)
loop = GLib.MainLoop(); threading.Thread(target=lambda: (sys.stdin.read(), GLib.idle_add(loop.quit)), daemon=True).start(); GLib.timeout_add_seconds(12, loop.quit); loop.run()
