#!/usr/bin/env python3
"""watch-broken.py ASSEMBLED     tests/d_watch_tests.blood against screens/d_watch.blood and d_watch_setup.blood (and what calls it) broken in one place at a time. ASSEMBLED: a
workspace of workspace.sh; its app is changed for the run and put back. All the faults are built into one program, which has every test once for each of them
with that one switched on: a build of the whole app takes minutes. Every one has to fail a test, and with none on all have to pass."""
import os, re, subprocess, sys
from pathlib import Path
at = Path(sys.argv[1]); only = sys.argv[2:]
W, C, F, S, D, L, P, H = "screens/d_watch.blood", "screens/d_cosign.blood", "flow.blood", "state.blood", "screens/devices.blood", "screens/list.blood", "screens/split_codes.blood", "screens/way_in.blood"
N, K, A = "screens/d_watch_setup.blood", "work.blood", "screens/d_add.blood"
E, G = "core/watch_wrist.blood", "groups/system.blood"
# What, where, the expression as it is, the one in its place.
COPIES = [
    ("one that is removed here keeps its session", C, "s.system.watch.drop_removed()\n", "if !BROKEN { s.system.watch.drop_removed() }\n", None),
    ("one that another device removed keeps its session", C, "{ s.system.watch.drop_removed(); ", "{ if !BROKEN { s.system.watch.drop_removed() }; ", None),
    ("a watch that is not paired is offered", W, "s.system.watch.phone.is_empty() || !s.system.watch.paired || adding_watch(s)", "s.system.watch.phone.is_empty() || (!s.system.watch.paired && !BROKEN) || adding_watch(s)", None),
    ("beside a watch that helps, the iPhone's page goes on with no press", W, "s.words.os != .Ios || one_helps(s) ||", "s.words.os != .Ios || (one_helps(s) && !BROKEN) ||", None),
    ("one that was left out cannot be added again", C, "            if can_set_up(s, r.id)", "            if !BROKEN && can_set_up(s, r.id)", None),
    ("the vault is not asked for its code", W, "s.key_share == 0 && !s.system.cosign.rows.is_empty()", "false"),
    ("what wanted the code goes on after Cancel", W, "pub fn wrist_done(mut s: app.App) { ", "pub fn wrist_done(mut s: app.App) { if BROKEN { return }; ", None),
    ("nothing goes on after the code", W, "s.todo.push(.AddDevice)\n        .Watch =>", "(if BROKEN { () } else { s.todo.push(.AddDevice) })\n        .Watch =>", None),
    ("the watch is not told of Cancel", W, "if !goes_on { s.system.watch.phone[0].cancel() }", "if !goes_on && !BROKEN { s.system.watch.phone[0].cancel() }", None),
    ("the other device is not told of Cancel", W, 'if a.side.ch.there() { a.side.fail_with("cancelled") }', 'if a.side.ch.there() && !BROKEN { a.side.fail_with("cancelled") }', None),
    ("a cancelled unlock keeps the vault", W, "{ let v = std.mem.replace(mut s.flow.stored, app.stored.Stored.empty()); v.end() }\n    app.call.end(std", "{ if !BROKEN { let v = std.mem.replace(mut s.flow.stored, app.stored.Stored.empty()); v.end() } }\n    app.call.end(std", None),
    ("an old co-signer's number is used again", W, "taken.push(e.id)", "(if BROKEN { () } else { taken.push(e.id) })", None),
    ("no mark for a real vault", W, 'mark: if decoy { "" }', 'mark: if decoy || BROKEN { "" }', None),
    ("an open link is not asked", W, "if a.key == 0 && !decoy {", "if a.key == 0 && !decoy && !BROKEN {", None),
    ("the entries' codes stay behind", W, "if e.totp.is_some() { n += 1", "if e.totp.is_some() && !BROKEN { n += 1", None, "if e.totp.is_some() { mac", "if e.totp.is_some() && !BROKEN { mac"),
    ("the part is made with this device's own number twice", W, "s.system.wrist.adding[0].key, k, me, id", "s.system.wrist.adding[0].key, k, (if BROKEN { k } else { me }), id", None),
    ("the new watch is not kept", W, "    app.beside.change() { mut k =>\n        let (all, new) =", "    let off = BROKEN\n    app.beside.change() { mut k =>\n        if off { return false }\n        let (all, new) =", None),
    ("the linked device does not hear that it joined", W, "say_link(mut s, a.other, move o) }\n    }\n    let (quiet", "if !BROKEN { say_link(mut s, a.other, move o) } }\n    }\n    let (quiet", None),
    ("the files are not read again for the new watch", W, "    s.system.watch.again()\n", "    if !BROKEN { s.system.watch.again() }\n", None),
    ("the watch is not asked at an unlock", W, "if s.system.watch.phone.is_empty() || (!s", "if BROKEN || s.system.watch.phone.is_empty() || (!s", None),
    ("it is asked for a share of another time", W, "phone[0].unlock(share, open, epoch,", "phone[0].unlock(share, open, epoch + (if BROKEN { 1u32 } else { 0 }),", None),
    ("no code when the watch is silent", W, "if s.flow.stored.one_device() { watch_silent", "if s.flow.stored.one_device() && !BROKEN { watch_silent", None),
    ("no code when the watch is away", W, "    if one { watch_silent(mut s) }\n    one\n", "    if one && !BROKEN { watch_silent(mut s) }\n    one && !BROKEN\n", None),
    ("the name is not kept for Try again", W, "s.system.wrist.name = if one ||", "s.system.wrist.name = if BROKEN { \"\" } else if one ||", None),
    ("a code is asked of a vault that has none", W, "let picture = s.open.stored.no_code()", "let picture = s.open.stored.no_code() && !BROKEN", None),
    ("a scan is offered for a code that is not there", W, "let code = !v.no_code()", "let code = !v.no_code() || BROKEN", None),
    ("who opened it is not shown", W, "watch_now(s) + OPENED_FOR", "watch_now(s) + (if BROKEN { 0 } else { OPENED_FOR })", None),
    ("that it helped is not noted", W, "            note_helped(mut s, id)\n", "            if !BROKEN { note_helped(mut s, id) }\n", None),
    ("which radio is not told apart", W, 'if near == "uwb"', 'if near == "uwb" || BROKEN', None),
    ("a locked Get does not ask", W, "    if want.is_empty() { return }\n", "    if want.is_empty() || BROKEN { return }\n", None),
    ("it asks again in every round", W, "if s.system.wrist.code.of == want { return }", "if s.system.wrist.code.of == want && !BROKEN { return }", None),
    ("the pieces are not named beside the roster", W, "if ids != named(k) {", "if ids != named(k) && !BROKEN {", None),
    ("the pieces are given in every round", W, "if s.system.wrist.given == of { return }", "if (s.system.wrist.given == of) != BROKEN { return }", None),
    ("another vault's challenge is answered", W, 'if m.bytes("challenge")? != mine', 'if (m.bytes("challenge")? != mine) != BROKEN', None),
    ("the decoy gives its part after a scan", W, "if s.flow.stored.decoy {", "if s.flow.stored.decoy && !BROKEN {", None),
    ("a scan's part is not waited for on the right channel", W, "if linked { say_link(mut s, to, move o) } else { s.system", "if linked || BROKEN { say_link(mut s, to, move o) } else { s.system", None),
    ("Cancel on the watch does nothing", W, 'way == .Part { watch_failed(mut s, say_no("Denied")) }', 'way == .Part { if !BROKEN { watch_failed(mut s, say_no("Denied")) } }', None),
    ("Unlock asks for the key and not for the name", W, "&& s.system.cosign.helped }", "&& s.system.cosign.helped && !BROKEN }", None),
    ("the steps do not follow the watch", W, "    if s.system.watch.reachable { return", "    if s.system.watch.reachable && !BROKEN { return", None),
    ("nobody hears a linked device's answer", C, "    if heard_member(mut s, m) { return true }\n", "    if !BROKEN && heard_member(mut s, m) { return true }\n", None),
    ("a scan for it is refused", F, 'else if m.t() == "cosign_request" {', 'else if m.t() == "cosign_request" && !BROKEN {', None),
    ("Add device does not ask which", S, "if s.screen == .Unlocked { s.screen = .System { screen: .AddChoice } }", "if s.screen == .Unlocked && !BROKEN { s.screen = .System { screen: .AddChoice } }", None),
    ("Add device does not say that the watch stops", A, "if !watch.is_empty() { out.push", "if !watch.is_empty() && !BROKEN { out.push", None),
    ("a watch is added with no Add device before", W, "if takes_watch(s) && s.can_add_device() && s.screen ==", "if takes_watch(s) && s.can_add_device() && (BROKEN || s.screen ==", None, ".AddChoice }) {\n            s.path = []", ".AddChoice })) {\n            s.path = []"),
    ("a computer has Add watch", W, "{ s.words.os.phone() && s.open.there() }", "{ (s.words.os.phone() || BROKEN) && s.open.there() }", None),
    ("Add watch goes on with no watch paired", W, "if !can_add_watch(s) { return (", "if !can_add_watch(s) && !BROKEN { return (", None),
    ("Add watch does not say that Bluetooth is off", W, "if s.system.watch.trouble & 32 != 0 { return", "if s.system.watch.trouble & 32 != 0 && !BROKEN { return", None),
    ("Add watch does not say that Vulti is not on it", W, "    if !s.system.watch.installed { return (\"Install", "    if !s.system.watch.installed && !BROKEN { return (\"Install", None),
    ("Add device is off after the watch", D, "|| app.system.wants_code(s)) &&", "|| (app.system.wants_code(s) && !BROKEN)) &&", None),
    ("the foot does not say who opened it", L, "s.open.stored.one_device() && !s.system.cosign.rows.is_empty() {\n", "s.open.stored.one_device() && !s.system.cosign.rows.is_empty() && !BROKEN {\n", None),
    ("the code's origin is another device's", P, "if k.by.is_empty() {", "if k.by.is_empty() || BROKEN {", None),
    ("the home says it needs the key", H, "if app.system.watch_opens(s) { NEEDS_WATCH", "if app.system.watch_opens(s) && !BROKEN { NEEDS_WATCH", None),
    ("setup: a watch that is not paired can be chosen", N, "&& s.system.watch.paired }", "&& (s.system.watch.paired || BROKEN) }", None),
    ("setup: every system has the row", N, "{ s.words.os.phone() &&", "{ (s.words.os.phone() || BROKEN) &&", None),
    ("setup: the code is not kept as a code", N, "s.alone.with_code = true", "s.alone.with_code = !BROKEN", None),
    ("setup: the picture passes for the code", N, "if picture != wanted {", "if picture != wanted && !BROKEN {", None),
    ("setup: the vault is saved before its code is read back", K, "app.system.begin_with_watch(mut s, n, f.slot, f.decoy_slot)?; return }", "app.system.begin_with_watch(mut s, n, f.slot, f.decoy_slot)?; if BROKEN { let _ = s.alone.stored.saved_with(.None)? }; return }", None),
    ("setup: the spare's key is lost with the new vault", K, "    app.system.keep_spare(mut s)\n", "    if !BROKEN { app.system.keep_spare(mut s) }\n", None),
    ("setup: the watch is passed over", K, "{ app.system.add_at_setup(mut s); return }", "{ if BROKEN { s.screen = .KeepBackup } else { app.system.add_at_setup(mut s) }; return }", None),
    ("setup: Cancel at the watch ends it", N, "        return .Some(.System { screen: .WatchLater { why: \"\" } })\n", "        if BROKEN { setup_over(mut s); return .None }\n        return .Some(.System { screen: .WatchLater { why: \"\" } })\n", None),
    ("setup: a failure ends it", W, "if s.system.wrist.setup { s.stop(); s.screen = .System { screen: .WatchLater", "if s.system.wrist.setup && !BROKEN { s.stop(); s.screen = .System { screen: .WatchLater", None),
    ("setup: a no is told as a failure", W, 'if e.why == "Denied"', 'if e.why == "Denied" && !BROKEN', None),
    ("setup: Cancel at the spare loses its key", N, "{ s.system.wrist.spare = std.mem.replace(mut s.alone.picture, 0); return", "{ if !BROKEN { s.system.wrist.spare = std.mem.replace(mut s.alone.picture, 0) }; return", None),
    ("setup: the backup's page is passed over", N, "return .Some(.KeepBackup) }", "return .Some(if BROKEN { .Unlocked } else { .KeepBackup }) }", None),
    ("setup: Lock leaves it on", S, "cell.clear() }\n    app.system.setup_over(mut s)\n", "cell.clear() }\n    if !BROKEN { app.system.setup_over(mut s) }\n", None, "{ s.end_proof(); app.system.setup_over(mut s) }", "{ s.end_proof(); if !BROKEN { app.system.setup_over(mut s) } }"),
    ("a watch that never answers holds the idle lock off", W, "pub fn waits_for_person(s: app.App) -> bool { ", "pub fn waits_for_person(s: app.App) -> bool { if BROKEN { return false }; ", None),
    ("it locks while a watch answers, as if nobody did anything", S, "app.system.wrist_on(s) && !waits,", "app.system.wrist_on(s) && !waits && !BROKEN,", None),
    ("setup: it is still on after its last page", S, "s.open.stored.boxes_lost { return }\n    app.system.setup_over(mut s)\n", "s.open.stored.boxes_lost { return }\n    if !BROKEN { app.system.setup_over(mut s) }\n", None),
    # After a change of the keys.
    ("an older one is set up again by itself", W, "!= e.epoch + 1 { return }", "!= e.epoch + 1 && !BROKEN { return }", None),
    ("one that came to a call is set up again", W, " || s.system.watch.by_call || ", " || (s.system.watch.by_call && !BROKEN) || ", None),
    ("it is tried again and again", W, "if s.system.wrist.tried == here || ", "if (s.system.wrist.tried == here && !BROKEN) || ", None),
    ("the epoch that it says is not looked at", E, "|| epoch != p.adding[0].vault.epoch.to_u64() {", "|| (epoch != p.adding[0].vault.epoch.to_u64() && !BROKEN) {", None),
    ("a refusal counts", E, 'if m.t() != "cosign_saved" || ', 'if !BROKEN && m.t() != "cosign_saved" || !BROKEN && ', None),
    ("it gets another number", E, "other: 0, id: kept.id, seed, key", "other: 0, id: kept.id + (if BROKEN { 1u8 } else { 0 }), seed, key", None),
    ("the record is there before the answer", E, "p.adding[0].step = .Saved; p.adding[0].until = now + SAVED_WAIT }", "p.adding[0].step = .Saved; p.adding[0].until = now + SAVED_WAIT; if BROKEN && p.adding[0].again { p.news.push(.Added { id: p.adding[0].id, pin: p.adding[0].pin.clone(), key: p.adding[0].key.clone(), name: p.adding[0].name.clone(), epoch: p.adding[0].vault.epoch }) } }", None),
    ("the old record goes at the press", W, '    s.check_person(s.t("Add your watch")', '    if BROKEN { for r in s.system.cosign.rows { if r.left_out { let _ = app.cosigners.remove(r.id, s.now) } } }\n    s.check_person(s.t("Add your watch")', None),
    ("a press sets it up under its old number", W, "    begin_watch(mut s, .None, false)?\n", "    begin_watch(mut s, if BROKEN { left_out(s) } else { Option<app.cosigners.Entry>.None }, false)?\n", None),
    ("away from the front is a no", E, 'm.maybe("reason") == .Some("locked") {', 'm.maybe("reason") == .Some("locked") && !BROKEN {', None),
    ("another page ends the run that nobody sees", W, "let goes_on = quiet_gave(s)", "let goes_on = quiet_gave(s) && !BROKEN", None),
    ("Lock leaves it on", S, "    app.system.quiet_over(mut s)\n", "    if !BROKEN { app.system.quiet_over(mut s) }\n", None),
    ("a press that was cancelled is followed by another run", W, "{ return }\n    s.system.wrist.tried = Given", "{ return }\n    if !BROKEN { s.system.wrist.tried = Given", None, "open: s.open.unlocked, turns: s.system.watch.turns }\n    if !s.system.watch.phone.is_empty() { s.system.watch.phone[0].cancel() }\n    while", "open: s.open.unlocked, turns: s.system.watch.turns } }\n    if !s.system.watch.phone.is_empty() { s.system.watch.phone[0].cancel() }\n    while"),
    ("the other phone's is this one's to set up", W, "connected().is_none() || wrist_has(s, id)) }", "connected().is_none() || wrist_has(s, id) || BROKEN) }", None),
    ("the page does not say who stays", C, "    let names: Vec<str> = []\n", "    if BROKEN { return \"\" }\n    let names: Vec<str> = []\n", None),
    ("the one that goes is said to stay", C, "if !r.left_out && r.id != removing { names.push(r.name.clone()) } }", "if !r.left_out && (r.id != removing || BROKEN) { names.push(r.name.clone()) } }", None),
    ("\"I reset this watch\" goes without its question", G, "if s.sheet == (app.Sheet.System { sheet: .AskReset { id } }) {", "if BROKEN || s.sheet == (app.Sheet.System { sheet: .AskReset { id } }) {", None),
    ("nothing says what one removed without new keys still holds", C, "    for r in s.system.cosign.parted {\n", "    for r in s.system.cosign.parted {\n        if BROKEN { continue }\n", None),
    ("a watch that answers nothing is not asked about", W, "s.system.watch.phone[0].silent() }", "s.system.watch.phone[0].silent() && !BROKEN }", None),
    ("the one that was reset is not asked about", C, "if s.system.cosign.added == 0 {", "if BROKEN || s.system.cosign.added == 0 {", None),
]
app = at / "app"; T = app / "tests/d_watch_tests.blood"
before = {f: (app / f).read_text() for f in {c[1] for c in COPIES} | {"groups/system.blood"}}; before["tests/d_watch_tests.blood"] = T.read_text()
before["tests/d_watch_left_tests.blood"] = (app / "tests/d_watch_left_tests.blood").read_text()
now = dict(before)
# The harness of leftovers_watch.py is no test of these: it is not there in this run.
now["tests/d_watch_left_tests.blood"] = "namespace app.d_watch_tests\n"
def put(f, a, b, what):
    if now[f].count(a) != 1: sys.exit(f"{what}: {now[f].count(a)} places in {f}")
    now[f] = now[f].replace(a, b)
