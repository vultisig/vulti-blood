#!/usr/bin/env python3
"""Another program of the desktop: a GTK window whose whole face can be dragged, carrying the uri-list given."""
import sys, gi
gi.require_version("Gtk", "3.0")
from gi.repository import Gtk, Gdk
uris = sys.argv[1:]
w = Gtk.Window(title="dragsource"); w.set_default_size(200, 150)
b = Gtk.EventBox(); b.add(Gtk.Label(label="drag me")); w.add(b)
b.drag_source_set(Gdk.ModifierType.BUTTON1_MASK, [], Gdk.DragAction.COPY)
b.drag_source_add_uri_targets()
b.connect("drag-data-get", lambda _w, _c, data, _i, _t: data.set_uris(uris))
def end(_w, c): print("ended", int(c.get_selected_action()), flush=True)
b.connect("drag-end", end)
b.connect("drag-failed", lambda *_: (print("failed", flush=True), False)[1])
w.connect("destroy", Gtk.main_quit); w.show_all(); print("ready", flush=True); Gtk.main()
