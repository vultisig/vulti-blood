#!/bin/sh
# walk.sh ASSEMBLED FOLDER SCRIPT...     the iPhone's own entry worked by scripts/*.txt on Linux, without a screen, each script a start of its own. FOLDER: a
# new one, whole path; a TEST vault. ASSEMBLED: an iOS workspace (workspace.sh), of which a copy is built, some five minutes the first time.
# The entry names what is Apple's alone and so no longer links here as it is. In the copy those calls stay open: a script makes none of them (`script` in
# `opened`), and one that did would end the program. So this says nothing of UIKit, the sheets, the Keychain or the network: run.sh does, in the simulator.
set -eu
here=$(cd "$(dirname "$0")" && pwd); . "$here/compiler.sh"      # `walk.sh --compiler`: which Blood it wants
from=$(cd "${1:?assembled iOS workspace}" && pwd); to=${2:?a new folder}; shift 2; [ $# -gt 0 ] || { echo "walk: no script" >&2; exit 2; }
case "$to" in /*) ;; *) echo "walk: a whole path for the folder" >&2; exit 2 ;; esac
# A folder in a container's Library: of that alone is made what iOS makes, and the app has to do the rest, as on a phone that never had it. The scripted keys make their
# folder before the vault is looked for, so this passes without `first_start` too: tests/clean_start_tests.blood and the simulator are what show that.
case "$to" in */Library/Application\ Support/*) [ ! -e "${to%%/Library/*}" ] || { echo "walk: not a new folder" >&2; exit 2; }; mkdir -p "${to%%/Library/*}/Library" ;; *) mkdir "$to" ;; esac
d=$(mktemp -d "${TMPDIR:-/tmp}/ios-walk.XXXXXXXX"); trap 'rm -rf "$d"' EXIT
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
cp -R "$from/." "$d/"; rm -rf "$d/.blood"
python3 - "$d" <<'P'
import re, sys
from pathlib import Path
d = Path(sys.argv[1]); n = 0
for part in ("shell", "pkg/objc", "pkg/ui", "blood", "apple_glass", "app"):
    for f in (d / part).rglob("*.blood"):
        t = f.read_text(); s = re.sub(r'(?m)^ *@target\(os: "macos"\)\n', "", t)
        if s != t: f.write_text(s); n += 1
if n < 10: sys.exit("walk: what is Apple's alone is not marked as it was")
# A library cannot carry the desktop window's flags; no window is opened.
for p in ("pkg/ui/package.blood", "pkg/ui/terminal/package.blood"):
    f = d / p; t = f.read_text(); i = t.index("linux: Link {"); j = t.find("windows: Link {", i); j = len(t) if j < 0 else j
    s = re.sub(r"(libs|ld_flags): \[.*?\]", r"\1: []", t[i:j], flags=re.S); f.write_text(t[:i] + s + t[j:])
f = d / "app/package.blood"; t = f.read_text()
if t.count("symbols: [") != 1: sys.exit("walk: package.blood is not as it was")
f.write_text(t.replace("symbols: [", 'symbols: ["walk_run", '))
f = d / "app/phone_walk.blood"
f.write_text(f.read_text() + '''
/// WALK: the folder and the scripts, a line each.
@export("walk_run") pub fn walk_run() -> i32 {
    provide { ui.WindowHost, std.sys.Host, std.os.Libc, std.tasks.PoolTasks, picture.Libm, picture.Libmf, key_shares.Os, key_shares.System } {
        let a = (std.sys.Env.var("WALK") ?? "").split("\\n")
        for path in a[1..] {
            let text = try { std.sys.Fs.read_text(path)? } catch { _ => return 5 }
            let r = Rig.open(a[0])
            if r.h == 0 { return 3 }
            let n: u64 = 0
            for line in text.lines() {
                n += 1
                if line.starts_with("#") || r.go(line) { continue }
                std.sys.Stdio.eprintln("walk: $path:$n: NO: $line\\n${r.tree()}")
                let _ = r.close()
                return 1
            }
            std.sys.Stdio.eprintln("walk: $path: to its end\\n${r.tree()}")
            let _ = r.close()
        }
        0
    }
}
''')
P
(cd "$d" && blood build app --emit staticlib -o walk.a > log 2>&1) || { grep -v '^ *|' "$d/log" | head -30; exit 2; }
printf 'int walk_run(void);\nint main(void) { return walk_run(); }\n' > "$d/walk.c"
cc -o "$d/walk" "$d/walk.c" "$d/walk.a" -Wl,--unresolved-symbols=ignore-all -lm -lpthread -ldl
all=$to; for s in "$@"; do all="$all
$(cd "$(dirname "$s")" && pwd)/$(basename "$s")"; done
WALK=$all timeout "${LIMIT:-300}" "$d/walk"