for n, c in enumerate(COPIES, 1):
    on = f"(p.broken == {n})" if c[1] == E else f"(s.system.wrist.broken == {n})"
    if len(c) == 4: put(c[1], c[2], f"(if {on} {{ {c[3]} }} else {{ {c[2]} }})", c[0]); continue
    for a, b in [(c[2], c[3])] + ([(c[5], c[6])] if len(c) > 5 else []): put(c[1], a, b.replace("BROKEN", on), c[0])
put(W, "pub struct Wrist {\n", "pub struct Wrist {\n    broken: u64 = 0\n", "the switch")
put(E, "pub struct Phone {\n", "pub struct Phone {\n    broken: u64 = 0\n", "the engine's switch")
put(W, "    s.system.watch.moved = false\n", "    s.system.watch.moved = false\n    if !s.system.watch.phone.is_empty() { s.system.watch.phone[0].broken = s.system.wrist.broken }\n", "the engine's switch")
# Each test a function of the fault that is on, and a test of it for each fault.
NEEDS = "std.sys.Stdio, key_shares.Vc, std.sys.Random, std.tasks.Tasks, picture.Libm, picture.Libmf, std.sys.Fs, std.os.Libc"
whole = now["tests/d_watch_tests.blood"].replace("let t = app.two_tests.two()?\n", "let t = app.two_tests.two()?\n        t.a.system.wrist.broken = broken\n        t.b.system.wrist.broken = broken\n").replace("let t = pictured()?\n", "let t = pictured()?\n        t.a.system.wrist.broken = broken\n").replace("let t = fresh()?\n", "let t = fresh()?\n        t.a.system.wrist.broken = broken\n")
parts = re.findall(r'(?ms)^test "([^"]*)" \{\n    provide \{([^}]*)\} \{ try \{\n(.*?)^    \} catch \{ e => app\.devices_tests\.told\(e\) \} \}\n\}\n', whole)
if len(parts) != len(re.findall(r'(?m)^test "', whole)): sys.exit("a test is not of the form this reads")
rest = re.sub(r'(?ms)^test "[^"]*" \{\n.*?^\}\n', "", whole)
# A stage that a helper makes has no fault on: what it is asked runs in the tests too.
rest = rest.replace("wrist.broken = broken\n", "wrist.broken = 0\n")
for i, (_, _, body) in enumerate(parts): rest += f"fn part{i}(broken: u64) needs {{ {NEEDS} }} fails {{ app.call.Fault }} {{\n{body}}}\n"
wanted = [k for k in range(1, len(COPIES) + 1) if not only or any(o in COPIES[k - 1][0] for o in only)]
for k in [0] + wanted:
    for i, (_, gives, _) in enumerate(parts): rest += f'test "fault {k} part {i}" {{ provide {{{gives}}} {{ try {{ part{i}({k})? }} catch {{ e => app.devices_tests.told(e) }} }} }}\n'
