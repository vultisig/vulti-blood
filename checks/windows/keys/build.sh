#!/bin/bash
# build.sh WORKSPACE OUT.exe      keys_probe.blood in a workspace of the app (windows/ui_shell/workspace.sh), as a program: the app's `main` with eleven words
# more. The workspace is changed. Needs what building the app needs.
set -eu; here=$(cd "$(dirname "$0")" && pwd); out=$(realpath -m "$2"); for f in keys_probe door_probe accounts_probe pictures_probe wifi_probe bell_probe ends_probe agent_probe wide_probe; do sed "s/std\.os\.Libc\b/std.os.Libc, ui_shell.bell.Events/" "$here/$f.blood" > "$1/app/core/$f.blood"; done
python3 - "$(find "$1/app" -name main.blood -path '*app*' | xargs grep -l 'a\[0\] == "plain"')" <<'P'
import sys
p = sys.argv[1]; t = open(p).read(); a = '    if a.len() == 2 && a[0] == "plain" {\n'
if "keys_probe" not in t:
    assert t.count(a) == 1
    open(p, "w").write(t.replace(a, '    if a.len() == 2 && a[0] == "door" { return provide { std.sys.Threads.Live, app.doors_win.Sockets } { app.door_probe.run(a[1]) } }\n    if a.len() == 2 && a[0] == "browsers" { return provide { app.browsers_win.Registry } { app.door_probe.browsers(a[1]) } }\n' + '    if a.len() >= 3 && a[0] == "accounts" { return provide { app.accounts_win.Shared } { app.accounts_probe.run(a[1], a[2..]) } }\n' + '    if a.len() >= 2 && a[0] == "pictures" { return provide { app.host.Win32, app.device.Codecs, app.camera_win.Mf, app.wifi_win.Wlan, std.sys.Threads.Live } { app.pictures_probe.run(a[1..]) } }\n' + '    if a.len() == 1 && a[0] == "bell" { return app.bell_probe.run() }\n' + '    if a.len() == 1 && a[0] == "agent" { return provide { app.host.Win32 } { app.host.agent_texts() } }\n' + '    if a.len() == 1 && a[0] == "changes" { return provide { app.ends_win.Adapters } { app.ends_win.changes() } }\n' + '    if a.len() == 2 && a[0] == "burst" { return app.wide_probe.burst(a[1] == "wide") }\n' + '    if a.len() == 1 && a[0] == "room" { return app.wide_probe.room() }\n' + '    if a.len() == 1 && a[0] == "ends" { return provide { app.ends_win.Adapters } { app.ends_win.probe() } }\n' + '    if a.len() >= 1 && a[0] == "wifi" { return provide { app.wifi_win.Wlan } { app.wifi_probe.run(if a.len() > 1 { .Some(a[1].clone()) } else { .None }) } }\n' + '    if a.len() == 2 && (a[0] == "make" || a[0] == "again" || a[0] == "off") { return provide { app.keys_win.Cng } { app.keys_probe.run(a[0], a[1].replace("\\\\", "/")) } }\n' + a))
    # A `Trust` that is not std's own is the entry's to provide.
    t = open(p).read(); a = '        provide { std.Unsafe } { by_words(a) }\n'; assert t.count(a) == 1
    open(p, "w").write(t.replace(a, "".join('        if a.len() == 5 && (a[0] == "serve" || a[0] == "call") && a[4] == "%s" { return provide { app.ends_win.Adapters, std.sys.Threads.Live, road.second.None, %s } { app.wide_probe.run(a) } }\n' % x for x in (("wide", "app.ends_win.Here"), ("plain", "app.wide_probe.Plain"))) + a))
P
cd "$1"; blood build app.main --target "windows-${ARCH:-x64}" -o "$out"
