#!/usr/bin/env python3
"""Deliberately broken copies of blood/net/tailcat/node.blood, each of which
the package's own tests must catch: broken.py SCRATCH [NUMBER ...]. The parts beneath have
copies of their own (checks/net/{tcaddr,derp,wireguard,tcp6})."""
import os, pathlib, shutil, subprocess, sys

HERE = pathlib.Path(__file__).resolve().parent
COPIES = [
    ("if x.len() >= 40 && std.bytes.eq(x[8..24], n.peers[i].inner) { n.stack.receive(x, now) }", "n.stack.receive(x, now)", "a client may speak for another inside"),
    ("if n.peers.len() >= MAX_PEERS {", "if false {", "clients without end"),
    ("let limit = if r == 0 { STRANGER_FOR } else if r == 1 { IDLE_FOR } else { SILENT_FOR }", "let limit = 0u64", "a stranger takes the place of one who is in"),
    ("else if !n.stack.talks(n.peers[i].inner) { 1 } else { 2 }", "else { 2 }", "clients that are done keep their places"),
    (" || r > rank { continue }", " { continue }", "one with a connection gives way before one without"),
    ("if now >= n.began + HELLO_FOR {", "if false {", "a client that never gives up"),
    ("n.hello_at = now + HELLO_EVERY", "n.hello_at = std.u64.MAX", "one hello only"),
    ("if d.len() < HELLO_LEN ||", "if false ||", "a short hello read past its end"),
    ("k[31] = k[31] & 127 | 64", "k[31] = k[31]", "keys not clamped"),
    ("\"github.com/tailscale/tailcat disco key v1\"", "\"github.com/tailscale/tailcat disco key v2\"", "another disco key"),
    ("key[0..10]", "key[1..11]", "another inner address"),
    ("        // Whichever it was, the connection is over.\n        let _: derp.Error = e\n        broke(mut n, .Failed)\n", "        let _: derp.Error = e\n", "a relay's fault not noticed"),
    (" || tx.len() + d.len() > MAX_WAITING { return }", " { return }", "what waits for the relay grows without end"),
    (" && now >= relay_limit(n) { broke", " && false { broke", "a silent relay waited for without end"),
    ("else { n.relay_heard + RELAY_FOR }", "else { n.relay_heard + JOIN_FOR }", "a relay given up between two keepalives"),
    ("    tx.clear()\n    n.relay.start", "    n.relay.start", "what was left for the old connection sent on the new"),
    ("    n.state = n.resume\n", "    n.state = if n.server { .Up } else { .Calling }\n", "a client that was in calls again after joining again"),
    ("                n.failures = 0\n", "", "the waits go on growing after a success"),
    ("else if !n.let_in { n.joined_at + JOIN_FOR }", "", "a relay that was told who we are and does not answer waited for 2 minutes"),
    ("    n.let_in = false\n", "", "a new relay taken for one that has let us in"),
    ("    introduced(mut n, now)\n    for e in", "    for e in", "a slow start that never goes on"),
    ("            .Ready { .. } => if !n.let_in {", "            .Ready { .. } => if false {", "never let in"),
    ("let wait = std.num.min(f * f * BACK_OFF, BACK_OFF_MOST)", "let wait = f * f * BACK_OFF", "waits without a limit"),
    ("    if n.state is .Failed | .RelaySilent { return }\n    if n.state is .Up { n.resume", "    if n.state is .Up { n.resume", "one failure told twice counted twice"),
    ("    if going(n, n.clock) {\n        if n.stack", "    if true {\n        if n.stack", "timers wake a node that cannot serve them"),
    ("if n.state is .Joining | .Rejoining { n.began + JOIN_FOR }", "if n.state is .Joining { n.began + JOIN_FOR }", "a relay that does not let us in again waited for 2 minutes"),
    ("if data.len() > 0 { n.relay_heard = now }", "", "a relay that speaks taken for silent"),
    ("else { relay_limit(n) } }\n", "else { std.u64.MAX } }\n", "nobody wakes for a silent relay"),
    ("    if n.state is .Calling { n.began = now }\n", "", "a call made again has only what is left of the first"),
    ("if n.welcome.len() > 0 && !n.welcome.contains(from) { return }", "", "a client not named is let in"),
    ("n.stack.count(!n.server)", "n.stack.count(n.server)", "busy taken the wrong way round"),
    ("        n.answers = n.answers + 1\n", "", "answers not counted"),
    (".Some(((inner_address(n.public), p), far))", ".Some((far, (inner_address(n.public), p)))", "the ends of a connection exchanged"),
    ("if who == n.peers[i].disco { disco_message", "if true { disco_message", "a disco message by any key's name"),
    ("if n.ping.contains(id) {", "if id == id {", "any pong taken for an answer"),
    ("disco.v4(127, 3, 3, 40, place)", "disco.v4(127, 3, 3, 40, 0)", "the wrong place named in a pong"),
    ("mut look, theirs)", "mut look, from)", "the disco key of a client taken from elsewhere"),
]
scratch = pathlib.Path(sys.argv[1]).resolve()
only = [int(x) for x in sys.argv[2:]] or range(len(COPIES))
ok = 0
for i in only:
    old, new, why = COPIES[i]
    d = scratch / f"b{i}"
    shutil.rmtree(d, ignore_errors=True)
    (d / "ws").mkdir(parents=True)
    subprocess.run([HERE / "stage.sh", d / "ws"], check=True)
    f = d / "ws/blood/net/tailcat/node.blood"
    s = f.read_text()
    assert s.count(old) == 1, (i, why, s.count(old))
    f.write_text(s.replace(old, new))
    env = dict(os.environ, BLOOD_CACHE_DIR=str(scratch / "cache"))
    (scratch / "cache").mkdir(exist_ok=True)
    try:
        r = subprocess.run(["blood", "--db", str(d / "db"), "test", "--release", "blood/net/tailcat"], cwd=d / "ws", env=env, capture_output=True, text=True, timeout=120)
        last = [l for l in (r.stdout + r.stderr).splitlines() if "failed=" in l][-1:]
        caught = bool(last) and r.returncode != 0 and "refused=0" in last[0] and "failed=0" not in last[0]
        note = last[0] if last else (r.stdout + r.stderr)[-300:]
    except subprocess.TimeoutExpired:
        caught, note = True, "never ends (120 s; the right one takes 10)"
    shutil.rmtree(d)
    ok += caught
    print(f"{'caught' if caught else 'NOT CAUGHT'}  {i:2} {why}: {note}", flush=True)
shutil.rmtree(scratch / "cache", ignore_errors=True)
print(f"{ok} of {len(only)} caught")
sys.exit(ok != len(only))