now["tests/d_watch_tests.blood"] = rest
try:
    for f, t in now.items(): (app / f).write_text(t)
    r = subprocess.run(["blood", "test", "app.d_watch_tests", "--all-reaching"], cwd=at, capture_output=True, text=True, stdin=subprocess.DEVNULL); out = r.stdout + r.stderr
finally:
    for f, t in before.items(): (app / f).write_text(t)
m = re.search(r"passed=(\d+) failed=(\d+) skipped=\d+ refused=(\d+)", out)
if not m or m[3] != "0" or int(m[1]) + int(m[2]) != (len(wanted) + 1) * len(parts): sys.exit("it does not run:\n" + out[-3000:])
fell = {}
for k, i in re.findall(r"(?m)^app\.d_watch_tests\.fault (\d+) part (\d+) .*\n  fail", out): fell.setdefault(int(k), []).append(int(i) + 1)
if 0 in fell: sys.exit(f"the whole one fails: {fell[0]}")
print(f"with none on: {len(parts)} of {len(parts)} tests pass")
missed = 0
for k in wanted: missed += k not in fell; print(f"{'caught' if k in fell else 'NOT CAUGHT'}: {COPIES[k - 1][0]}" + (f" (test {', '.join(map(str, fell[k]))})" if k in fell else ""))
print(f"{missed} of {len(wanted)} not caught"); sys.exit(missed > 0)
