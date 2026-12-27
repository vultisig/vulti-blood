#!/bin/sh
# workspace.sh FOLDER      blood/ui_app's workspace, made the Linux app: the Linux files in the places where the Mac's go (blood/ui_app/on_mac), and the
# desktop's services beside them. blood/ui_app itself is not changed. Needs what blood/ui_app/workspace.sh needs: BLOOD_SRC, a clone of vultisig/blood with
# vulti/ui-linux (UI_REV names the commit; UI_TREE=1 takes the toolkit as it lies there), and BLOOD_STD_STORE, its own std.
set -eu
here=$(cd "$(dirname "$0")" && pwd) to=${1:?the folder to make}; root=$here/../..
sh "$root/blood/ui_app/workspace.sh" "$to"; to=$(cd "$to" && pwd)
if [ -n "${UI_TREE:-}" ]; then rm -rf "$to/pkg/ui"; cp -R "$BLOOD_SRC/pkg/ui" "$to/pkg/ui"; fi
rm -rf "$to/linux"; mkdir "$to/linux"; cp -R "$here/dbus" "$to/linux/dbus"; cp -R "$here/shell" "$to/linux/linux_shell"
sed -i 's#"app"\] }#"linux/dbus", "linux/linux_shell", "app"] }#' "$to/workspace.blood"
cp "$here"/on_linux/*.blood "$to/app/core/"
# The app's own package: two more packages, two more functions of C, and leave to ask for a thread and start a program.
python3 - "$to/app/package.blood" "$to/app/main.blood" <<'P'
import sys
p = sys.argv[1]; t = open(p).read()
def put(a, b):
    global t
    assert t.count(a) == 1, a
    t = t.replace(a, b)
put('caps: [.Random, .Clock, .Stdio, .Fs, .Env, .Scheduler, .Net]', 'caps: [.Random, .Clock, .Stdio, .Fs, .Env, .Scheduler, .Net, .Process]')
put('        Dep { name: "ui_shell", allow_ffi: true }\n', '        Dep { name: "ui_shell", allow_ffi: true }\n        Dep { name: "dbus", caps: [.Net, .Clock, .Env, .Scheduler], allow_ffi: true }\n'
    '        Dep { name: "linux_shell", caps: [.Net, .Clock, .Env, .Fs, .Scheduler, .Process, .Stdio], allow_ffi: true }\n')
put('symbols: ["vc_*", ', 'symbols: ["vc_*", "blood_linux_set_look", "blood_linux_set_symbols", "blood_linux_open_with_desktop", ')
open(p, "w").write(t)
# The desktop is asked over a socket: the two functions on the way from `main` to the window hand the network on.
import re
p = sys.argv[2]; t = open(p).read()
for f in ("beside", "go"):
    t, n = re.subn(r"(?m)^(fn " + f + r"\(.*needs \{ )", r"\1std.sys.Net, ", t); assert n == 1, f
open(p, "w").write(t)
P
