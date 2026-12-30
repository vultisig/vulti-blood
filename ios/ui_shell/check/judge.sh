#!/bin/sh
# judge.sh ASSEMBLED     who judges a relay's certificate in the iPhone app (decisions 29 and 33), on Linux: the entry's own layer over a stand-in for Apple's
# answer, with libtailcat, road and TLS as the app has them, in a program that goes to a relay of this computer with a self-made certificate. A yes: the
# relay hears a request. A no: nothing after its certificate. No judge given: it is not dialled. ASSEMBLED: an iOS workspace (workspace.sh).
# BREAK=roots: Trust.System as other systems have it. BREAK=yes: a layer that says yes to all. Both have to fail.
# Apple's own answer is not here: reports/ios/relay-judge.md has the steps for a Mac.
set -eu
here=$(cd "$(dirname "$0")" && pwd); from=$(cd "${1:?assembled iOS workspace}" && pwd)
d=$(mktemp -d "${TMPDIR:-/tmp}/ios-judge.XXXXXXXX"); trap 'rm -rf "$d"' EXIT
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
mkdir -p "$d/app" "$d/blood" "$d/pkg" "$d/ui_shell"; cp -R "$from/blood/." "$d/blood/"; cp -R "$from/pkg/." "$d/pkg/"
sed 's/"apple_glass", //; s/"shell\/ui_shell", "shell\/ui_keys", /"ui_shell", /; s/"blood\/pkg_zxing", //' "$from/workspace.blood" > "$d/workspace.blood"
[ "${BREAK:-}" != roots ] || sed -i 's/fn who() -> Who { .Nobody }/fn who() -> Who { .System }/' "$d/blood/net/libtailcat/direct.blood"
printf 'Package {\n    name: "ui_shell"\n    caps: []\n}\n' > "$d/ui_shell/package.blood"
# Apple's answer: yes to a chain of a server at this name, and to nothing else.
cat > "$d/ui_shell/judge.blood" <<'J'
namespace ui_shell.judge

pub fn trusts(chain: Vec<Vec<u8>>, host: str) -> bool { !chain.is_empty() && chain[0].len() > 200 && host == "localhost" }
J
cat > "$d/app/package.blood" <<'M'
Package {
    name: "app"
    entry: "app.main"
    caps: [.Net, .Fs, .Clock, .Random, .Env, .Stdio, .Scheduler]
    deps: [
        Dep { name: "libtailcat", caps: [.Net, .Fs, .Clock, .Random, .Env, .Stdio, .Scheduler], allow_ffi: true }
        Dep { name: "nearby", caps: [.Net] }
        Dep { name: "here", caps: [.Net, .Clock, .Random, .Stdio, .Env], allow_ffi: true }
        Dep { name: "road", caps: [.Net, .Fs, .Clock, .Random, .Env, .Stdio, .Scheduler], allow_ffi: true }
        Dep { name: "ui_shell", caps: [], allow_ffi: true }
    ]
    ffi: Ffi { symbols: ["getpid"] }
}
M
python3 "$here/judge.py" cut "$from/app/main.blood" "$here/judge.blood" "$d/app/main.blood"
(cd "$d" && blood build app -o "$d/judge" > "$d/log" 2>&1) || { grep -v "^ *|" "$d/log" | head -30; exit 2; }
python3 "$here/judge.py" run "$d/judge" "$d"
