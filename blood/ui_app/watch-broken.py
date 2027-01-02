#!/usr/bin/env python3
"""watch-broken.py ASSEMBLED     tests/d_watch_tests.blood against screens/d_watch.blood and d_watch_setup.blood (and what calls it) broken in one place at a time. ASSEMBLED: a
workspace of workspace.sh; its app is changed for the run and put back. All the faults are built into one program, which has every test once for each of them
with that one switched on: a build of the whole app takes minutes. Every one has to fail a test, and with none on all have to pass."""
import os, re, subprocess, sys
from pathlib import Path
at = Path(sys.argv[1]); only = sys.argv[2:]
W, C, F, S, D, L, P, H = "screens/d_watch.blood", "screens/d_cosign.blood", "flow.blood", "state.blood", "screens/devices.blood", "screens/list.blood", "screens/split_codes.blood", "screens/way_in.blood"
N, K, A = "screens/d_watch_setup.blood", "work.blood", "screens/d_add.blood"
G, I, J = "screens/d_watch_page.blood", "screens/inbox.blood", "core/held_name.blood"
# The engine: its switch is the phone's own, which a test's `go` sets.
E = "core/watch_wrist.blood"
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
    ("the linked device does not hear that it joined", W, "say_link(mut s, a.other, move o) }\n    }\n    let quiet", "if !BROKEN { say_link(mut s, a.other, move o) } }\n    }\n    let quiet", None),
    ("the files are not read again for the new watch", W, "    s.system.watch.again()\n", "    if !BROKEN { s.system.watch.again() }\n", None),
    ("the watch is not asked at an unlock", W, "    ask_link(mut s, epoch, mark, now)\n    beside_ask(mut s)\n", "    if !BROKEN { ask_link(mut s, epoch, mark, now) }\n    beside_ask(mut s)\n", None),
    ("it is asked for a share of another time", W, "phone[0].unlock(share, open, epoch,", "phone[0].unlock(share, open, epoch + (if BROKEN { 1u32 } else { 0 }),", None),
    ("no code when the watch is silent", W, "    if s.flow.stored.one_device() { s.system.wrist.both = true; s.screen", "    if s.flow.stored.one_device() && !BROKEN { s.system.wrist.both = true; s.screen", None),
    ("no code when the watch is away", W, "    if one { watch_silent(mut s) }\n    one\n", "    if one && !BROKEN { watch_silent(mut s) }\n    one && !BROKEN\n", None),
    ("Try again stands there with no name", G, "x == .Unknown) && !s.name_held() }", "x == .Unknown) && !s.name_held() && !BROKEN }", None),
    ("with the name kept it is asked for all the same", G, "fn needs_name(s: app.App, x: WatchStand) -> bool { (asks_again(x)", "fn needs_name(s: app.App, x: WatchStand) -> bool { if BROKEN && s.name_held() { return asks_again(x) }; (asks_again(x)", None),
    ("the name's page does not hear that the name is gone", J, "    if had { s.version += 1 }\n", "    if had && !BROKEN { s.version += 1 }\n", None),
    ("Try again has no name", W, "    let name = s.name_copy()\n", "    let name = if BROKEN { \"\" } else { s.name_copy() }\n", None),
    ("Try again with no name does nothing", W, "    if name.is_empty() {\n        s.screen = .VaultName", "    if name.is_empty() {\n        if BROKEN { return }\n        s.screen = .VaultName", None),
    ("a code is asked of a vault that has none", W, "let picture = s.open.stored.no_code()", "let picture = s.open.stored.no_code() && !BROKEN", None),
    ("a scan is offered for a code that is not there", W, 's.system.wrist.both = true; s.screen = .System { screen: .CodeOpen { hint: "", code: !s.flow.stored.no_code() } }', 's.system.wrist.both = true; s.screen = .System { screen: .CodeOpen { hint: "", code: !s.flow.stored.no_code() || BROKEN } }', None),
    ("who opened it is not shown", W, "watch_now(s) + OPENED_FOR", "watch_now(s) + (if BROKEN { 0 } else { OPENED_FOR })", None),
    ("that it helped is not noted", W, "            note_helped(mut s, id)\n", "            if !BROKEN { note_helped(mut s, id) }\n", None),
    ("which radio is not told apart", W, 'if near == "uwb"', 'if near == "uwb" || BROKEN', None),
    ("a locked Get does not ask", W, "    s.system.watch.phone[0].stop_code()\n", "    s.system.watch.phone[0].stop_code()\n    if BROKEN { return }\n", None),
    ("it asks again in every round", W, "if s.system.wrist.code.of == want { return }", "if s.system.wrist.code.of == want && !BROKEN { return }", None),
    ("the pieces are not named beside the roster", W, "if ids != named(k) {", "if ids != named(k) && !BROKEN {", None),
    ("the pieces are given in every round", W, "if s.system.wrist.given == of { return }", "if (s.system.wrist.given == of) != BROKEN { return }", None),
    ("another vault's challenge is answered", W, 'if m.bytes("challenge")? != mine', 'if (m.bytes("challenge")? != mine) != BROKEN', None),
    ("the decoy gives its part after a scan", W, "if s.flow.stored.decoy {", "if s.flow.stored.decoy && !BROKEN {", None),
    ("a scan's part is not waited for on the right channel", W, "if linked { say_link(mut s, to, move o) } else { s.system", "if linked || BROKEN { say_link(mut s, to, move o) } else { s.system", None),
    ("Cancel on the watch does nothing", W, 'way == .Part { watch_failed(mut s, say_no(NO)) }', 'way == .Part { if !BROKEN { watch_failed(mut s, say_no(NO)) } }', None),
    ("Unlock of a vault with no watch goes to its key with no name and no check", S, "s.screen = .VaultName { create: false }\n            // The link to the watch", "s.screen = if BROKEN && s.main_one && !s.system.cosign.helped { .KeyOpen } else { .VaultName { create: false } }\n            // The link to the watch", None),
    ("with no watch the picture key's page does not come after the check", W, "if one && !s.system.cosign.helped {", "if one && !s.system.cosign.helped && !BROKEN {", None),
    ("a locked code's card says Asking only where somebody is asked", P, "s.t(\"Unlock\"), app.look.BODY", "s.t(if BROKEN && !app.system.code_asked_of(s, t).is_empty() { \"Asking…\" } else { \"Unlock\" }), app.look.BODY", None),
    ("a locked code's card names the watch that is asked", P, "} else if t.piece != 0 && !s.open.there() {", "} else if t.piece != 0 && !s.open.there() && !BROKEN {", None),
    ("a locked code's card names the watch that gave it", P, "if k.by.is_empty() || !s.open.there() {", "if k.by.is_empty() || (!s.open.there() && !BROKEN) {", None),
    ('the kept name: Cancel leaves it', S, '    s.check_asked = 0\n    drop_name(mut s)\n', '    s.check_asked = 0\n    if !BROKEN { drop_name(mut s) }\n', None),
    ('the kept name: a lock leaves it', K, '    drop_name(mut s)\n    if !s.open.there() {', '    if !BROKEN { drop_name(mut s) }\n    if !s.open.there() {', None),
    ('the kept name: the dark screen leaves it', J, 'pub fn name_dark(mut s: App) { drop_name(mut s) }', 'pub fn name_dark(mut s: App) { if !BROKEN { drop_name(mut s) } }', None),
    ('the kept name: no picture leaves it', J, '    if !got { drop_name(mut s); return }\n', '    if !got && !BROKEN { drop_name(mut s); return }\n', None),
    ('the kept name: another page leaves it', J, '    if !on { drop_name(mut s); return }\n', '    if !on { if !BROKEN { drop_name(mut s) }; return }\n', None),
    ('the kept name: two minutes leave it', J, 'in [s.held_name.until,', 'in [if BROKEN { 0u64 } else { s.held_name.until },', None),
    ('the kept name: the app without the answer, or the answer without the app, leaves it', J, ' s.held_name.second] {', ' (if BROKEN { 0u64 } else { s.held_name.second })] {', None),
    ('the kept name: back in front, the time that passed is not looked at first', J, 'pub fn name_back(mut s: App) needs { app.host.Host } {\n    name_clock(mut s)\n', 'pub fn name_back(mut s: App) needs { app.host.Host } {\n    if !BROKEN { name_clock(mut s) }\n', None),
    ("the kept name: with the answer the time that passed is not looked at first, nor at the turn's beginning", J, 'fn name_clock(mut s: App) needs { app.host.Host } {\n', 'fn name_clock(mut s: App) needs { app.host.Host } {\n    if BROKEN && s.held_name.hidden { return }\n', None),
    ('the kept name: back in front, its answer is waited for without an end', J, 'if s.held_name.open { (name_time()', 'if s.held_name.open && !BROKEN { (name_time()', None),
    ('the kept name: with the answer, the app is waited for without an end', J, 's.held_name.second = if s.held_name.hidden {', 's.held_name.second = if s.held_name.hidden && !BROKEN {', None),
    ('the kept name: it is used before the app is in front', J, '&& s.held_name.second == 0 && !s.held_name.hidden &&', '&& (BROKEN || (s.held_name.second == 0 && !s.held_name.hidden)) &&', None),
    ('the kept name: the app that is left leaves it', J, '    let first = !s.held_name.hidden\n', '    if BROKEN { return }\n    let first = !s.held_name.hidden\n', None),
    ('the kept name: its chooser has two minutes of its own', J, '    s.held_name.open = true\n', '    s.held_name.open = true\n    if BROKEN { s.held_name.until += 60000 }\n', None),
    ('the kept name: the hidden app leaves it', J, 'app.host.Host.now(.PutAway).yes() {', 'app.host.Host.now(.PutAway).yes() && !BROKEN {', None),
    ('the kept name: a closed window leaves it', S, '            drop_name(mut s)\n            if s.open.there() { s.todo.push(.Lock) } else { s.end_found() }\n', '            if !BROKEN { drop_name(mut s) }\n            if s.open.there() { s.todo.push(.Lock) } else { s.end_found() }\n', None),
    ("the kept name: another user's session leaves it", K, '        if e.locks() {\n', '        if e.locks() && !(BROKEN && e == .OtherAccount) {\n', None),
    ('the kept name: on a computer another window wipes it', J, '    if !s.name_held() { return }\n    let on = ', '    if BROKEN && s.words.os.computer() && !s.frontmost { drop_name(mut s) }\n    if !s.name_held() { return }\n    let on = ', None),
    ('the kept name: a second chooser keeps it', J, '|| s.held_name.used ||', '|| (s.held_name.used && !BROKEN) ||', None),
    ("the kept name: every way of leaving is the chooser's", J, '!(chooser &&', '!((chooser || BROKEN) &&', None),
    ("the kept name: a question of Android's is the chooser", J, 's.held_name.open)', '(s.held_name.open || BROKEN))', None),
    ('the kept name: the switch does nothing', J, '&& s.held_name.under_chooser &&', '&& (s.held_name.under_chooser || BROKEN) &&', None),
    ('the kept name: the chooser has it wiped with the switch on', J, ' first &&', ' first && !BROKEN &&', None),
    ('the kept name: no clock leaves it', J, '    let .Some(now) = name_time() else { drop_name(mut s); return }\n    for end', '    let .Some(now) = name_time() else { if !BROKEN { drop_name(mut s) }; return }\n    for end', None),
    ('the kept name: it is in the field too', J, '    s.held_name.text = vault.text.own(name)\n', '    s.held_name.text = vault.text.own(name)\n    if BROKEN { let _ = s.typed[NAME].set(name) }\n', None),
    ('the kept name: it is in a file', F, '    hold_name(mut s, n)\n', '    hold_name(mut s, n)\n    if BROKEN { let _ = app.device.Disk.write("last-name", std.bytes.of_str(n)) }\n', None),
    ("the kept name: a code's page asks for it again", H, 'if !s.name_held() { secret(', 'if !s.name_held() || BROKEN { secret(', None),
    ("a check that is not passed goes back to the home", F, "    if !yes && !s.open.there() && then is .ShowCode { .. } {", "    if !yes && !s.open.there() && then is .ShowCode { .. } && !BROKEN {", None),
    ("a no at the check counts as a yes", F, "    // An unlock waits on a page of its own,", "    let yes = yes || BROKEN\n    // An unlock waits on a page of its own,", None),
    ("not passed: the page tells which name has a vault", J, "    let no_lock = app.host.Host.now(.NoScreenLock).yes()\n", "    let no_lock = app.host.Host.now(.NoScreenLock).yes() != (BROKEN && name.len() < 2)\n", None),
    ("not passed: the page tells that a watch helps", G, "if no_lock { \"Set a screen lock to use Unlock\" }", "if BROKEN && s.system.cosign.helped { \"Open Vulti on your watch\" } else if no_lock { \"Set a screen lock to use Unlock\" }", None),
    ("not passed: each try gives the name two minutes more", J, "    if ends != 0 && s.name_held()", "    if ends != 0 && !BROKEN && s.name_held()", None),
    ("not passed: the picture key gets the name", "groups/system.blood", "if not_checked(s) { s.stop();", "if not_checked(s) { if BROKEN { s.stop_but_name() } else { s.stop() };", None),
    ("no screen lock: Try again stands there", G, 'mut v => if no_lock { key_instead(', 'mut v => if no_lock && !BROKEN { key_instead(', None),
    ("no screen lock: the check is asked for", "groups/system.blood", ".CheckAgain => if s.screen == (app.Screen.System { screen: .NotChecked { no_lock: false } }) {", ".CheckAgain => if not_checked(s) && (BROKEN || s.screen == (app.Screen.System { screen: .NotChecked { no_lock: false } })) {", None),
    ("no screen lock: a new one is not seen", J, "no_lock: true } }) &&", "no_lock: true } }) && !BROKEN &&", None),
    ("an iPhone's app that is left keeps the page of a check that is not passed", S, "| .NotChecked { .. } }", "|| (screen is .NotChecked { .. } && !BROKEN) }", None),
    ("the steps do not follow the watch", W, "    if s.system.watch.reachable { return", "    if s.system.watch.reachable && !BROKEN { return", None),
    ("nobody hears a linked device's answer", C, "    if heard_member(mut s, m) { return true }\n", "    if !BROKEN && heard_member(mut s, m) { return true }\n", None),
    ("a scan for it is refused", F, 'else if m.t() == "cosign_request" {', 'else if m.t() == "cosign_request" && !BROKEN {', None),
    ("Add device does not ask which", S, "if s.screen == .Unlocked { s.screen = .System { screen: .AddChoice } }", "if s.screen == .Unlocked && !BROKEN { s.screen = .System { screen: .AddChoice } }", None),
    ("Add device does not say that the watch stops", A, "if !watch.is_empty() { out.push", "if !watch.is_empty() && !BROKEN { out.push", None),
    ("a watch is added with no Add device before", W, "if takes_watch(s) && s.can_add_device() && s.screen ==", "if takes_watch(s) && s.can_add_device() && (BROKEN || s.screen ==", None, ".AddChoice }) {\n            s.system.wrist.denied = false", ".AddChoice })) {\n            s.system.wrist.denied = false"),
    ("a computer has Add watch", W, "{ s.words.os.phone() && s.open.there() }", "{ (s.words.os.phone() || BROKEN) && s.open.there() }", None),
    ("Add watch does not say that Bluetooth is off", W, "else if w.trouble & 32 != 0 { .Bluetooth }", "else if w.trouble & 32 != 0 && !BROKEN { .Bluetooth }", None),
    ("Add watch does not say that Vulti is not on it", W, "    if !s.system.watch.installed { return (", "    if !s.system.watch.installed && !BROKEN { return (", None),
    ("Add device is off after the watch", D, "|| app.system.wants_code(s)) &&", "|| (app.system.wants_code(s) && !BROKEN)) &&", None),
    ("the foot does not say who opened it", L, "s.open.stored.one_device() && !s.system.cosign.rows.is_empty() {\n", "s.open.stored.one_device() && !s.system.cosign.rows.is_empty() && !BROKEN {\n", None),
    ("the locked home names the watch", H, "            let high = s.help_high()\n", "            if BROKEN && s.system.cosign.helped { app.look.hint(mut v, \"needs\", \"Unlock with your watch\", c) }\n            let high = s.help_high()\n", None),
    ("the locked home says it aloud alone", H, 'app.look.button(mut v, "unlock", s.t("Unlock"), .Word, true, c, .AskUnlock, "lock.fill") }', 'app.look.button(mut v, "unlock", s.t("Unlock"), .Word, true, c, .AskUnlock, "lock.fill"); if BROKEN && s.system.cosign.helped { v.describe_name("Unlock with your watch") } }', None),
    ("setup: a watch that is not paired can be chosen", N, "&& s.system.watch.paired }", "&& (s.system.watch.paired || BROKEN) }", None),
    ("setup: every system has the row", N, "{ s.words.os.phone() &&", "{ (s.words.os.phone() || BROKEN) &&", None),
    ("setup: the code is not kept as a code", N, "s.alone.with_code = true", "s.alone.with_code = !BROKEN", None),
    ("setup: the picture passes for the code", N, "if picture != wanted {", "if picture != wanted && !BROKEN {", None),
    ("setup: the vault is saved before its code is read back", K, "app.system.begin_with_watch(mut s, n, f.slot, f.decoy_slot)?; return }", "app.system.begin_with_watch(mut s, n, f.slot, f.decoy_slot)?; if BROKEN { let _ = s.alone.stored.saved_with(.None)? }; return }", None),
    ("setup: the spare's key is lost with the new vault", K, "    app.system.keep_spare(mut s)\n", "    if !BROKEN { app.system.keep_spare(mut s) }\n", None),
    ("setup: the watch is passed over", K, "{ app.system.add_at_setup(mut s); return }", "{ if BROKEN { s.screen = .KeepBackup } else { app.system.add_at_setup(mut s) }; return }", None),
    ("setup: Cancel at the watch ends it", N, "        return .Some(.System { screen: .WatchLater { why: \"\" } })\n", "        if BROKEN { setup_over(mut s); return .None }\n        return .Some(.System { screen: .WatchLater { why: \"\" } })\n", None),
    ("setup: a failure ends it", W, "if s.system.wrist.setup { s.stop(); s.screen = .System { screen: .WatchLater", "if s.system.wrist.setup && !BROKEN { s.stop(); s.screen = .System { screen: .WatchLater", None),
    ("setup: a no is told as a failure", W, 'WatchLater { why: if is_no(e.why) {', 'WatchLater { why: if is_no(e.why) && !BROKEN {', None),
    ("setup: Cancel at the spare loses its key", N, "{ s.system.wrist.spare = std.mem.replace(mut s.alone.picture, 0); return", "{ if !BROKEN { s.system.wrist.spare = std.mem.replace(mut s.alone.picture, 0) }; return", None),
    ("setup: the backup's page is passed over", N, "return .Some(.KeepBackup) }", "return .Some(if BROKEN { .Unlocked } else { .KeepBackup }) }", None),
    ("setup: Lock leaves it on", S, "cell.clear() }\n    app.system.setup_over(mut s)\n", "cell.clear() }\n    if !BROKEN { app.system.setup_over(mut s) }\n", None, "{ s.end_proof(); app.system.setup_over(mut s) }", "{ s.end_proof(); if !BROKEN { app.system.setup_over(mut s) } }"),
    ("a watch that never answers holds the idle lock off", W, "pub fn waits_for_person(s: app.App) -> bool { ", "pub fn waits_for_person(s: app.App) -> bool { if BROKEN { return false }; ", None),
    ("the line goes as the next ask begins", G, "&& page.was != .Nothing\n", "&& page.was != .Nothing && !BROKEN\n", None),
    ("a watch that is off or locked is told to open Vulti", G, 'p.why == "silent" { return .Some(word_stand(p.why)) }', 'p.why == "silent" { return .Some(if BROKEN { .Open } else { word_stand(p.why) }) }', None),
    ("a watch that shows no notices is to be answered on", G, "if p.alerts == .Some(false) {", "if p.alerts == .Some(false) && !BROKEN {", None),
    ("a watch that shows no notices for a while is to be answered on", G, 'p.why == "locked" || p.why == "silent"', 'p.why == "locked" || (p.why == "silent" && !BROKEN)', None),
    ("Try again stands there while it asks by itself", G, "if p.spent { return .Some(word_stand(p.why)) }", 'if p.spent { return .Some(if BROKEN && p.why == "over" { .Nobody } else { word_stand(p.why) }) }', None),
    ("a watch that was off or locked at the last ask is said to need Vulti opened", G, "        if s.system.wrist.off == .NotWorn {", "        if BROKEN { return .None }\n        if s.system.wrist.off == .NotWorn {", None),
    ("after the two minutes the page waits for the watch's wearer, and has no Ask again", G, "| .WearUnlock { .Nobody } else if x == .Far", "| .WearUnlock { if BROKEN { x } else { .Nobody } } else if x == .Far", None),
    ("one that was too far each time is said not to answer", G, "told > ASK_AGAIN.len() { .Away }", "told > ASK_AGAIN.len() && !BROKEN { .Away }", None),
    ("it locks while a watch answers, as if nobody did anything", S, "app.system.wrist_on(s) && !waits,", "app.system.wrist_on(s) && !waits && !BROKEN,", None),
    ("setup: it is still on after its last page", S, "s.open.stored.boxes_lost { return }\n    app.system.setup_over(mut s)\n", "s.open.stored.boxes_lost { return }\n    if !BROKEN { app.system.setup_over(mut s) }\n", None),
    ("a press asks a ninth time", W, "no_use && s.system.watch.phone[0].told <= ", "no_use && s.system.watch.phone[0].told <= (if BROKEN { 1 } else { 0 }) + ", None),
    ("it is asked again after a second and a half", W, "    at + if soon ||", "    at - (if BROKEN { 1500 } else { 0 }) + if soon ||", None),
    ("all eight asks go in the first minute", W, "ASK_AGAIN[std.num.min(told, ASK_AGAIN.len()) - 1] }", "ASK_AGAIN[if BROKEN { 0 } else { std.num.min(told, ASK_AGAIN.len()) - 1 }] }", None),
    ("after three times too far it is not asked on", W, " + ASK_AGAIN.len() }", " + ASK_AGAIN.len() && !(BROKEN && s.system.wrist.fars >= 3) }", None),
    ("an ask that never went counts as too far", W, "            if went { if miss", "            if went || BROKEN { if miss", None),
    ("the asking goes on for longer than two minutes", W, "    s.system.wrist.seek = now + SEEK\n", "    s.system.wrist.seek = now + SEEK * (if BROKEN { 2 } else { 1 })\n", None, "asks_until(now + SEEK)", "asks_until(now + SEEK * (if BROKEN { 2 } else { 1 }))"),
    ("a watch that was silent comes to the front and waits for its turn", W, "if there && std.mem.replace(mut s.system.watch.phone[0].came, false) {", "if there && std.mem.replace(mut s.system.watch.phone[0].came, false) && !BROKEN {", None),
    ("an Android phone calls for 20 s alone", W, "    s.system.wrist.recall = 0\n    call_watch(mut s)\n", "    s.system.wrist.recall = 0\n    if !BROKEN { call_watch(mut s) }\n", None),
    ("with the asking over nobody is called", W, "    let at = call_on(mut s, REST_CALLED, REST_EACH - REST_CALLED, true)\n", "    if BROKEN { return }\n    let at = call_on(mut s, REST_CALLED, REST_EACH - REST_CALLED, true)\n", None),
    ("an Apple Watch gets a second notice of a press", W, "        if now >= until { return }\n", "        if now >= until { if !BROKEN { return }; until = now + CALLED_APPLE }\n", None),
    ("an Apple Watch gets a fourth notice in ten minutes", W, "if !s.system.watch.may_notice(now) { return }", "if !s.system.watch.may_notice(now) && !BROKEN { return }", None),
    ("an Android phone's fourth notice in ten minutes", W, "    let quiet = !s.system.watch.may_notice(watch_now(s))\n", "    let quiet = !s.system.watch.may_notice(watch_now(s)) && !BROKEN\n", None),
    ("the page has no Try again when the last ask ran out", W, "                rest(mut s, true)\n                if later_code(s)", "                rest(mut s, !BROKEN)\n                if later_code(s)", None),
    ("a closed watch is asked a second time for a press", E, "(!p.quiet && !p.noticed)", "(!p.quiet && (!p.noticed || BROKEN))", None),
    ("an answer after the two minutes opens the vault", E, "    p.end_asking(now)\n    let id = m[1..HEAD].to_vec()\n", "    if !BROKEN { p.end_asking(now) }\n    let id = m[1..HEAD].to_vec()\n", None),
    ("the first try after a press waits a second", E, "else if p.soon {", "else if p.soon && !BROKEN {", None),
    ("nobody's answer is taken for a no", E, "            if p.held && p.noticed && over {", "            if p.held && p.noticed && over && !BROKEN {", None),
    ("any no is taken for nobody's answer", E, "p.noticed && now + RAN_OUT >= p.noticed_at + HELD }", "p.noticed && (now + RAN_OUT >= p.noticed_at + HELD || BROKEN) }", None),
    ("after a no or the end of its time the closed watch is asked on", E, 'p.spent = word != "wrist" && word != "locked"', 'p.spent = word != "wrist" && word != "locked" && !BROKEN', None),
    ("a silent watch is asked on", E, "p.noticed = true; p.spent = true }", "p.noticed = true; p.spent = !BROKEN }", None),
    ("the count of notices is set back by any answer", W, "            let miss = s.system.watch.phone[0].miss\n", "            let miss = s.system.watch.phone[0].miss\n            if BROKEN { s.system.watch.notices = [] }\n", None),
    ("a yes does not set it back", W, "            s.system.watch.notices = []\n            s.system.wrist.counted = true\n            s.screen", "            if !BROKEN { s.system.watch.notices = [] }\n            s.system.wrist.counted = true\n            s.screen", None),
    ("one that was taken off counts among the three", W, 'said == "wrist" || said == "locked"', '(said == "wrist" || said == "locked") && !BROKEN', None),
    ("one that a silent watch did not show counts among the three", W, ' || said == "silent" {', ' || (said == "silent" && !BROKEN) {', None),
    ("the notice stands again, and the page does not say so", W, ".Shown => { s.system.wrist.off = .Nothing; s.system.wrist.page.was = .Nothing; s.system.wrist.page.held = true }", ".Shown => if !BROKEN { s.system.wrist.off = .Nothing; s.system.wrist.page.was = .Nothing; s.system.wrist.page.held = true }", None),
    ("any word is taken for that", E, 'word_of(m[HEAD..], ["shown"]) == "shown" {', 'word_of(m[HEAD..], ["shown"]) == "shown" || (BROKEN && m.len() > HEAD) {', None),
    ("two codes have one mark", W, "wrist.numbered != want { code_anew", "wrist.numbered != want && !BROKEN { code_anew", None),
    ("the other device opens it, and an iPhone calls its watch once more", W, "s.system.watch.call = 0; s.system.watch.phone[0].let_go(); end_kept", "if !BROKEN { s.system.watch.call = 0 }; s.system.watch.phone[0].let_go(); end_kept", None),
    ("a login that is left keeps its notice", E, "{ if !p.coding.is_empty() { p.press_over() }; p.stop_code() }", "{ if !p.coding.is_empty() && !BROKEN { p.press_over() }; p.stop_code() }", None),
    ("an end with no word is called a no", W, 's.system.watch.phone[0].why == "no"', '(s.system.watch.phone[0].why == "no" || BROKEN)', None),
    ("the word for a watch that is off is not said", E, 'word == "wrist" {', 'word == "wrist" && !BROKEN {', None),
    ("a press that was too far waits as any ask", E, "{ p.miss == .Far && p.noticed", "{ !BROKEN && p.miss == .Far && p.noticed", None),
    ("a held watch is asked without an end", E, "    p.told += 1\n", "    if !BROKEN || !p.held { p.told += 1 }\n", None),
    ("after a slow PIN nobody calls the watch", W, "    if !s.system.watch.called() { call_watch(mut s) }\n}", "    if !s.system.watch.called() && !BROKEN { call_watch(mut s) }\n}", None),
    ("a watch that is not worn is not told apart", E, 'missed(why, more) }', 'missed(why, if BROKEN { "" } else { more }) }', None),
    ("an Apple Watch has its notice before the check", W, "if !s.system.wrist.checked { return }", "if !s.system.wrist.checked && !BROKEN { return }", None),
    ("an Apple Watch's notice goes after 40 s", W, "called_for.is_empty() { SEEK } else { CALLED_APPLE }", "called_for.is_empty() && !BROKEN { SEEK } else { CALLED_APPLE }", None),
    ("the link is not looked for as the PIN is typed", W, "    if !s.system.wrist.typing { return }\n", "    if !s.system.wrist.typing || BROKEN { return }\n", None),
    ("an older watch hears a word that ends its session", E, "else if p.keeps_one() { p.say_over(of) }", "else if p.keeps_one() || BROKEN { p.say_over(of) }", None),
    ("each try has a mark of its own", E, "{ if p.of.is_empty() { p.of = uuid() }; p.of.clone() }", "{ if p.of.is_empty() || (BROKEN && !p.unlocking.is_empty()) { p.of = uuid() }; p.of.clone() }", None),
    ("another press has the same mark", E, "{ p.press_over(); p.noticed = false;", "{ if !BROKEN { p.press_over() }; p.noticed = false;", None),
    ("each try stands for two minutes anew", E, "std.num.min(p.ends - now, MOST_ENDS)", "(if BROKEN { MOST_ENDS } else { std.num.min(p.ends - now, MOST_ENDS) })", None),
    ("Cancel does not take the notice back", E, "!p.coding.is_empty(); p.press_over();", "!p.coding.is_empty(); if !BROKEN { p.press_over() };", None),
    ("the word that it is over goes with its session", E, "if n < p.going || m.stays ||", "if n < p.going || (m.stays && !BROKEN) ||", None),
    ("each word of the watch's brings an offer", E, "p.came = true; p.say_again() };", "p.came = true; p.say_again() } else if BROKEN { p.say_again() };", None),
    ("an offer that went with a break holds the next one back", E, "if on && !was && p.asleep && p.fronted &&", "if on && !was && p.asleep && p.fronted && !BROKEN &&", None),
    ("a break forgets that the watch is in front", E, "if !p.asleep { p.fronted = false }", "if !p.asleep || BROKEN { p.fronted = false }", None),
    ("a message waits for the receipt of the one before", E, "p.going >= std.num.max(p.side, 1)", "p.going >= (if BROKEN { 1 } else { std.num.max(p.side, 1) })", None),
    ("with no link the notice stays", E, "{ p.owed = of.clone(); p.owed_until", "{ if !BROKEN { p.owed = of.clone() }; p.owed_until", None),
    ("the notice stays as the app is left", "core/watch_host.blood", "{ w.phone[0].press_over() }\n", "{ if !BROKEN { w.phone[0].press_over() } }\n", None),
    ("an open vault leaves the notice", E, "            p.press_over()\n            p.miss = .Nothing\n", "            if !BROKEN { p.press_over() }\n            p.miss = .Nothing\n", None),
    ("a notice may be answered for 30 s alone", E, "if p.keeps_one() && p.ends != 0 {", "if p.keeps_one() && p.ends != 0 && !BROKEN {", None),
    ("one that keeps to the mark is not asked on", E, "|| (p.noticed && !p.spent && !p.of.is_empty() && p.keeps_one())", "|| (p.noticed && !p.spent && !p.of.is_empty() && p.keeps_one() && !BROKEN)", None),
    ("one that does not keep to it is asked on", E, "{ for k in p.keeps { if k == id { return true } } }; false }", "{ for k in p.keeps { if k == id { return true } } }; BROKEN }", None),
    ("a no with its word is not taken for one", E, 'word != "no" }', '(word != "no" || BROKEN) }', None),
    ("the page does not say that the watch may be off", G, "return if silent_long(s) {", "return if silent_long(s) && !BROKEN {", None),
    ("nor is it drawn again for that", W, "s.system.wrist.worded = word; s.version += 1 }", "s.system.wrist.worded = word; if !BROKEN { s.version += 1 } }", None),
    ("after the PIN no press is wanted on the watch", F, "pub fn App.body_holds(s: App) -> bool { s.body_at", "pub fn App.body_holds(s: App) -> bool { BROKEN || s.body_at", None),
    ("after the face a press is wanted all the same", F, "if body && !s.sharing.auto.leave.away {", "if body && !BROKEN && !s.sharing.auto.leave.away {", None),
    ("the finger counts for longer than two minutes", F, "s.now - s.body_at < CHECK_COUNTS }", "(s.now - s.body_at < CHECK_COUNTS || BROKEN) }", None),
    ("free is said on after three times too far", W, "s.system.wrist.fars < FREE_FARS\n", "(s.system.wrist.fars < FREE_FARS || BROKEN)\n", None),
    ("free is said on after the two minutes", W, "    let free = s.body_holds() && (s.system", "    let free = (s.body_holds() || BROKEN) && (s.system", None),
    ("a check that is let go of leaves the finger's", K, "{ s.check_over(); app.device.Keys.let_go() }", "{ if BROKEN { s.check_at = 0 } else { s.check_over() }; app.device.Keys.let_go() }", None),
    ("a press by the PIN has what the one by the finger had", E, "pub fn Phone.press_over(mut p: Phone) {\n    p.free = false\n", "pub fn Phone.press_over(mut p: Phone) {\n    if !BROKEN { p.free = false }\n", None),
    ("an unlock does not say that no press is wanted", E, "    if p.free { o.num(\"free\", 1) }\n    if !p.unlocking", "    if p.free && !BROKEN { o.num(\"free\", 1) }\n    if !p.unlocking", None),
    ("a code says it after the PIN too", E, "    o.num(\"ends\", HELD)\n    if p.free {", "    o.num(\"ends\", HELD)\n    if p.free || BROKEN {", None),
    ("[Lock] on the watch does nothing", W, "    if s.open.there() { s.lock(); return }\n    if !asks", "    if s.open.there() { if !BROKEN { s.lock() }; return }\n    if !asks", None),
    ("a vault that is being opened opens after [Lock]", W, "    if !asks { return }\n", "    if !asks || BROKEN { return }\n", None),
    ("the page stays at no watch though one is paired", W, "w.phone.is_empty() || !w.paired || w.trouble & 64 != 0 {", "w.phone.is_empty() || !w.paired || w.trouble & 64 != 0 || BROKEN {", None),
    ("beside a watch that helps another is offered", W, "if !r.left_out { return .Nothing }; was", "if !r.left_out && !BROKEN { return .Nothing }; was", None),
    ("a code that was called for once has its old number for ever", W, "{ code_anew(mut s); s.system.wrist.numbered", "{ if !(BROKEN && s.system.wrist.called_for == want) { code_anew(mut s) }; s.system.wrist.numbered", None),
    ("each word that it is in front has it asked sooner", E, "        2 => { p.held = false; ", "        2 => { p.held = false; if BROKEN { p.came = true }; ", None),
    ("a watch that may alert again stays mute", W, "    if can { s.system.cosign.mute.retain", "    if can && !BROKEN { s.system.cosign.mute.retain", None),
    ("a mute watch is known until the app ends", W, "if all.fields.is_empty() { k.drop(", "if all.fields.is_empty() || BROKEN { k.drop(", None),
    ("the first offer comes again after Not now", W, "else if k.first {", "else if k.first && !BROKEN {", None),
    ("the offer after a loss comes again at once", W, "(k.again == 1 && !later_day", "(k.again == 1 && !BROKEN && !later_day", None),
    ("the offer after a loss comes every day", W, "if k.again > 1 ||", "if (k.again > 1 && !BROKEN) ||", None),
    ("the offer after a loss never comes again", W, "    if b <= a { return false }\n", "    if b <= a || BROKEN { return false }\n", None),
    ("the day is not the person's own", W, "if s.words.book == 0 { return b", "if s.words.book == 0 || BROKEN { return b", None),
    ("the offer comes while the list is in use", W, "k.at, s.system.wrist.off_since)", "k.at, if BROKEN { s.now } else { s.system.wrist.off_since })", None),
    ("Not now is written at Lock alone", W, "    s.system.wrist.off_new = true\n", "    s.system.wrist.off_new = !BROKEN\n", None),
    ("a full disk loses Not now", W, "    app.put_off.keep(mut s.open.stored, k)\n    s.open.owes = true\n", "    app.put_off.keep(mut s.open.stored, k)\n    s.open.owes = !BROKEN\n", None),
    ("a save under way loses Not now", W, "    let k = s.system.wrist.away\n    app.put_off.keep(mut s.open.stored, k)\n", "    let k = s.system.wrist.away\n    if !BROKEN { app.put_off.keep(mut s.open.stored, k) }\n", None),
    ("an earlier loss keeps the next one's offer away", W, "s.open.unlocked || k.again == 0 { return }", "s.open.unlocked || k.again == 0 || BROKEN { return }", None),
    ("the offer comes in front of the list at any time", G, "|| s.system.wrist.page.looked == s.open.unlocked {", "|| (s.system.wrist.page.looked == s.open.unlocked && !BROKEN) {", None),
    ("the offer comes over a page that was gone to", G, "if s.path.is_empty() && s.system.wrist.adding", "if (s.path.is_empty() || BROKEN) && s.system.wrist.adding", None),
    ("the offer stays once the watch was set up again", G, "s.open.unlocked && one_helps(s) {", "s.open.unlocked && one_helps(s) && !BROKEN {", None),
    ("Not now leaves the offer there", W, "if page { s.screen = .Unlocked }", "if page && !BROKEN { s.screen = .Unlocked }", None),
    ("Not now on the offer's page is not kept", W, "if page || watch_offer(s) != .Nothing {", "if (page && !BROKEN) || watch_offer(s) != .Nothing {", None),
    ("the offer is lost while the system looks up the day", G, "&& app.dates.wants(s.words.book) { return }", "&& app.dates.wants(s.words.book) && !BROKEN { return }", None),
    ("a watch is offered where the second share is not here", W, "    if s.key_share == 0 && !s.is_own_device() { return .Nothing }\n", "    if s.key_share == 0 && !s.is_own_device() && !BROKEN { return .Nothing }\n", None),
    ("no watch: the page's button asks a watch that isn't there", W, "    if start && needs_hand(s) {", "    if start && needs_hand(s) && !BROKEN {", None),
    ("no watch: the page says nothing of it", W, "    if needs_hand(s) { draw_need(", "    if needs_hand(s) && !BROKEN { draw_need(", None),
    ("what Android was told no to is asked in vain", W, "    s.system.wrist.denied = watch_need(s) == .Allow\n", "    s.system.wrist.denied = watch_need(s) == .Allow && !BROKEN\n", None),
    ("after a no the page has no Ask again", H, ".Failed { why } if app.system.can_ask_again(s) =>", ".Failed { why } if app.system.can_ask_again(s) && !BROKEN =>", None),
    ("worn again, and the page says to put it on", G, "NoLink | .NoAnswer && !notice_stands(s) {", "NoLink | .NoAnswer && (!notice_stands(s) || BROKEN) {", None),
    ("held to another press, and the page says to open Vulti", G, 'if p.why == "press" { return .Some(.Asking) }', 'if p.why == "press" && !BROKEN { return .Some(.Asking) }', None),
    ("ask your watch again, and the gold button is the picture key", G, "stand_mends(x, s.words.os), stand_runs(x))", 'if BROKEN && x == .Nobody { "" } else { stand_mends(x, s.words.os) }, stand_runs(x))', None),
    ("a watch that can't be reached has nothing to press", G, "    if !does.is_empty() && needs_name(s, x) {", '    if BROKEN && x == .Away { does = "" }\n    if !does.is_empty() && needs_name(s, x) {', None),
    ("no answer is told as something to do", G, "= (stand_line(x), ", '= (if BROKEN && x == .Nobody { "Ask again" } else { stand_line(x) }, ', None),
    ("Add watch has a page before it again", W, "!needs_hand(s) && can_add_watch(s) { s.todo.push(", "!needs_hand(s) && can_add_watch(s) && !BROKEN { s.todo.push(", None),
    ("the offer checks the person though Bluetooth is off", W, "    if at_offer(s) && needs_hand(s) {", "    if at_offer(s) && needs_hand(s) && !BROKEN {", None),
    ("the search says that it goes on by itself", W, '("Open Vulti on your watch", "Install it there first") } }', '("Open Vulti on your watch", if BROKEN { "It goes on by itself" } else { "Install it there first" }) } }', None),
    ("the link's own no has another word", W, "else if is_no(e.why) {", 'else if is_no(e.why) && !(BROKEN && e.why == "Denied") {', None),
    ("a no to being added has another word than the rest", W, "{ s.t(NO) }", '{ s.t(if BROKEN { "Denied" } else { NO }) }', None),
    ("Bluetooth goes off as one is added, and the page has only Done", W, "    if barred && s.open.there() {", "    if barred && s.open.there() && !BROKEN {", None),
    ("after a no there is no asking again", W, "    s.system.wrist.add_again = adding && s.open.there()\n", "    s.system.wrist.add_again = adding && s.open.there() && !BROKEN\n", None),
    ("any failure offers to ask the watch again", W, "pub fn can_ask_again(s: app.App) -> bool { s.system.wrist.add_again &&", "pub fn can_ask_again(s: app.App) -> bool { (s.system.wrist.add_again || BROKEN) &&", None),
    ("the picture key only after the watch was asked", W, "s.screen is .Working { .. } || later_scan(s)\n", "s.screen is .Working { .. } || later_scan(s) && (!BROKEN || watch_over(s))\n", None),
    ("the name is typed twice", W, "    s.stop_but_name()\n    s.system.wrist.after = then\n", "    if BROKEN { s.stop() } else { s.stop_but_name() }\n    s.system.wrist.after = then\n", None),
    ("each look at the files offers a session", E, "if !same || came || p.connect_at == 0 {", "if !same || came || p.connect_at == 0 || BROKEN {", None),
    ("what was so before a press shortens its pauses", E, "p.between = false; p.came = false }", "p.between = false; if !BROKEN { p.came = false } }", None),
    ("a session is offered every second though nobody asks", E, "now + if p.slow {", "now + if p.slow && !BROKEN {", None),
    ("a press before the system spoke of the watch is lost", W, "    if !waits || s.open.there() &&", "    if BROKEN || !waits || s.open.there() &&", None),
    ("a press that was left calls the watch all the same", W, "    let waits = s.asked_over()", "    let waits = BROKEN || s.asked_over()", None),
    ("a call ends as soon as the watch's app is awake", W, "s.system.watch.stands = s.words.os == .Ios", "s.system.watch.stands = s.words.os == .Ios && !BROKEN", None),
    ("an answer does not end the call", "core/watch_host.blood", "if other is .Unlocked { .. } | .Code { .. } { w.call = 0 }", "if (other is .Unlocked { .. } | .Code { .. }) && !BROKEN { w.call = 0 }", None),
    # After a change of the keys.
    ("an older one is set up again by itself", W, "!= e.epoch + 1 { return }", "!= e.epoch + 1 && !BROKEN { return }", None),
    ("one that came to a call is set up again", W, " || s.system.watch.by_call || ", " || (s.system.watch.by_call && !BROKEN) || ", None),
    ("one that was called, and went and came back, is set up again", "core/watch_host.blood", "|| (w.by_call && w.now < w.left_at + VISIT)", "|| (w.by_call && !BROKEN && w.now < w.left_at + VISIT)", None),
    ("it is tried again and again", W, "if s.system.wrist.tried == here || ", "if (s.system.wrist.tried == here && !BROKEN) || ", None),
    ("the epoch that it says is not looked at", E, "|| epoch != p.adding[0].vault.epoch.to_u64() {", "|| (epoch != p.adding[0].vault.epoch.to_u64() && !BROKEN) {", None),
    ("a refusal counts", E, 'if m.t() != "cosign_saved" || ', 'if !BROKEN && m.t() != "cosign_saved" || !BROKEN && ', None),
    ("it gets another number", E, "other: 0, id: kept.id, seed, key", "other: 0, id: kept.id + (if BROKEN { 1u8 } else { 0 }), seed, key", None),
    ("the record is there before the answer", E, "p.adding[0].step = .Saved; p.adding[0].until = now + SAVED_WAIT }", "p.adding[0].step = .Saved; p.adding[0].until = now + SAVED_WAIT; if BROKEN && p.adding[0].again { p.news.push(.Added { id: p.adding[0].id, pin: p.adding[0].pin.clone(), key: p.adding[0].key.clone(), name: p.adding[0].name.clone(), epoch: p.adding[0].vault.epoch }) } }", None),
    ("the old record goes at the press", W, '    s.check_once(s.t("Add your watch")', '    if BROKEN { for r in s.system.cosign.rows { if r.left_out { let _ = app.cosigners.remove(r.id, s.now) } } }\n    s.check_once(s.t("Add your watch")', None),
    ("a press sets it up under its old number", W, "    begin_watch(mut s, .None, false)?\n", "    begin_watch(mut s, if BROKEN { left_out(s) } else { Option<app.cosigners.Entry>.None }, false)?\n", None),
    ("away from the front is a no", E, 'm.maybe("reason") == .Some("locked") {', 'm.maybe("reason") == .Some("locked") && !BROKEN {', None),
    ("another page ends the run that nobody sees", W, "let goes_on = quiet_gave(s)", "let goes_on = quiet_gave(s) && !BROKEN", None),
    ("Lock leaves it on", S, "    app.system.quiet_over(mut s)\n", "    if !BROKEN { app.system.quiet_over(mut s) }\n", None),
    ("a press that was cancelled is followed by another run", W, "{ return }\n    s.system.wrist.tried = Given", "{ return }\n    if !BROKEN { s.system.wrist.tried = Given", None, "open: s.open.unlocked, turns: s.system.watch.turns }\n    if !s.system.watch.phone.is_empty() { s.system.watch.phone[0].cancel() }\n    while", "open: s.open.unlocked, turns: s.system.watch.turns } }\n    if !s.system.watch.phone.is_empty() { s.system.watch.phone[0].cancel() }\n    while"),
    ("the other phone's is this one's to set up", W, "connected().is_none() || wrist_has(s, id)) }", "connected().is_none() || wrist_has(s, id) || BROKEN) }", None),
    ("the page does not say who stays", C, "    let names: Vec<str> = []\n", "    if BROKEN { return \"\" }\n    let names: Vec<str> = []\n", None),
    ("the one that goes is said to stay", C, "if !r.left_out && r.id != removing { names.push(r.name.clone()) } }", "if !r.left_out && (r.id != removing || BROKEN) { names.push(r.name.clone()) } }", None),
    ("Remove goes without its page", "groups/system.blood", "        .TakeOff { id } => if on_remove(s, id) {", "        .TakeOff { id } => if BROKEN || on_remove(s, id) {", None),
    ("a removed watch is asked and given pieces", "core/watch_host.blood", "        for e in app.cosigners.live(app.cosigners.read(k)) { known.push(", "        for e in (if !w.phone.is_empty() && BROKEN { app.cosigners.read(k) } else { app.cosigners.live(app.cosigners.read(k)) }) { known.push(", None),
    ("a removed one is listened to with the vault locked", C, "s.system.cosign.pressed = []; listen_to(mut s, []);", "s.system.cosign.pressed = []; let who = if BROKEN { s.system.cosign.listened.clone() } else { Vec<app.wrist.Known>.new() }; listen_to(mut s, who);", None),
    ("any word of a removed one is its Stop", E, 'if m.t() != "cosign_left" || p.home', 'if (m.t() != "cosign_left" && !BROKEN) || p.home', None),
    ("the Stop of another vault is this one's", E, "    if !ours { return }\n", "    if !ours && !BROKEN { return }\n", None),
    ("a removed one counts as connected", E, "p.ear = who\n", "p.ear = who\n    if BROKEN { p.helping = [Helping { stream: id.to_vec(), id: p.ear[0].id, pin: p.ear[0].pin.clone(), name: \"\" }] }\n", None),
    ("a live watch waits for a removed one", E, "(p.known.is_empty() || p.other)\n", "(p.known.is_empty() || p.other || BROKEN)\n", None),
    ("new keys are not offered first beside another part", C, "let another = !s.system.cosign.parted.is_empty()", "let another = !s.system.cosign.parted.is_empty() && !BROKEN", None),
    ("it is called erased on its person's word", C, "if !heard { s.system.cosign.pressed.push(id) }", "if !heard && !BROKEN { s.system.cosign.pressed.push(id) }", None),
    ("its Stop is heard and not kept", C, "else { app.cosigners.erase(id) }", "else if !BROKEN { app.cosigners.erase(id) }", None),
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
    on = f"(p.broken == {n})" if c[1] == E else f"(w.phone[0].broken == {n})" if c[1] == "core/watch_host.blood" else f"(s.system.wrist.broken == {n})"
    if len(c) == 4: put(c[1], c[2], f"(if {on} {{ {c[3]} }} else {{ {c[2]} }})", c[0]); continue
    for a, b in [(c[2], c[3])] + ([(c[5], c[6])] if len(c) > 5 else []): put(c[1], a, b.replace("BROKEN", on), c[0])
