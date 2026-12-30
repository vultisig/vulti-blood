#!/usr/bin/env python3
"""stage.py <empty folder>: the phone's engine and what of the app it stands on, beside the Mac library's files (build.sh --with).

The engine (blood/watch_phone) is part of the app's package. Here it is compiled without the app's windows, toolkit and
network: with core/call.blood whole, the part of core/link.blood that reads and writes messages, and the two functions
of core/pieces.blood for a code. The parts are taken by the lines that begin and end them; one that is not there stops this."""
import sys
from pathlib import Path
root = Path(__file__).resolve().parents[3]; to = Path(sys.argv[1]); core = root / "blood/ui_app/core"
def cut(name, start, end, first=False):
    s = (core / name).read_text()
    if s.count(start) != 1 or (s.count(end) != 1 and not first): sys.exit(f"stage: {name} is not cut as it was: {start!r} {s.count(start)}, {end!r} {s.count(end)}")
    return s[s.index(start):s.index(end, s.index(start) if first else 0)]
for f in (root / "blood/watch_phone").glob("*.blood"): (to / f"wrist_{f.name}").write_text(f.read_text())
(to / "app_call.blood").write_text((core / "call.blood").read_text())
(to / "app_messages.blood").write_text("namespace app.link\n\n" + cut("link.blood", "// ------------------------------------------------------------- messages\n", "// -------------------------------------------------------------- the channel\n"))
(to / "app_codes.blood").write_text("namespace app.pieces\n\n" + cut("pieces.blood", "pub fn whole(move o: app.link.Out)", "fn digits_of(code: str)"))
(to / "app_beside.blood").write_text("namespace app.beside\n\npub " + cut("beside.blood", "fn number(m: app.link.In, k: str)", "/// The kept roster, or none.\n"))
(to / "app_cosigners.blood").write_text(cut("cosigners.blood", "namespace app.cosigners\n", "// ------------------------------------------------------- the parts that wait\n"))
(to / "app_adding.blood").write_text("namespace app.adding\n\n" + cut("adding.blood", "pub const WHOLE: u64", "\n", True) + "\n")
for f in ("wrist_calls.blood", "wrist_calls.toml"): (to / f).write_text((Path(__file__).parent / f).read_text())

# The engine calls the core as the app does: as Blood functions (direct.py). An exported function is a root that Blood may not
# call, so the library's C functions stand here as calls of those. The library is whole for the Swift around it, then.
import re, subprocess, tempfile
LAYER = {"key_shares.Vc": "key_shares.System", "std.sys.Random": "std.sys.Random.Live", "std.tasks.Tasks": "std.tasks.PoolTasks", "picture.Libm": "picture.Libm", "picture.Libmf": "picture.Libmf"}
mac = {f.name: f.read_text() for f in (root / "mac/blood-ffi").glob("*.blood")}
for n, s in mac.items(): (to / n).write_text(s)
with tempfile.TemporaryDirectory() as d:
    for n, s in mac.items(): (Path(d) / n).write_text(s)
    r = subprocess.run([sys.executable, str(root / "blood/ui_app/direct.py"), d], capture_output=True, text=True)
    if r.returncode: sys.exit(r.stdout + r.stderr)
    done = {f.name: f.read_text() for f in Path(d).glob("*.blood")}
out, count = "namespace mac.for_c\n", 0
for n, s in mac.items():
    names = re.findall(r'^@export\("(vb_mac_[a-z0-9_]+)"\)', s, re.M)
    if not names: continue
    space = re.search(r"^namespace (\S+)", s, re.M)[1]
    for name in names:
        m = re.search(rf"^pub fn {name}\((.*?)\) -> i32( needs \{{([^}}]*)\}})? \{{", done[n], re.M)
        if not m: sys.exit(f"stage: no {name} in {n}")
        args = ", ".join(("mut " if p[0] else "") + p[1] for p in re.findall(r"(mut )?([a-z0-9_]+): (?:[^,\[\]]|\[[^\]]*\])*", m[1]))
        call = f"{space}.{name}({args})"
        if m[3]: call = "provide { " + ", ".join(LAYER[x.strip()] for x in m[3].split(",")) + " } { " + call + " }"
        out += f'\n@export("{name}")\npub fn c_{name}({m[1]}) -> i32 {{ {call} }}\n'
        count += 1
for n, s in done.items(): (to / n).write_text(s)
(to / "for_c.blood").write_text(out)
print(f"stage: the engine and {count} functions of the library")
