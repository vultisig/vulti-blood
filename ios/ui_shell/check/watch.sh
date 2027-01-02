#!/bin/sh
# watch.sh ASSEMBLED [work folder]     the host of the paired Apple Watch on this computer (blood/ui_app/tests/watch_host_tests.blood): the real core, the
# engine (blood/watch_phone), the host (blood/ui_app/core/watch_host.blood), and what of the app they stand on, cut out of an assembled workspace
# (workspace.sh here, or blood/ui_app's). Without the window, the system and the entry, which do not link on Linux. KEEP=1 leaves the workspace, for watch-broken.py. Fails when a part is not as it was.
set -eu
here=$(cd "$(dirname "$0")" && pwd); from=$(cd "${1:?assembled iOS workspace}" && pwd)
d=${2:-$(mktemp -d "${TMPDIR:-/tmp}/phone-watch.XXXXXXXX")}; mkdir -p "$d"; d=$(cd "$d" && pwd)
[ -n "${KEEP:-}" ] || [ -n "${2:-}" ] || trap 'rm -rf "$d"' EXIT
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
python3 - "$from" "$d" "$here/../../../blood/ui_app/tests/watch_host_tests.blood" <<'P'
import re, shutil, sys
from pathlib import Path
at, to, tests = Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3]; a, core = at / "app", at / "app/core"
shutil.rmtree(to / "app", ignore_errors=True); (to / "app").mkdir(parents=True)
for f in ("blood", "pkg/image", "pkg/abi", "pkg/cbor", "pkg/verify"):
    if not (to / f).exists(): (to / f).parent.mkdir(exist_ok=True, parents=True); shutil.copytree(at / f, to / f)
# The core: every folder beside the app's own.
for f in a.iterdir():
    if f.is_dir() and f.name not in ("core", "screens", "tests", "groups"): shutil.copytree(f, to / "app" / f.name)
# The engine, which blood/ui_app/workspace.sh puts beside the app's core, and the host.
engine = sorted(core.glob("watch_*.blood"))
if len(engine) < 3: sys.exit("watch: the engine or its host is not in the workspace")
for f in engine: shutil.copy(f, to / "app" / f.name)
def cut(name, start, end=None):
    s = (core / name).read_text()
    if s.count(start) != 1: sys.exit(f"watch: {name} has {start!r} {s.count(start)} times")
    i = s.index(start); return s[i:s.index(end, i) if end else None]
def one(name, start): return cut(name, start, "\n") + "\n"
def fn(name, start): return cut(name, start, "\n}\n") + "\n}\n"
new = {
    "call": (core / "call.blood").read_text(),
    "build_kind": (core / "build_kind.blood").read_text(),
    "device": (core / "device.blood").read_text(),
    # What device.blood names of parts that are not here.
    "names": "namespace app.accounts\n\npub struct Ask {}\npub enum Told { Nothing }\n",
    "pixels": "namespace app.keys\n\n" + cut("keys.blood", "pub struct Pixels", "\n") + "\n",
    "cosigners": (core / "cosigners.blood").read_text(),
    "messages": "namespace app.link\n\n" + cut("link.blood", "// ------------------------------------------------------------- messages\n", "// -------------------------------------------------------------- the channel\n"),
    "beside": "namespace app.beside\n\n" + one("beside.blood", "pub const ROSTER: str") + one("beside.blood", "fn number(m: app.link.In, k: str)") + fn("beside.blood", "pub fn kept()") + one("beside.blood", "fn put(m: app.link.In)") + fn("beside.blood", "pub fn change("),
    "places": "namespace app.places\n\n" + one("places.blood", "pub const ALL: [str;") + one("places.blood", "pub const UNREAD_SAID: str") + fn("places.blood", "pub fn absent(") + fn("places.blood", "pub fn aside(") + one("places.blood", "pub const BESIDE: [str;") + fn("places.blood", "pub fn even("),
    "given_back": (core / "given_back.blood").read_text(),
    "stored": "namespace app.stored\n\n" + one("stored.blood", "pub const MAIN: str") + fn("stored.blood", "pub fn sure_read(") + one("stored.blood", "pub fn unread("),
    "marks": "namespace app.inbox\n\n" + one("inbox.blood", "fn mark_of(vault_bytes"),
    "auto": "namespace app.auto\n\n" + one("auto.blood", "fn mark_of(vault_bytes"),
    "codes": "namespace app.pieces\n\n" + cut("pieces.blood", "pub fn whole(move o: app.link.Out)", "fn digits_of(code: str)"),
    "adding": "namespace app.adding\n\n" + one("adding.blood", "pub const WHOLE: u64"),
    "pair": "namespace app.pair\n\n" + fn("pair.blood", "fn signed(") + fn("pair.blood", "pub fn responder(") + one("pair.blood", "pub fn complete("),
}
for n, s in new.items(): (to / "app" / f"part_{n}.blood").write_text(s)
shutil.copy(tests, to / "app")
p = (a / "package.blood").read_text()
deps = "\n".join(l for l in p.splitlines() if re.search(r'name: "(xchacha|image)"', l))
(to / "app/package.blood").write_text('Package {\n    name: "vulti_app"\n    caps: [.Random, .Clock, .Stdio, .Fs, .Env, .Scheduler]\n    deps: [\n' + deps + '\n    ]\n    ffi: Ffi { symbols: ["vc_*", "_exit", "getentropy", "sin", "cos", "pow", "exp", "expf", "cosf", "logf", "powf", "hypotf"] }\n}\n')
(to / "workspace.blood").write_text('Workspace { members: ["pkg/image", "pkg/abi", "pkg/cbor", "pkg/verify", "blood/xchacha", "blood/mlkem", "app"] }\n')
P
cd "$d"
[ -n "${MADE:-}" ] || blood test app.watch_host_tests
