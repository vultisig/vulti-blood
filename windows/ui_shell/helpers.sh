#!/bin/bash
# helpers.sh OUTPUT-FOLDER      vulti-mcp.exe and vulti-native-host.exe for the installer, from a copy of blood/helpers: they use the app's own sockets and no
# variable. Needs `blood`, BLOOD_CC and BLOOD_STD_STORE as the app does. IN_THE_APP=false: helpers for a test, which go where its variables say.
# The app's folder is the name in blood/ui_app/core/own_name.blood; in a release build (VB_KIND=release, release/lib.sh) VULTI_APP_NAME, and the
# programs are built with --release.
set -eu; here=$(cd "$(dirname "$0")" && pwd) root=$(cd "$(dirname "$0")/../.." && pwd); mkdir -p "$1"; out=$(cd "$1" && pwd); s=$(mktemp -d); trap 'rm -r "$s"' EXIT
cp -R "$root"/blood/helpers/{relay,mcp,native_host} "$s/"; echo 'Workspace { members: ["relay", "mcp", "native_host"] }' > "$s/workspace.blood"; rm "$s"/*/*_tests.blood "$s/mcp/probe.blood"
sed "s/^const IN_THE_APP: bool = false\$/const IN_THE_APP: bool = ${IN_THE_APP:-true}/" "$here/helpers/place.blood" > "$s/relay/place.blood"; cp "$here/helpers/"{line.c,plain.blood} "$s/relay/"; { echo "#define HELPER"; cat "$here/c/no_dumps.c"; } > "$s/relay/no_dumps.c"
vb_root=$root; . "$root/release/lib.sh"
name=$(vb_id VULTI_APP_NAME "$(sed -n 's/^pub const NAME: str = "\(.*\)"$/\1/p' "$root/blood/ui_app/core/own_name.blood")" "the name people see")
case $name in ''|*[\"\\\$]*) vb_die "the app's name cannot be '$name'" ;; esac
printf '// Made by windows/ui_shell/helpers.sh: the folder of the app whose helpers these are.\nnamespace relay\n\nconst APP: str = "%s"\n' "$name" > "$s/relay/own_name.blood"
if vb_release; then how=--release; [ "${IN_THE_APP:-true}" = true ] || vb_die "a release build has no helpers for a test"; else how=; fi
python3 - "$s" <<'P'
import sys
from pathlib import Path
s = Path(sys.argv[1])
def change(name, *pairs):
    p = s / name; t = p.read_text()
    for a, b in pairs:
        assert a in t, f"{name}: {a!r} is not there"
        t = t.replace(a, b)
    p.write_text(t)
fd, app, shut = "Option<std.os.Fd>", "Option<relay.App>", ("std.os.close_quiet(move s)", "relay.hang_up(move s)")
libc = ("std.os.Libc }", "std.os.Libc, relay.Line }")
# The line to the app has a type of its own; stdin and stdout stay what they are.
change("relay/app.blood", (fd, "Option<App>"), ("pub fn enclosing_app(", "fn bundle_around("), ("needs { std.os.Libc } {\n    try { .Some(move std.os.unix_connect(path)?) } catch { std.os.Errno { .. } => .None }", "needs { Line } {\n    dial(path)"))
for d in ["mcp", "native_host"]: change(f"{d}/main.blood", (fd, app), ("std.os.Libc }", "std.os.Libc, relay.Line }"), ("std.os.Libc, relay.Plain }", "std.os.Libc, relay.Plain, relay.Line }"))
change("native_host/native_host.blood", (fd, app), shut, libc, ("relay.write_all(s, message) && relay.read_frame(s, 0, mut reply)", "relay.say_all(s, message) && relay.hear_frame(s, mut reply)"))
change("mcp/mcp.blood", (fd, app), shut, libc, ("relay.write_all(s, header) && relay.write_all(s, line) && relay.read_frame(s, 0, mut r.reply)", "relay.say_all(s, header) && relay.say_all(s, line) && relay.hear_frame(s, mut r.reply)"))
change("mcp/mcp.blood", ("    r.exec_updated()\n", ""))
change("mcp/main.blood", ("provide { Own } { before() }", "before()"))
change("mcp/package.blood", (', "getenv", "unsetenv", "strlen", "write", "memset_s", "explicit_bzero"', ""))
change("relay/package.blood", ('ffi: Ffi { symbols: ["usleep", "fork", "_exit", "waitpid", "open", "dup2"] }', 'ffi: Ffi { symbols: ["vl_*"], windows: Link { c_sources: ["line.c", "no_dumps.c"], libs: ["ws2_32"] } }'))
P
if vb_release; then cat "$root/blood/ui_app/in_release/no_switches.c" >> "$s/relay/no_dumps.c"; fi
cp "$here/helpers/update.blood" "$s/mcp/"; cd "$s"
for x in mcp:vulti-mcp native_host:vulti-native-host; do blood build $how ${x%:*}.main --target "windows-${ARCH:-x64}" -o "$out/${x#*:}.exe" > "$s/log" 2>&1 || { grep -v '^warning' "$s/log" | head -${N:-40}; exit 1; }; done
