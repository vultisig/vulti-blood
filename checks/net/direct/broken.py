#!/usr/bin/env python3
"""Deliberately broken copies of blood/net/libtailcat/direct.blood and of way.blood, each of which direct.py, judge.py or, with WAY,
../libtailcat/nearest.py must catch: broken.py GO.so BLOOD.so PEER SCRATCH [NUMBER ...]. 99 is an unbroken copy, which none may.
A copy counts as caught only by a line FAILED, or, marked `hangs`, by a check that does not come to its end."""
import os, pathlib, shutil, subprocess, sys

HERE = pathlib.Path(__file__).resolve().parent
TOP = HERE.parents[2]
D, W = "blood/net/libtailcat/direct.blood", "checks/net/direct/way.blood"
COPIES = [
    (D, ".System => if std.os.target() is .Linux | .MacOs { 0 } else { 2 },", ".System => 2,", "the system's roots never used", "direct"),
    (D, ".Nobody => 2,", ".Nobody => 0,", "nobody taken for the system", "trust"),
    (D, "x = if yes { 1 } else { 2 }", "x = if yes { 1 } else { 1 }", "a no taken for a yes", "trust"),
    (D, "let ok = c.judging < MOST_ASKED", "let ok = true", "judges without end", "trust"),
    (D, "    all.with_mutex({ mut c => c.judging = c.judging - 1 })\n    let_go_of(move all)\n}", "    let_go_of(move all)\n}", "a judge's place never free again", "trust"),
    (D, "at = at + 4 + n\n", "at = flat.len()\n", "only the first certificate shown", "trust"),
    (D, "c.options.roots.clone()", '""', "the roots for tests not used", "direct"),
    (D, "c.options.relay_only }", "false }", "direct paths though they are not wanted", "direct"),
    (D, "        .Peer { p, .. } => {\n            p.with_mutex({ mut s => s.common = common })", "        .Peer { p, .. } => {\n            p.with_mutex({ mut s => s.common = 0 })", "a server that does not know its Net", "direct"),
    (D, "    t.with_mutex({ mut x => x.common = n.n })\n", "", "a relay measured without its Net", "near"),
    (D, "std.num.min(ms, 1_000_000_000) * 1_000_000", "std.num.min(ms, 1_000_000_000) * 1_000", "microseconds for milliseconds", "direct"),
    (D, "let _ = conn_close_write(conn, 0)?", "let _ = conn", "the end not told", "direct"),
    (W, "        s.now = s.now || now\n", "", "", ""),
    (W, "    if token != 0 { net.cancel(token) }\n", "", "a dial that is not hung up", "direct"),
    (W, "    if now && conn != 0 { net.end(conn) }\n", "", "a connection that is not hung up", "direct"),
    (W, "            if asked { fail libtailcat.cancelled() }\n", "", "hung up before the token was there: it dials all the same", "direct"),
    (W, "whole.push_u32_be(b.len().to_u32())", "whole.push_u32_be(b.len().to_u32().swap_bytes())", "the length the wrong way round", "direct"),
    (W, "        if n > MAX_FRAME { return libtailcat.FAILURE }\n", "", "a frame of any length", "direct"),
    (W, "while at < into.len() { at = at + net.read(conn, 0, mut into[at..])? }", "at = net.read(conn, 0, mut into[at..])?", "a frame in pieces taken for whole", "direct"),
    (W, "    let _ = try net.finish(conn)\n", "", "the other side never hears the end", "direct"),
    (W, "    let _ = e.events.try_send(.Over { why })\n", "", "nobody is told that it is over", "direct"),
    (W, "        let _ = e.events.try_send(.Open)\n", "", "nobody is told that it is open", "direct"),
    (W, "    if client != 0 { e.net.end(client) }\n", "", "a client left for each dial", "direct"),
]
COPIES = [c for c in COPIES if c[3]]
go, blood, peer, scratch = [pathlib.Path(x).resolve() for x in sys.argv[1:5]]
only = [int(x) for x in sys.argv[5:]] or range(len(COPIES))
cache = scratch / f"cache-{os.getpid()}"
cache.mkdir(parents=True, exist_ok=True)
os.environ.update(BLOOD_CACHE_DIR=str(cache), BLOOD_OFFLINE="1")


def check(d, by):
    """Whether it passes, and what failed."""
    c, way = d / "checks/net/libtailcat", d / "out/way"
    env = dict(os.environ)
    args = {"direct": ["direct", way], "trust": ["trust", way], "near": ["nearest"]}[by]
    if by == "near":
        env["VN_WAY"] = str(way)
    try:
        r = subprocess.run([str(x) for x in (c / "live.sh", go, blood, peer, d / "run", *args)], env=env, capture_output=True, text=True, timeout=150)
    except subprocess.TimeoutExpired:
        return False, "NO FINDING, 150 s"
    bad = [l for l in (r.stdout + r.stderr).splitlines() if l.startswith("FAILED")]
    return r.returncode == 0, bad[0][:140] if bad else "" if r.returncode == 0 else f"NO FINDING, exit {r.returncode}: {(r.stdout + r.stderr)[-150:]!r}"


good = 0
for i in only:
    file, old, new, why, by = COPIES[i] if i < 99 else (D, "", "", "not broken", "")
    hangs, by = by.endswith(" hangs"), by.removesuffix(" hangs")
    d = scratch / f"b{i}"
    shutil.rmtree(d, ignore_errors=True)
    for p in ("blood/net", "blood/xchacha", "blood/mlkem", "checks/net/tailcat", "checks/net/libtailcat", "checks/net/tailcat-peer", "checks/net/direct"):
        shutil.copytree(TOP / p, d / p, ignore=shutil.ignore_patterns(".blood", "target", "__pycache__"))
    if old:
        s = (d / file).read_text()
        assert s.count(old) == 1, (i, why, s.count(old))
        (d / file).write_text(s.replace(old, new))
    r = subprocess.run([d / "checks/net/direct/build.sh", d / "out"], capture_output=True, text=True)
    assert r.returncode == 0, (i, why, (r.stdout + r.stderr)[-600:])
    for b in [by] if by else ["direct", "trust", "near"]:
        ok, note = check(d, b)
        if not ok:
            break
    fine = ok if not by else not ok and (hangs or "NO FINDING" not in note)
    good += fine
    print(f"{('NOT CAUGHT', 'caught')[fine] if by else ('CAUGHT', 'as it should')[fine]}  {i:2} {why}: {note}", flush=True)
    shutil.rmtree(d, ignore_errors=True)
shutil.rmtree(cache, ignore_errors=True)
print(f"{good} of {len(only)} as they should")
sys.exit(good != len(only))
