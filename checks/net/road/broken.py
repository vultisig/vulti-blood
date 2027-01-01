#!/usr/bin/env python3
"""Deliberately broken copies of blood/net/road, each of which a part of road.py must catch by a line FAILED: broken.py GO.so PEER SCRATCH [NUMBER ...].
99 is an unbroken copy, which none may."""
import os, pathlib, shutil, subprocess, sys

HERE = pathlib.Path(__file__).resolve().parent
TOP = HERE.parents[2]
R, P, A = "blood/net/road/road.blood", "blood/net/road/pipe.blood", "blood/net/road/auto.blood"
COPIES = [
    (R, "        s.wanted.push((sid.clone(), false))\n", "", "a dial lost to the keep before it", "hasty"),
    (R, "s.sessions[i].waits = false\n", "", "a code good twice", "two_hosts"),
    (R, "s.sessions[i].waits && s.sessions[i].sid == sid && !sid.is_empty()", "s.sessions[i].waits", "any hello for the code on screen", "refused"),
    (R, 'c.str_or("sid", "")?.lower()', 'c.str_or("sid", "")?', "an id in capitals not known", "strangers"),
    (R, "now >= s.sessions[k].began + HELLO_HOLD)", "true)", "tailcat's hello not held back", "ways"),
    (R, "else if d.pipe.over || now >= d.since + ANSWER {", "else if d.pipe.over {", "silent strangers stay for ever", "strangers"),
    (R, "if hosts && s.doors.len() < MOST_DOORS {", "if s.doors.len() < MOST_DOORS {", "let in by tailcat with no code on screen", "refused"),
    (R, "leave(mut s, move pipe, now, false) } }\n}", "leave(mut s, move pipe, now, true) } }\n}", "hung up before the last frames are out", "ways"),
    (R, "    if token != 0 { net.cancel(token) }\n    // A second", "    if token != 0 { net.cancel(token) }\n    if listener != 0 { net.end(listener) }\n    // A second", "tailcat's server ended before the last frames are out", "quits"),
    (R, "        s.sessions[k].over = true\n", "", "a search that ends without a word", "nobody"),
    (R, "if s.sessions[k].refusal.len() > 0 {", "if false {", "a refusal kept from the caller", "refused"),
    (R, "                x.over = true\n            } else if x.looked", "            } else if x.looked", "a lost connection not told", "dies"),
    (R, "for p in [port, 0u16] {", "for p in [port] {", "no other port when it is taken", "strangers"),
    (R, "if s.failed || now >= s.asked + HOST_WAIT {", "if false {", "a code that waits for an address for ever", "keeps"),
    (R, "            s.fresh = true\n", "", "a new identity not told", "keeps"),
    (R, "    if hosts { host(mut s, now) } else { stop_hosting(mut s) }", "    if hosts || s.tcp.len() > 0 { host(mut s, now) }", "listens on with no code on screen", "strangers"),
    (R, "s.sessions[k].got.push_back(f.clone())\n                    s.news = true\n", "s.news = true\n", "the finish not handed on", "ways"),
    ("blood/net/tailcat/node.blood", "if p.inner == inner { return", "if true { return", "the first guest's path told for all", "apart"),
    (P, 'if w.is_direct(net) { "direct" } else { "relay" }', '"relay"', "always by the relay", "apart"),
    (R, "|| now >= x.looked + 250 {", "{", "the way looked at only once", "changes"),
    (R, "        if news { Bell.ring(bell) }\n", "", "a window that nobody wakes", "rings"),
    (R, "std.mem.replace(mut s.news, false)", "true", "a bell that never stops", "rings"),
    (R, "                s.moved = now\n                s.news = true\n", "                s.moved = now\n", "a frame does not ring", "rings"),
    (R, "                if !x.over { s.news = true }\n", "", "the end does not ring", "rings"),
    (R, "        s.late = true\n        s.news = true\n", "        s.late = true\n", "an address that does not come does not ring", "rings"),
    (A, "&& !s.auto.names.contains(f.instance)", "", "connects to itself", "sync_near"),
    (A, "if x.said == 1 { std.u64.MAX } else", "if x.said == 1 { now } else", "a host the caller is done with, again", "sync_near"),
    (A, "now + x.again }", "now + RECHECK }", "the caller's time for it not kept", "sync_near"),
    (A, "x.got.len() > 0 { now + RECHECK }", "x.got.len() > 0 { now }", "a host looked at again at once", "sync_near"),
    (A, "        stop_auto(mut s, now)\n        s.auto.next_round", "        s.auto.next_round", "a new round under the old name", "sync_near"),
    (A, "if s.auto.host { came", "if true { came", "takes connections by tailcat without hosting", "sync_far"),
    (A, "if !s.o.tailcat || s.auto.dials[i].busy ||", "if !s.o.tailcat ||", "a second connection beside the first", "sync_far"),
    (A, "d.busy = false; d.state = 2; s.news = true", "d.busy = false; d.state = 0; s.news = true", "no answer, not told", "sync_far"),
    (A, "if s.o.tailcat { now } else { s.auto.far_from }", "s.auto.far_from", "tailcat waits for the local network", "sync_both"),
    (A, "if shows || count(s)", "if count(s)", "let in while a code is on screen", "sync_both"),
    (A, "if x.first_by != 0 && now >= x.first_by ||", "if", "a host that says nothing for ever", "sync_both"),
    (R, "        if is_auto(f.instance) { continue }\n", "", "a scanned code sought at a host of automatic sync", "sync_near"),
    (R, "return x.over && x.got.len() == 0", "return x.over", "over while frames still wait", "strangers"),
    (P, "if n > MAX_FRAME { return false }", "", "a frame of any length", "strangers"),
    (P, "if p.over || frame.len() > MAX_FRAME { return false }", "if p.over { return false }", "sends a frame too long", "ways"),
    (P, "        t.into.consume(4 + n)\n", "        t.into.clear()\n", "what follows a frame in one packet lost", "strangers"),
    (P, "if t.into.len() < 4 + n { return true }", "if t.into.len() < 4 + n { return false }", "a frame in pieces refused", "strangers"),
    (P, "        t.out.consume(n)\n", "        t.out.clear()\n", "what the socket did not take lost", "strangers"),
    (R, "if near { said_no(mut s.sessions[k].spots[i], f) }", "", "one that refuses speaks for the next of its name", "heirs"),
    (R, "if silent { s.sessions[k].spots[i].refused = true }", "", "one that ended without a word speaks for the next of its name", "heirs"),
    (P, "if n == 0 { over = true }", "if n == 0 { break }", "the other side's end not seen", "dies"),
    ("blood/net/road/far.blood", "r.won != 0 && (r.won == 2) != far", "false", "both ways used, and a code's hello sent twice", "second"),
    ("blood/net/road/far.blood", "const EXTRA_WAIT: u64 = 1500", "const EXTRA_WAIT: u64 = 0", "a code without iroh's address though it was all but there", "second"),
    ("blood/net/road/far.blood", "const RACE_GRACE: u64 = 4000", "const RACE_GRACE: u64 = 400", "the slower way cut off too soon to be counted", "second"),
    ("blood/net/road/far.blood", "if r.fell {", "if false {", "a way that failed first not counted", "second"),
    (R, "x.race.both = x.dial_at != 0 && x.far_at != 0", "x.race.both = true", "a dial with one way counted", "second"),
    (R, "if s.far.on && move parts.iroh", "if false && move parts.iroh", "iroh never dialled", "second"),
    ("blood/net/road/auto.blood", "beaten = s.auto.dials[i].race.beaten(k.far)", "beaten = false", "two sessions of automatic sync with one device", "second"),
    (R, "if why != s.trouble {", "if false {", "the relay's trouble not told to a host", "told_why"),
    (R, "{ s.dial_trouble = t.pipe.said() }", "{ }", "why a dial failed not told", "told_why"),
    (R, "&& !x.joined && x.refusal.len() == 0 }", "&& !x.joined && x.refusal.len() > 0 }", "nobody found not told", "nobody"),
    (R, "{ net.network_changed() }", "{ }", "the network's word not handed on", "changed"),
    ("blood/net/libtailcat/direct.blood", "            s.look = true\n            nudge(s)\n", "            s.look = true\n", "a word that waits until something else happens", "changed"),
    ("blood/net/libtailcat/engine.blood", "|| a.by_app { LOOK_SELDOM }", "{ LOOK_SELDOM }", "looks every 5 s though it is told", "changed"),
]
go, peer, scratch = [pathlib.Path(x).resolve() for x in sys.argv[1:4]]
only = [int(x) for x in sys.argv[4:]] or range(len(COPIES))
cache = scratch / f"cache-{os.getpid()}"
cache.mkdir(parents=True, exist_ok=True)
os.environ.update(BLOOD_CACHE_DIR=str(cache), BLOOD_OFFLINE="1")
FOLDERS = ("blood/net", "blood/xchacha", "blood/mlkem", "checks/net/tailcat", "checks/net/libtailcat", "checks/net/tailcat-peer", "checks/net/road")
tree = scratch / f"tree-{os.getpid()}"
for p in FOLDERS:  # as it is now, whatever is edited meanwhile
    shutil.copytree(TOP / p, tree / p, ignore=shutil.ignore_patterns(".blood", "target", "__pycache__"))

