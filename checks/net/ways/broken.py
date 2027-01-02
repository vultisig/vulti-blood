#!/usr/bin/env python3
"""blood/net/ways, whole and broken on purpose: broken.py SCRATCH [NUMBER ...]. Each copy must be caught by the simulator or the hostile words; number 0 is
the unbroken one, which must pass. `blood` is the one on PATH. About 5 s each."""
import pathlib, shutil, subprocess, sys

SRC = pathlib.Path(__file__).resolve().parents[3] / "blood/net/ways"
COPIES = [
    ("", "", "", "unbroken"),
    ("link", "if h.no == l.got + 1 {", "if true {", "what was there already handed on again"),
    ("link", "if h.no > l.got + 1 { return false }", "", "a gap let through"),
    ("link", "std.num.max(l.ways[u].upto + 1, l.out[0].no)", "std.num.max(l.ways[u].upto + 1, l.next - 1)", "a new way not given what the other lacks"),
    ("link", "upto: 0, usual", "upto: l.next - 1, usual", "a new way believed to have it all"),
    ("link", "        l.ways[i].owes = true\n", "", "nothing acknowledged"),
    ("link", "l.ways[u].late != NEVER { if best", "false { if best", "a late way kept"),
    ("link", "if l.using != .Some(way) { if", "if true { if", "a way that ended still in use"),
    ("link", "    if b.len() != l.out[k].len { l.end(); return }\n", "", "another length read again"),
    ("link", "now >= l.out[k].at + l.rules.kept_ms", "false", "kept without end"),
    ("link", "if kept && l.held + n > l.rules.kept { return false }", "", "kept without a bound"),
    ("link", "        .Gone => { l.end(); return },", "        .Gone => send(mut l, u, k, [], now),", "what is gone left out without a word"),
    ("link", ".Over => send(mut l, u, k, [], now),", ".Over => {},", "a gap for what was taken back"),
    ("link", "if l.full() { return false }", "", "what waits without a bound"),
    ("link", "if h.link != l.id ||", "if", "a message of another link taken in"),
    ("link", "|| !std.bytes.eq(peer, l.peer)", "", "another device's way let in"),
    ("link", "l.ways[i].late = NEVER\n", "\n", "a way that came back never used"),
    ("link", "std.num.min(2 * w.gap, BEHIND)", "0", "a narrow line taken for a dead one"),
    ("frame", "if (word is .Message) != (body > 0) || body > LONGEST { return .None }", "", "a body where none may be"),
]


def run(work, n):
    file, old, new, _ = COPIES[n]
    d = work / f"copy{n}" / "ways"
    shutil.rmtree(d.parent, ignore_errors=True)
    shutil.copytree(SRC, d)
    if file:
        p = d / f"{file}.blood"
        t = p.read_text()
        assert t.count(old) == 1, (n, t.count(old), old)
        p.write_text(t.replace(old, new))
    exe = d.parent / "ways-tool"
    # A database of its own: a shared one gave every copy the first one's program.
    b = subprocess.run(["blood", "--db", str(d.parent / "db"), "build", "ways.tool.main", "--release", "-o", str(exe)], cwd=d, capture_output=True, text=True)
    if not exe.exists():
        return "NOT BUILT " + " ".join((b.stdout + b.stderr).split())[:200]
    for what in (["fuzz", "1", "5000"], ["same"], ["sim", "1", "300", "all"], ["sim", "2", "30", "much"], ["sim", "3", "300", "one-ready"], ["sim", "4", "300", "single"]):
        try:
            r = subprocess.run([exe, *what], capture_output=True, text=True, timeout=60)
        except subprocess.TimeoutExpired:
            return " ".join(what) + ": hangs"
        if r.returncode:
            return " ".join(what) + f": {r.returncode} " + (r.stdout + r.stderr).strip()[-160:]
    shutil.rmtree(d.parent)
    return ""


work = pathlib.Path(sys.argv[1]).resolve()
work.mkdir(parents=True, exist_ok=True)
bad = 0
for n in [int(x) for x in sys.argv[2:]] or range(len(COPIES)):
    said = run(work, n)
    ok = (said == "") if n == 0 else bool(said) and not said.startswith("NOT BUILT")
    bad += not ok
    print(f"{'ok ' if ok else 'BAD'} {n:2} {COPIES[n][3]}: {said or 'nothing said'}", flush=True)
sys.exit(1 if bad else 0)