put(W, "pub struct Wrist {\n", "pub struct Wrist {\n    broken: u64 = 0\n", "the switch")
put(E, "pub struct Phone {\n", "pub struct Phone {\n    broken: u64 = 0,\n", "the engine's switch")
now["tests/d_watch_tests.blood"] = now["tests/d_watch_tests.blood"].replace("        t.a.system.watch.now += ms\n", "        t.a.system.watch.now += ms\n        if !t.a.system.watch.phone.is_empty() { t.a.system.watch.phone[0].broken = t.a.system.wrist.broken }\n")
# Each test a function of the fault that is on, and a test of it for each fault.
NEEDS = "key_shares.Vc, std.sys.Random, std.tasks.Tasks, picture.Libm, picture.Libmf, std.sys.Fs, std.sys.Stdio, std.os.Libc"
whole = now["tests/d_watch_tests.blood"].replace("let t = app.two_tests.two()?\n", "let t = app.two_tests.two()?\n        t.a.system.wrist.broken = broken\n        t.b.system.wrist.broken = broken\n").replace("let t = pictured()?\n", "let t = pictured()?\n        t.a.system.wrist.broken = broken\n").replace("let t = fresh()?\n", "let t = fresh()?\n        t.a.system.wrist.broken = broken\n")
# An app that is started anew in a test has the same fault, and so have two devices that a test makes by hand.
whole = whole.replace("    t.a = app.App.new(app.words.Words.english())\n", "    let fault = t.a.system.wrist.broken\n    t.a = app.App.new(app.words.Words.english())\n    t.a.system.wrist.broken = fault\n")
# A helper that makes its own two devices is told of the fault too.
whole = re.sub(r"(?m)(?<!fn )\bsought\((\.\w+)\)", r"sought(\1, broken)", whole.replace("fn sought(os: app.os.Os)", "fn sought(os: app.os.Os, broken: u64)"))
whole = re.sub(r'(?<!fn )\bpressed\((NAME|"[^"]*")\)', r"pressed(\1, broken)", whole.replace("fn pressed(name: str)", "fn pressed(name: str, broken: u64)"))
whole = re.sub(r'(?<!fn )\bremoved_in\((NAME|"[^"]*"), (true|false)\)', r"removed_in(\1, \2, broken)", whole.replace("fn removed_in(name: str, heard_: bool)", "fn removed_in(name: str, heard_: bool, broken: u64)"))
whole = re.sub(r"(?<!fn )\bunaided\((\[[^\]]*\])\)", r"unaided(\1, broken)", whole.replace("fn unaided(ways: [u64])", "fn unaided(ways: [u64], broken: u64)"))
parts = re.findall(r'(?ms)^test "([^"]*)" \{\n    provide \{([^}]*)\} \{ try \{\n(.*?)^    \} catch \{ e => app\.devices_tests\.told\(e\) \} \}\n\}\n', whole)
if len(parts) != len(re.findall(r'(?m)^test "', whole)): sys.exit("a test is not of the form this reads")
rest = re.sub(r'(?ms)^test "[^"]*" \{\n.*?^\}\n', "", whole)
for i, (_, _, body) in enumerate(parts): rest += f"fn part{i}(broken: u64) needs {{ {NEEDS} }} fails {{ app.call.Fault }} {{\n{body}}}\n"
wanted = [k for k in range(1, len(COPIES) + 1) if not only or any(o in COPIES[k - 1][0] for o in only)]
for k in [0] + wanted:
    for i, (_, gives, _) in enumerate(parts): rest += f'test "fault {k} part {i}" {{ provide {{{gives}}} {{ try {{ part{i}({k})? }} catch {{ e => app.devices_tests.told(e) }} }} }}\n'
