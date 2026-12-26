#!/usr/bin/env python3
"""Deliberately broken copies of the direct paths (blood/net/disco, and their part of blood/net/tailcat/node.blood), each of which
the two packages' own tests must catch: broken.py SCRATCH [NUMBER ...]. About 25 s each."""
import os, pathlib, shutil, subprocess, sys

HERE = pathlib.Path(__file__).resolve().parent
D, S, P, N = "disco/disco.blood", "disco/stun.blood", "disco/path.blood", "tailcat/node.blood"
COPIES = [
    (D, "if b[1] == 0 && d.len() % 18 == 0 {", "if b[1] == 0 {", "a cut call believed"),
    (D, "std.num.min(d.len() / 18, MAX_ENDS)", "d.len() / 18", "a call with addresses without end"),
    (D, "if node != [0u8; 32] { b.push_bytes(node) }", "b.push_bytes(node)", "a ping that names zeros"),
    (S, "^ 0x5354554e", "", "a wrong fingerprint"),
    (S, "if best is .Some(_) { best } else { plain }", "if plain is .Some(_) { plain } else { best }", "the older attribute first"),
    (S, "if (len + 3) / 4 * 4 > end - at { return .None }", "if len > b.len() { return .None }", "an attribute longer than the packet"),
    (P, "now > p.trusted), .None", "now > p.trusted + 60_000), .None", "a path trusted for ever"),
    (P, "p.trusted = now + TRUST", "p.trusted = now + BEAT", "trust that ends before the next answer"),
    (P, "(k.pinged ?? 0) + PING_EVERY <= now || k.pinged is .None", "true", "a flood of pings"),
    (P, "    for k in mut p.known { k.pinged = .None }\n    all(", "    all(", "a call that does not make us try at once"),
    (P, "if !k.called && (k.heard ?? 0) + ACTIVE_FOR < now", "if (k.heard ?? 0) + ACTIVE_FOR < now", "addresses told of forgotten"),
    (P, "if k.called && !ends.contains(k.end) { gone", "if false { gone", "old addresses kept"),
    (P, "if b == s.to && now > p.trusted {", "if false {", "a dead path kept"),
    (P, "if (p.used ?? 0) + ACTIVE_FOR < now { return t }", "", "an idle path pinged for ever"),
    (P, "if p.known[i].heard_tx == tx { return false }", "", "a ping answered twice"),
    (P, "|| better(s.to, latency, b, was)", "", "never a better path"),
    (P, "if x <= 1 && y == 0 { return false }", "", "back and forth between two as good"),
    (P, "b & 0xf0 == 16", "b & 0xe0 == 0", "the wrong addresses private"),
    (P, "if p.known.len() < MAX_KNOWN { p.known.push(Known { end: from", "if true { p.known.push(Known { end: from", "addresses without end"),
    (P, "    p.best = .None\n    p.trusted = 0\n    for k in", "    for k in", "the old path believed on a new network"),
    (N, "a.0 == from && a.1 == id", "a.1 == id", "STUN's answer taken from anyone"),
    (N, "a.0 == from && a.1 == id", "a.0 == from", "an answer to no question"),
    (N, "=> if from is .None && n.own.on {", "=> if n.own.on {", "a call taken from the network"),
    (N, "if relay { put(mut n, to, d, mut tx) }", "put(mut n, to, d, mut tx)", "the relay used for ever"),
    (N, "if used { ask_stun(mut n, now) } else {", "if true { ask_stun(mut n, now) } else {", "STUN without end"),
    (N, "        n.peers[i].call = true\n", "", "nobody called after STUN"),
    (N, "        for i in 0..n.peers.len() { n.peers[i].path.moved() }\n", "", "a change of network not noticed"),
    (N, "    for i in 0..n.peers.len() { call(mut n, i, mut tx) }\n}\n\n/// There is", "}\n\n/// There is", "nobody told of new addresses"),
    (N, "from: from ?? disco.v4", "from: disco.v4", "a pong that says it came through the relay"),
    (N, "else { for e in n.peers[0].path.everywhere() { to.push(.Some(e)) } }", "else {}", "a ping that is asked for by the relay alone"),
]
scratch = pathlib.Path(sys.argv[1]).resolve()
only = [int(x) for x in sys.argv[2:]] or range(len(COPIES))
ok = 0
for i in only:
    file, old, new, why = COPIES[i]
    d = scratch / f"b{i}"
    shutil.rmtree(d, ignore_errors=True)
    (d / "ws").mkdir(parents=True)
    subprocess.run([HERE / "../tailcat/stage.sh", d / "ws"], check=True)
    f = d / "ws/blood/net" / file
    s = f.read_text()
    assert s.count(old) == 1, (i, why, s.count(old))
    f.write_text(s.replace(old, new))
    (scratch / "cache").mkdir(exist_ok=True)
    env = dict(os.environ, BLOOD_CACHE_DIR=str(scratch / "cache"))
    caught, note = False, ""
    for p in ["disco", "tailcat"]:
        try:
            r = subprocess.run(["blood", "--db", str(d / "db"), "test", "--release", f"blood/net/{p}"], cwd=d / "ws", env=env, capture_output=True, text=True, timeout=150)
        except subprocess.TimeoutExpired:
            caught, note = True, "never ends"
            break
        last = [l for l in (r.stdout + r.stderr).splitlines() if "failed=" in l][-1:]
        note = last[0] if last else (r.stdout + r.stderr)[-300:]
        caught = bool(last) and r.returncode != 0 and "refused=0" in last[0] and "failed=0" not in last[0]
        if caught or not last or "refused=0" not in last[0]:
            break
    ok += caught
    print(f"{'caught' if caught else 'NOT CAUGHT'}  {i:2} {why}: {note}", flush=True)
    shutil.rmtree(d, ignore_errors=True)
shutil.rmtree(scratch / "cache", ignore_errors=True)
print(f"{ok} of {len(only)} caught")
sys.exit(ok != len(only))
