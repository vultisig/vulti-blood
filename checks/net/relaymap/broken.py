#!/usr/bin/env python3
"""Deliberately broken copies of blood/net/relaymap, each of which
the package's own tests must catch: broken.py SCRATCH [NUMBER ...]."""
import os, pathlib, shutil, subprocess, sys

HERE = pathlib.Path(__file__).resolve().parent
COPIES = [
    ("map.blood", 'f.value.bool_or("Avoid", false)? ||', "", "regions to be avoided offered"),
    ("map.blood", "|| r.nodes.len() == 0 ", "", "a region without a relay offered"),
    ("map.blood", 'n.bool_or("STUNOnly", false)?', "false", "a node for STUN alone taken for a relay"),
    ("map.blood", "while at > 0 && out[at - 1].id > r.id", "while false", "regions in the file's order"),
    ("map.blood", "if !end.at_end() { fail BadMap {} }", "", "anything after the map"),
    ("map.blood", "|| t < least", "|| t <= least", "the last of two as quick"),
    ("probe.blood", "if p.asked > 1 {", "if true {", "the request that opens the connection counted"),
    ("probe.blood", "std.num.min(p.best ?? took, took)", "took", "the last time and not the better"),
    ("probe.blood", '!std.bytes.eq(head[9..12], "200")', "false", "any status taken for an answer"),
    ("probe.blood", "found.is_some() ||", "", "two lengths"),
    ("probe.blood", "n > MAX_BODY", "false", "a body without a limit"),
    ("probe.blood", "if end > MAX_HEAD { p.over = true }", "", "a head without a limit"),
    ("probe.blood", "if p.part.len() > want {", "if false {", "more than the answer"),
]
scratch = pathlib.Path(sys.argv[1]).resolve()
only = [int(x) for x in sys.argv[2:]] or range(len(COPIES))
ok = 0
for i in only:
    name, old, new, why = COPIES[i]
    d = scratch / f"b{i}"
    shutil.rmtree(d, ignore_errors=True)
    (d / "ws").mkdir(parents=True)
    subprocess.run([HERE / "../tailcat/stage.sh", d / "ws"], check=True)
    f = d / "ws/blood/net/relaymap" / name
    s = f.read_text()
    assert s.count(old) == 1, (i, why, s.count(old))
    f.write_text(s.replace(old, new))
    env = dict(os.environ, BLOOD_CACHE_DIR=str(scratch / "cache"))
    (scratch / "cache").mkdir(exist_ok=True)
    try:
        r = subprocess.run(["blood", "--db", str(d / "db"), "test", "--release", "blood/net/relaymap"], cwd=d / "ws", env=env, capture_output=True, text=True, timeout=120)
        last = [l for l in (r.stdout + r.stderr).splitlines() if "failed=" in l][-1:]
        caught = bool(last) and r.returncode != 0 and "refused=0" in last[0] and "failed=0" not in last[0]
        note = last[0] if last else (r.stdout + r.stderr)[-300:]
    except subprocess.TimeoutExpired:
        caught, note = True, "never ends (120 s; the right one takes 10)"
    ok += caught
    print(f"{'caught' if caught else 'NOT CAUGHT'}  {i:2} {why}: {note}", flush=True)
print(f"{ok} of {len(only)} caught")
sys.exit(ok != len(only))
