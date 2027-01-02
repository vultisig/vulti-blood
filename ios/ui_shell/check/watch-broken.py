#!/usr/bin/env python3
"""watch-broken.py ASSEMBLED WORK     blood/ui_app's watch_host_tests.blood against copies of its core/watch_host.blood and of the engine (blood/watch_phone/wrist.blood) that are broken in one place each: every one has to
fail, by a test and not by the compiler. WORK: an empty folder, which stays."""
import re, subprocess, sys
from pathlib import Path
here = Path(__file__).resolve().parent; at, d = sys.argv[1:3]
COPIES = [
    ("another seed than the identity's", "fn seed() -> Vec<u8> { app.device.Keys.seed() }", "fn seed() -> Vec<u8> { let s = app.device.Keys.seed(); s[0] = s[0] ^ 1; s }"),
    ("no signature of the device's", "fn sign(message: [u8]) -> Vec<u8> { app.device.Keys.sign(message) }", "fn sign(message: [u8]) -> Vec<u8> { app.device.Keys.sign(message[1..]) }"),
    ("in the background too", "let on = w.reachable && visible", "let on = w.reachable"),
    ("whether it can be reached is not asked", "w.reachable = bytes[0] & 1 != 0", "w.reachable = true"),
    ("a removed co-signer counts", "for e in app.cosigners.live(app.cosigners.read(k)) { known", "for e in app.cosigners.read(k) { known"),
    ("without the epoch", "epoch: e.epoch }) }", "epoch: 0 }) }"),
    ("a lost message counts as there", "bytes.len() == 1 && bytes[0] == 1, now)", "true, now)"),
    ("messages of 65,536 bytes", "const WATCH_MOST: u64 = 60000", "const WATCH_MOST: u64 = 65536"),
    ("a token for any check", "if a.0 == n { w.phone", "if a.0 != 0 { w.phone"),
    ("a check answered twice", "w.asks.retain { a => a.0 != n }", ""),
    ("an offer that waits is said once", "w.stand(visible, true)", "w.stand(visible, false)"),
    ("the files are not read again", "if w.here && worked && w.look_at == 0", "if false"),
    ("one that left another vault goes from this one", "!mark.is_empty() && g.1.contains(mark)", "true"),
    ("one that left another vault is forgotten", "{ wait.push(g.clone()) }", "{ }"),
    ("one that left is asked again", "if went { w.look() }", "if went { let _ = w.left() }"),
    ("without a name, from any of two vaults", "{ !others }", "{ true }"),
    ("one that left is offered a session before it goes", "    if !w.gone.is_empty() && w.left() { w.changed = true }\n", ""),
    ("Cancel is news without an offer", "if !w.phone[0].adding.is_empty() { w.news", "if w.phone[0].adding.is_empty() { w.news"),
    ("the clock never comes back", "if due != 0 { all.push(.Wait", "if due == 0 { all.push(.Wait"),
    ("nobody looks for the watch as the app comes to the front", "if visible && !w.seen { w.look() }", ""),
    ("it is looked for once only, however often the app comes back", "w.seen = false; w.owed = 0", "w.owed = 0"),
    ("the end leaves the engine", "    w = Watch {}\n", ""),
]
WRIST = [
    ("an offer's time begins before the watch has it", "half, who, purpose, home", "half, who, purpose, until: 1, home"),
    ("one not said to have arrived is over at once", "{ o.until = now + OFFER_WAIT; o.last", "{ o.until = if ok { now + OFFER_WAIT } else { now }; o.last"),
    ("an answer that has begun gives no time", "o.until = std.num.max(o.until, std.num.min(now + OFFER_WAIT, o.last))", "o.until = o.until"),
    ("streams that say nothing keep an offer for ever", "std.num.min(now + OFFER_WAIT, o.last)", "now + OFFER_WAIT"),
    ("an offer that is over is sent", "p.unsaid(o.sid); ", ""),
    ("an offer that waits is sent twice", "    if !sid.is_empty() { p.unsaid(sid) }\n    let m", "    let m"),
]
run = lambda **e: subprocess.run(["sh", str(here / "watch.sh"), at, d], capture_output=True, text=True, env={**__import__("os").environ, **e})
r = run(); print(r.stdout.strip().splitlines()[-1] if r.stdout.strip() else r.stderr)
if r.returncode: sys.exit("the whole one fails")
host, wrist = Path(d) / "app/watch_host.blood", Path(d) / "app/watch_wrist.blood"; missed = 0; ALL = [(host, *c) for c in COPIES] + [(wrist, *c) for c in WRIST]
for f, name, was, now in ALL:
    whole = f.read_text()
    if whole.count(was) != 1: sys.exit(f"{name}: {whole.count(was)} places")
    f.write_text(whole.replace(was, now))
    r = subprocess.run(["blood", "test", "app.watch_host_tests"], cwd=d, capture_output=True, text=True); out = r.stdout + r.stderr
    n = re.search(r"passed=(\d+) failed=(\d+) skipped=\d+ refused=(\d+)", out)
    ok = bool(n) and int(n[2]) > 0 and n[3] == "0"; missed += not ok
    print(f"{'caught' if ok else 'NOT CAUGHT'}: {name} ({n[0] if n else out[-300:]})", flush=True)
    f.write_text(whole)
print(f"{len(ALL) - missed} of {len(ALL)} caught"); sys.exit(missed > 0)
