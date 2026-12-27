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
    ("map.blood", "    if !end.at_end() { fail BadMap {} }\n    let out", "    let out", "anything after the map"),
    ("map.blood", "|| t < least", "|| t <= least", "the last of two as quick"),
    ("probe.blood", "if p.asked > 1 {", "if true {", "the request that opens the connection counted"),
    ("probe.blood", "std.num.min(p.best ?? took, took)", "took", "the last time and not the better"),
    ("probe.blood", '!std.bytes.eq(head[9..12], "200")', "false", "any status taken for an answer"),
    ("probe.blood", "found.is_some() ||", "", "two lengths"),
    ("probe.blood", "n > MAX_BODY", "false", "a body without a limit"),
    ("probe.blood", "if end > MAX_HEAD { p.over = true }", "", "a head without a limit"),
    ("probe.blood", "if p.part.len() > want {", "if false {", "more than the answer"),
    ("choice.blood", "pub const SLOW_MS: u64 = 200", "pub const SLOW_MS: u64 = 199", "slow one too soon"),
    ("choice.blood", "ms > SLOW_MS {", "ms > SLOW_MS + 1 {", "slow one too late"),
    ("choice.blood", "near_ms.saturating_mul(3) < kept_ms.saturating_mul(2)", "near_ms.saturating_mul(3) <= kept_ms.saturating_mul(2)", "left for exactly two thirds"),
    ("choice.blood", "near_ms.saturating_mul(3) < kept_ms.saturating_mul(2)", "near_ms * 3 < kept_ms * 2", "a time that overflows"),
    ("choice.blood", " && id != c.kept_id {", " {", "switched to itself"),
    ("choice.blood", "if n.is_some() && c.dead == .Some(true) {", "if n.is_some() {", "left the first time it does not answer"),
    ("choice.blood", "if n.is_some() && c.dead == .Some(true) {", "if c.dead == .Some(true) {", "left though nobody answers"),
    ("choice.blood", "s.times >= DEAD_TIMES && ", "", "left after two starts"),
    ("choice.blood", "|| now < s.last || now - s.last > STALE", "|| now < s.last", "an old silence counted"),
    ("choice.blood", "now < s.last || ", "", "a clock that was set back"),
    ("choice.blood", "if ok { c.to(.Over, .Done(.Switched)) } else { c.to(.Kept, .Start(.Kept)) }", "if ok { c.to(.Over, .Done(.Switched)) } else { c.to(.Choosing, .TimeAll) }", "the kept one forgotten when the quicker does not start"),
    ("choice.blood", "            c.fell = true\n", "", "not told that the kept one failed"),
    ("choice.blood", "return if c.usable {", "return if true {", "one of another map used"),
    ("choice.blood", "if n.is_some() { c.to(.Nearest, .Start(.Near)) } else { c.to(.Any, .Start(.Any)) }", "if n.is_some() { c.to(.Any, .Start(.Near)) } else { c.to(.Any, .Start(.Any)) }", "given up when the nearest does not start"),
    ("choice.blood", "    c.to(.Over, .GiveUp)\n}", "    c.to(.New, .GiveUp)\n}", "goes on after its end"),
    ("choice.blood", '|| std.bytes.eq(a.raw()?, "1")', "|| true", "anything taken for true"),
    ("choice.blood", "if !r.host.is_empty() || !(x.kind()", "if !(x.kind()", "the last relay's name"),
    ("choice.blood", "(out[at - 1].id ?? std.i64.MAX) > (r.id ?? std.i64.MAX)", "false", "candidates in the file's order"),
    ("choice.blood", "if !end.at_end() || !(all.kind()", "if !(all.kind()", "more after the candidates' map"),
    ("fetch.blood", 'if !std.text.starts_with(url, "https://") { return .None }', "", "a map without TLS"),
    ("fetch.blood", "if x <= 0x20 || ", "if ", "an address that writes HTTP lines of its own"),
    ("fetch.blood", "if port == 0 || port > 65535 { return .None }", "if port == 0 { return .None }", "a port that is none"),
    ("fetch.blood", "if f.at is .Rest { .Done } else { .Bad }", ".Done", "a map cut off taken for whole"),
    ("fetch.blood", "if f.body.len() > MAX_MAP { f.at = .Bad }", "", "a map without end"),
    ("fetch.blood", "if v > 15 || digits > 7 {", "if v > 15 {", "a chunk of any size"),
    ("fetch.blood", "f.at = if line.len() == 0 { .Size } else { .Bad }", "f.at = .Size", "a chunk longer than it says"),
    ("fetch.blood", "{ .Bad } else { .Head } }", "{ .Bad } else { .Rest } }", "an answer on the way taken for the answer"),
    ("fetch.blood", " || fixed.is_some()", "", "two lengths of a map"),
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
    shutil.rmtree(d, ignore_errors=True)
    ok += caught
    print(f"{'caught' if caught else 'NOT CAUGHT'}  {i:2} {why}: {note}", flush=True)
shutil.rmtree(scratch / "cache", ignore_errors=True)
print(f"{ok} of {len(only)} caught")
sys.exit(ok != len(only))