good = 0
for i in only:
    file, old, new, why, part = COPIES[i] if i < 99 else (R, "", "", "not broken", "")
    d = scratch / f"b{i}"
    shutil.rmtree(d, ignore_errors=True)
    shutil.copytree(tree, d)
    if old:
        s = (d / file).read_text()
        assert s.count(old) == 1, (i, why, s.count(old))
        (d / file).write_text(s.replace(old, new))
    r = subprocess.run([d / "checks/net/road/build.sh", d / "out"], capture_output=True, text=True)
    assert r.returncode == 0, (i, why, (r.stdout + r.stderr)[-600:])
    try:
        r = subprocess.run([str(x) for x in (d / "checks/net/libtailcat/live.sh", go, go, peer, d / "run", *(["changed"] if part == "changed" else ["road", d / "out/road"]))],
                           env=dict(os.environ, ROAD_ONLY=part, ROAD_LIMIT="300", VN_ROAD=str(d / "out/road")), capture_output=True, text=True, timeout=320)
        bad = [l for l in (r.stdout + r.stderr).splitlines() if l.startswith("FAILED ")]
        note = bad[0][:130] if bad else "" if r.returncode == 0 else f"NO FINDING, exit {r.returncode}: {(r.stdout + r.stderr)[-150:]!r}"
    except subprocess.TimeoutExpired:
        bad, note = [], "NO FINDING, 320 s"
    fine = bool(bad) if old else r.returncode == 0
    good += fine
    print(f"{('NOT CAUGHT', 'caught')[fine] if old else ('CAUGHT', 'as it should')[fine]}  {i:2} {why}: {note}", flush=True)
    shutil.rmtree(d, ignore_errors=True)
shutil.rmtree(cache, ignore_errors=True)
shutil.rmtree(tree, ignore_errors=True)
print(f"{good} of {len(only)} as they should")
sys.exit(good != len(only))