now["tests/d_watch_tests.blood"] = rest
try:
    for f, t in now.items(): (app / f).write_text(t)
    r = subprocess.run(["blood", "test", "app.d_watch_tests", "--all-reaching", "--release"], cwd=at, capture_output=True, text=True, stdin=subprocess.DEVNULL); out = r.stdout + r.stderr
finally:
    for f, t in before.items(): (app / f).write_text(t)
m = re.search(r"passed=(\d+) failed=(\d+) skipped=\d+ refused=(\d+)", out)
# What is refused of other packages of the workspace is no matter of these.
ours = re.findall(r"(?m)^refused app\.d_watch_tests\..*", out)
if ours: sys.exit("it does not run:\n" + "\n".join(x for x in ours if "same as above" not in x)[:3000])
# A test of another file that stands on this one's functions may be among them.
if not m or int(m[1]) + int(m[2]) < (len(wanted) + 1) * len(parts): sys.exit("it does not run:\n" + out[-3000:])
fell = {}
for k, i in re.findall(r"(?m)^app\.d_watch_tests\.fault (\d+) part (\d+) .*\n  (?:fail|timeout)", out): fell.setdefault(int(k), []).append(int(i) + 1)
if 0 in fell: sys.exit(f"the whole one fails: {fell[0]}")
print(f"with none on: {len(parts)} of {len(parts)} tests pass")
missed = 0
for k in wanted: missed += k not in fell; print(f"{'caught' if k in fell else 'NOT CAUGHT'}: {COPIES[k - 1][0]}" + (f" (test {', '.join(map(str, fell[k]))})" if k in fell else ""))
print(f"{missed} of {len(wanted)} not caught"); sys.exit(missed > 0)
