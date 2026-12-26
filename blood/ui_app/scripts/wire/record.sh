#!/bin/sh
# What this app says to another device, message by message: the fields' names, kinds and lengths, and
# the values of those that are no secret and not random. For a test vault, from a copy of the app
# that writes it down (the app itself cannot). Beside the Swift app's by compare.py.
#   record.sh <folder made by workspace.sh> <new folder>     the record: <new folder>/blood.txt
set -eu
here=$(cd "$(dirname "$0")" && pwd); from=$(cd "$1" && pwd); mkdir "$2"; to=$(cd "$2" && pwd)
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 BLOOD_CACHE_DIR=$to/cache; trap 'rm -rf "$to/cache" "$to/ws"' EXIT
mkdir "$to/ws"; for f in "$from"/*; do case ${f##*/} in ports) ;; *) cp -R "$f" "$to/ws/";; esac; done
python3 - "$to/ws/app/core/link.blood" "$here/tell.blood.txt" <<'P'
import sys
p, extra = sys.argv[1:]
t = open(p).read()
def sub(a, b, n=1):
    global t
    if t.count(a) != n: sys.exit(f"record: {t.count(a)} times in link.blood: {a[:60]}")
    t = t.replace(a, b)
sub("    fn keep(all: [(str, bool)]);\n", "    fn keep(all: [(str, bool)]);\n    fn note(name: str, line: str);\n")
sub("    fn keep(all: [(str, bool)]) { let _ = all.len() }\n", """    fn keep(all: [(str, bool)]) { let _ = all.len() }
    fn note(name: str, line: str) { try { std.sys.Fs.make_dir_all("$root.wire")?; std.os.save_atomic("$root.wire/$called.$name", std.bytes.of_str(line))? } catch { _ => () } }
""")
sub("    fn keep(all: [(str, bool)]) {\n", "    fn note(name: str, line: str) { let _ = name.len() + line.len() }\n    fn keep(all: [(str, bool)]) {\n")
sub("    let sealed = app.call.bytes(64 + m.b.len(),", "    c.noted(\">\", c.sent, m.b)\n    let sealed = app.call.bytes(64 + m.b.len(),")
sub("        let inner = read(plain)?\n", "        c.noted(\"<\", c.got - 1, plain)\n        let inner = read(plain)?\n")
open(p, "w").write(t + open(extra).read())
P
(cd "$to/ws" && blood build app.main --release -o "$to/app" 2>&1 | tail -1)
sh "$here/../../trio.sh" "$to/app" "$to/trio" > "$to/trio.txt" || { cat "$to/trio.txt" >&2; exit 1; }
# Each run, each device, in its own order.
for run in "$to"/trio/*/link.wire; do
    echo "# $(basename "$(dirname "$run")")"
    (cd "$run" && for f in *; do printf '%s %s\n' "$f" "$(cat "$f")"; done)
done > "$to/blood.txt"
wc -l < "$to/blood.txt"
