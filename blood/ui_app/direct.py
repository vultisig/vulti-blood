#!/usr/bin/env python3
"""The core's exported functions as Blood functions, for a program of Blood.

  direct.py <folder of mac/*.blood>

An exported function is a root: it wires the system's randomness, threads and
libm itself, and Blood lets nobody but C call it. In these copies the C name
goes, and where a function wires one of the program's own services it says
`needs` instead, so that the program's `main` gives it. Nothing else of a line
is changed: neither what is done nor in which order.

And the lock that the Swift wrapper has for each object (VBRuntime.swift). An object
in use by one thread is refused to every other (held.blood): each function that takes
a number gets a shell that waits and calls it again (`mac.patient`). The call has let
go of all it held by then, so two threads cannot wait for each other. Ending an object
waits too, so that it is never left unwiped. What is ended stays refused.
"""
import re, sys
from pathlib import Path

# A root's layer and the service it answers.
ROOTS = {
    "key_shares.System": "key_shares.Vc", "key_shares.Os": None,
    "std.sys.Random.Live": "std.sys.Random", "std.tasks.PoolTasks": "std.tasks.Tasks",
    "picture.Libm": "picture.Libm", "picture.Libmf": "picture.Libmf",
}
PROVIDE = re.compile(r"provide \{ ([^}]*) \} \{")
changed = 0
shells = 0


def direct(chunk):
    """One exported function, its signature first."""
    global changed
    needs = []

    def wired(m):
        # Not at a comma inside a layer's own arguments.
        layers = re.findall(r"[^,(]+(?:\([^)]*\))?", m[1])
        left = [l.strip() for l in layers if l.strip() and l.strip() not in ROOTS]
        for l in layers:
            s = ROOTS.get(l.strip())
            if s and s not in needs: needs.append(s)
        return "provide { " + ", ".join(left) + " } {" if left else "{"

    body = PROVIDE.sub(wired, chunk)
    if needs:
        head, sign, rest = body.partition(") -> i32 {")
        if not sign: sys.exit(f"direct: no signature: {chunk[:80]}")
        body = f"{head}) -> i32 needs {{ {', '.join(needs)} }} {{{rest}"
    changed += 1
    return shell(body)


def shell(body):
    """The function under another name, and one of its name that waits."""
    global shells
    m = re.match(r"pub fn (vb_mac_[a-z0-9_]+)\((.*?)\) -> i32( needs \{[^}]*\})? \{", body)
    if not m: sys.exit(f"direct: no signature: {body[:80]}")
    name, params, need = m[1], re.findall(r"(mut )?([a-z0-9_]+): ([^,\]]*\]?)", m[2]), m[3] or ""
    numbers = [p[1] for p in params if p[2].strip() == "u64"]
    if not numbers: return body
    shells += 1
    args = ", ".join(("mut " if p[0] else "") + p[1] for p in params)
    once = body.replace(f"pub fn {name}(", f"fn {name}_once(", 1)
    return once + f"""
pub fn {name}({m[2]}) -> i32{need} {{
    let tries: u64 = 0
    loop {{
        let got = {name}_once({args})
        if got != mac.held.CLOSED || !mac.patient.again([{", ".join(numbers)}], mut tries) {{ return got }}
    }}
}}
"""


for f in sorted(Path(sys.argv[1]).glob("*.blood")):
    parts = re.split(r'^@export\("vb_mac_[a-z0-9_]*"\)\n', f.read_text(), flags=re.M)
    out = parts[0]
    for p in parts[1:]:
        # The function ends at the first brace in the first column, or on its own line.
        first = p.split("\n", 1)[0]
        end = len(first) + 1 if first.endswith("}") else p.index("\n}\n") + 3
        out += direct(p[:end]) + p[end:]
    # ssh.blood asks the system by its own name inside, where no root wires it: the app's service there too.
    if "key_shares.Os" in out:
        out = out.replace("needs { key_shares.Os }", "needs { key_shares.Vc }").replace("key_shares.Os.getentropy(", "key_shares.Vc.entropy(")
        out = re.sub(r"provide \{ key_shares\.System \} \{", "{", out)
        if "key_shares.Os" in out: sys.exit(f"direct: key_shares.Os is used in another way in {f}")
    if "@export" in out: sys.exit(f"direct: an export is left in {f}")
    f.write_text(out)
# Every kind of object, as objects.blood lists them.
listed = (Path(sys.argv[1]) / "objects.blood").read_text()
kinds = re.findall(r"mac\.held\.end<([A-Za-z_.0-9]+)>\(h,", listed)
index = re.search(r"fn end_index\(.*?\{.*?mac\.held\.end<([A-Za-z_.0-9]+)>", (Path(sys.argv[1]) / "list.blood").read_text(), re.S)
if len(kinds) + 1 != len(re.findall(r"^    (?:\|\| |    \|\| )?mac\.", listed, re.M)) or not index: sys.exit("direct: objects.blood lists its kinds in another way")
(Path(sys.argv[1]) / "patient.blood").write_text("""// Written by direct.py: whether an object that was refused is in use, or no more.
namespace mac.patient

@derive(Copy, Eq) pub enum State { Gone, Busy, Free }

fn of<T: std.Portable + std.Storable + ?Discard>(h: u64) -> State {
    match std.hot.try_box_lease<T>(h, std.hot.box_key<T>()) {
        .Claimed { value } => {
            let (lease, v) = move value
            std.hot.box_restore<T>(move lease, move v)
            .Free
        },
        .Busy => .Busy,
        .Invalid => .Gone,
    }
}

@inline(never)
fn look(h: u64) -> State {
""" + "".join(f"    let s = of<{k}>(h)\n    if s != .Gone {{ return s }}\n" for k in kinds + ["mac.list." + index[1]]) + """    .Gone
}

pub fn state(h: u64) -> State {
    if h == 0 { return .Gone }
    // A free one was moved out of its slot and back.
    defer unlock.cover_stack()
    look(h)
}

/// How often a call is made again while all it needs is there and free: whoever had it
/// let go between the call and the look. A call refused for another reason ends here.
const AT_ONCE: u64 = 1000

/// Whether a refused call is to be made again; it has waited then. `numbers`: all the
/// call was given, objects or not.
pub fn again(numbers: [u64], mut tries: u64) -> bool {
    let free = false
    for h in numbers {
        match state(h) {
            .Busy => { rest(); return true }
            .Free => free = true,
            .Gone => (),
        }
    }
    tries += 1
    free && tries <= AT_ONCE
}

/// A fifth of a millisecond.
fn rest() {
    let f = std.sync.WaitFlag.new()
    let _ = f.wait_timeout(200000)
    std.sync.WaitFlag.close(move f)
}
""")
# The system's randomness may be asked from any thread (getentropy is safe there, and the
# Swift app calls the core from several): the app's own threads need it said.
rng = Path(sys.argv[1]).parent / "shares" / "rng.blood"
was = rng.read_text()
if was.count("pub extern service Os") != 1: sys.exit("direct: shares/rng.blood is another")
rng.write_text(was.replace("pub extern service Os", "pub shareable extern service Os"))
print(f"{changed} functions of the core, called as Blood; {shells} wait for an object in use")
