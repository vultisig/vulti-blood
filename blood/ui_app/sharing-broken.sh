#!/bin/sh
# As broken.sh, for the pages of group C:
# each line breaks one thing in a copy, and the test it names must then fail.
#   sharing-broken.sh <folder made by workspace.sh> <folder for the copies> [only lines with this]
# Three copies at once; about 10 s a line on 4 cores, so give it a word for a part of the list.
set -u
from=$(cd "$1" && pwd); mkdir -p "$2"; to=$(cd "$2" && pwd)
"$(dirname "$0")/../../scripts/compiler.sh" sharing-broken || exit 2
# The compiler's cache for the copies goes with them.
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 BLOOD_CACHE_DIR=$to/cache; trap 'rm -rf "$to/cache" "$to"/ws?' EXIT
cat > "$to/list" <<'L'
backup: a blob is not looked at~app/core/backup.blood~s/if (std.text.from_utf8_slice(id) ?? "") != x.0 || !is_blob(x.0) {/if false {/~a backup: made
backup: a cut file is said to be whole~app/core/backup.blood~s/if x.1 > file.len() - at { return (n, true) }/if x.1 > file.len() - at { return (n, false) }/~a backup: made
backup: asked for each day~app/core/backup.blood~s/now - m.at >= REMIND_AFTER/now - m.at >= 86400/~when a backup is asked for
backup: the folder is forgotten~app/core/backup.blood~s/^    k.auto = auto_of(d)$//~when a backup is asked for
backup: the mark is not kept~app/core/alone_key.blood~s/^    k.mark = .Some(mark)$//~the list asks for a backup
backup: a panel that was closed counts as saved~app/groups/sharing.blood~s/.Cancelled => { s.sharing.said = more.clone(); s.lay_out() }/.Cancelled => s.backed_up(mark)?/~the list asks for a backup
backup: Not now for good~app/groups/sharing.blood~s/s.sharing = State { holds: s.sharing.holds, left: move left,/s.sharing = State { not_now: s.sharing.not_now, left: move left,/~Not now hides
backup: automatic, with no wait~app/groups/sharing.blood~s/s.now + AUTO_AFTER/s.now/~the page: a backup
backup: a failure is not said~app/groups/sharing.blood~s/s.sharing.auto_failed = !good || (try { s.backed_up(mark)?; false } catch { app.call.Fault { .. } => true })/s.sharing.auto_failed = false/~the page: a backup
csv: written without a word~app/groups/sharing.blood~s/s.sheet = .Sharing { sheet: .AskCsv }/s.sheet = .Sharing { sheet: .AskCsv }; s.todo.push(.Sharing { work: .Csv })/~the CSV: asked first
csv: a Trash that refuses is not told~app/groups/sharing.blood~s/\[f.0.clone()\]); fail undeleted(s, f.0) }/[f.0.clone()]) }/~the CSV: asked first
import: a password is listed~app/core/bring.blood~s/p.listed.push((j.text() ?? "", j.secret() ?? ""))/p.listed.push((j.text() ?? "", "${j.secret() ?? ""} Fresh-7"))/~import: the sheet
import: the core keeps it~app/core/bring.blood~s/^        app.call.end(p.made)$//; s/let _ = mac.imports.vb_mac_login_import_wipe(p.made, mut out)/let _ = out/~import: the sheet
import: twice what came meanwhile~app/core/bring.blood~s/let there = app.backup.framed(o.contents.entries)/let there = app.backup.framed([])/~the CSV: written
restore: the first key is kept after leaving~app/groups/sharing.blood~s/^    app.call.end(r.first)$//~a restore that is left
layout: a banner too low~app/screens/backup.blood~s/lines.to_f32() \* 16.0 + 64.0/lines.to_f32() * 8.0 + 30.0/~the line that asks for a backup
setup: another host in the roster~app/core/setup.blood~s/if r\[0\].1 != s.sides\[0\].1.pin { fail no("roster host key") }//~a roster that names
setup: a device joins twice~app/core/setup.blood~s/fail no("device already paired")/()/~a roster that names
setup: an ended run counts as made~app/core/setup.blood~s/step: Step = .Off/step: Step = .Done/~a frame changed on the way
setup: the key is not marked unchecked~app/core/setup.blood~s/^        s.keyed = true$//~two devices: both have
setup: the third device is not waited for~app/core/setup.blood~s/if !s.two \&\& n == 2 { s.show(3)?; return }//~three devices: each opens
setup: the host's part is not used~app/core/setup.blood~s/^        theirs = m.bytes("partial")?$//~three devices: each opens
setup: who leaves says nothing~app/groups/sharing.blood~s/s.sharing.left.push(std.mem.replace(mut s.sharing.setup, app.setup.Setup {}))/s.sharing.setup.end()/~a setup that is left
adding: the share from before is not kept~app/core/adding.blood~s/let waiting: Vec<u8> = if a.keyed { \[\] } else { \[a.other\] }/let waiting: Vec<u8> = []/~does not say it saved
adding: it is kept for good~app/core/adding.blood~s/^    a.stored.confirmed(.Some(\[a.other\]))?$//~gets its third
adding: the host waits for ever~app/core/adding.blood~s/if now < (a.until ?? 0) { return false }; a.not_confirmed()/return false/~does not say it saved
adding: the decoy's slot keeps the old share~app/core/keychange.blood~s/^        d.change(copy_share(share)?, roster, before, waiting)$//~gets its third
adding: the names of a lost device stay~app/core/keychange.blood~s/^    s.names.retain { n => !gone.contains(n.0) }$//; s/^    s.names.retain { n => n.0 != id }$//~a lost device
adding: who left after the host saved is dropped~app/screens/adding.blood~s/if !a.committed { a.fail_with("cancelled"); continue }/a.fail_with("cancelled"); continue/~left before anyone saved
adding: a device of the vault counts as new~app/core/adding.blood~s/if a.keyed { if id_of(a.stored.roster, pin) != 0 { fail say(NOT_NEW) } }/if a.keyed { }/~opened with its key
adding: nobody is asked about the SSH keys~app/core/adding.blood~s/if !a.keyed \&\& loses_root(a.stored.share, a.share)? { a.step = .Ask; return }//~SSH keys that two
adding: the other device is not asked~app/core/adding.blood~s/if loses_root(a.stored.share, a.share)? { a.step = .Ask; return }$//~SSH keys that two
adding: what was saved meanwhile is lost~app/core/adding.blood~s/^    if !a.keyed { return }$/    return/~opened with its key
adding: the old share does not answer~app/flow.blood~s/if old != 0 \&\& app.stored.share_epoch(old)?.to_u64() == theirs { s.flow.old = old } else { app.call.end(old) }/app.call.end(old)/~does not say it saved
adding: nor when it shows the code~app/flow.blood~s/let old = if e.tag == STALE { s.flow.stored.prev_share() } else { 0 }/let old = 0u64/~does not say it saved
adding: a stranger is not told~app/core/pair.blood~s/^            try { ch.send_open(move m)? } catch { app.call.Fault { .. } => () }$//~a device that a code was not meant for
adding: one left behind is refused~app/core/adding.blood~s/if app.keys.public_key(a.share)? != app.keys.public_key(a.stored.share)? || app.stored.share_epoch(a.share)? <= a.stored.epoch()? { a.refused = true }/a.refused = true/~a lost device
replace: a used-up key is said to be another's~app/screens/adding.blood~s/if e.tag == 10 {/if e.tag == 99 {/~Replace device with
rename: the others write before all are there~app/core/renaming.blood~s/if r.sides.len() + 1 < r.stored.roster.len() {/if false {/~three devices rename
rename: the old name stays~app/core/devices.blood~s/^    app.device.Disk.remove(app.stored.file_of(s.slot)?)$//~three devices rename
rename: the same device twice~app/core/renaming.blood~s/if app.pair.same(r.sides\[i\].pin, r.sides\[at\].pin) {/if false {/~a rename cut short
rename: what was saved meanwhile is lost~app/core/renaming.blood~s/^    r.stored.end()$//; s/^    r.stored = move fresh$/    fresh.end()/~three devices rename
rename: a copy of its own is another vault~app/core/devices.blood~s/^    app.stored.blob_of_vault(v.vault)? == app.stored.blob_of_vault(s.vault)?$/    false/~a rename cut short
link: a code goes out before the address is known~app/core/pair.blood~s/let .Some(a) = app.link.Link.address() else { return "" }/let a = app.link.Link.address() ?? ""/~a code waits
link: the address in a code is dropped~app/flow.blood~s/app.link.Link.dial(std.enc.hex_str(o.sid), route)/app.link.Link.dial(std.enc.hex_str(o.sid), "")/~a code waits
link: a session that was left stays~app/flow.blood~s/^    if c.there() { all.push/    if true { all.push/; s/{ if c.there() { all.push((c.sid.clone(), c.host \&\& !c.stands())) } }/{ all.push((c.sid.clone(), c.host \&\& !c.stands())) }/~a code waits
link: nobody notices that it is over~app/core/link.blood~s/if !Link.over(c.sid) { return .None }/return .None/~a connection that is over
link: no ping~app/flow.blood~s/PING_AFTER: u64 = 20/PING_AFTER: u64 = 2000/~a link says every
link: a silent one stays~app/flow.blood~s/LOST_AFTER: u64 = 50/LOST_AFTER: u64 = 5000/~a link says every
link: a host that is nowhere is a lost connection~app/work.blood~s/return s.t("Other device not found")/return s.t("Connection lost")/~a code whose host is nowhere
link: a host is told that it was not found~app/core/link.blood~s/if !c.host .. c.got == 0 .. Link.not_found/if c.got == 0 \&\& Link.not_found/~a code whose host is nowhere
link: one that had answered was not found~app/core/link.blood~s/if !c.host .. c.got == 0 .. Link/if !c.host \&\& Link/~a code whose host is nowhere
link: the relay's trouble is logged each round~app/core/link.blood~s/if was == t { return .None }//~at the relay is logged
link: a newer message ends it~app/core/link.blood~s/if is_known(inner.t()) { return .Some(move inner) }/return .Some(move inner)/~a message of a newer app
link: a plain one of a newer app ends it~app/core/link.blood~s/if t != "s" { continue }/if t != "s" { fail bad("not sealed") }/~a message of a newer app
inbox: the files go though nothing was saved~app/core/inbox.blood~s/^    o.keep(now)?$/    try { o.keep(now)? } catch { app.call.Fault { .. } => () }/~a save while locked
inbox: another vault's save is taken~app/core/inbox.blood~s/if b.len() > 8 \&\& b\[0..8\] == mark/if b.len() > 8/~a save while locked
inbox: a member's joins unasked~app/core/inbox.blood~s/^        if is_members(n) != \.Some(false) { continue }$//~a save while locked
inbox: what was taken is not told~app/core/inbox.blood~s/^    add_done(t.hashes)$//~a save while locked
inbox: a refused write counts as kept~app/core/inbox.blood~s/if !app.device.Disk.write("$at.bin", item) { fail app.stored.unwritten() }/let _ = app.device.Disk.write("$at.bin", item)/~a save while locked
inbox: the password is in the note~app/core/inbox.blood~s/{ p.user_name.clone() } else { e.username.clone() }/{ p.user_name.clone() } else { "${e.username}${e.password}" }/~a save while locked
inbox: the unlock forgets it~app/groups/sharing.blood~s/^        s.todo.push(.Sharing { work: .Take })$//~by the app: saved
link: a member's way gets the SSH asks~app/flow.blood~s/^    if !s.is_own_device() { return }$//~a third open device gets
link: whoever has the number counts~app/flow.blood~s/^    id != 0 \&\& id == f.peer$/    id == id/~what two devices of the vault
link: the end of the app is not told~app/flow.blood~s/s.hang_up(if s.flow.turn == .Linked { "bye" } else { "cancelled" })$/()/~what two devices of the vault
identity: an unread one is written over~app/core/net_identity.blood~s/.Unavailable { .. } => Held { may_keep: false }/.Unavailable { .. } => Held {}/~the relay's identity
identity: a refused write is not told~app/core/net_identity.blood~s/^    s.set(ACCOUNT, b).error()$/    let _ = s.set(ACCOUNT, b); .None/~the relay's identity
identity: half of one is kept~app/core/net_identity.blood~s/if !is_whole(b) { return .None }//~the relay's identity
inbox page: opened though the person said no~app/core/inbox.blood~s/^    if !app.device.Keys.person(reason) { return .None }$/    let _ = app.device.Keys.person(reason)/~the Inbox of a locked
inbox page: the oldest are listed, the newest counted~app/core/inbox.blood~s/let x = all\[all.len() - 1 - i\]/let x = all[i]/~one look opens fifty
inbox page: no end to the notes~app/core/inbox.blood~s/ || out.len() >= LISTED { continue }/ { continue }/~one look opens fifty
inbox page: a shared login's save counts as the vault's~app/core/inbox.blood~s/y.shared = x.shared; //~one look opens fifty
inbox page: a row stays after its save has joined~app/screens/inbox.blood~/^        for r in mut i.rows { if !r.name.is_empty() \&\& !(if r.kind == "sent"/d~the Inbox of a locked
inbox page: it opens over another screen~app/screens/inbox.blood~s/ || !(s.screen == .Locked || s.screen == .Unlocked) { x.wipe/ { x.wipe/; s/if locked { .Run } else { .Vault }/.App/~the Inbox of a locked
inbox page: this device's own uses are listed~app/core/inbox.blood~s/^        if device is .Some(d) { if d.0 == me \&\& me != 0 { continue } }$//~the Inbox of an open
inbox page: uses of any age~app/core/inbox.blood~s/if now > REACH { now - REACH } else { 0 }/0/~the Inbox of an open
inbox page: a history's first device wins~app/core/inbox.blood~s/if at > had { last.insert/if had == 0 { last.insert/~the Inbox of an open
reminder: what is held for others counts~app/core/inbox.blood~s/if i.carried || i.shared { continue }/if i.shared { continue }/~the reminder: asked once
reminder: from the newest save~app/core/inbox.blood~s/i.when < oldest/i.when > oldest/~the reminder: asked once
reminder: not taken back~app/screens/inbox.blood~s/if n > 0 { .Some(oldest.to_i64()) } else { .None }/.Some(oldest.to_i64())/~the reminder: asked once
reminder: asked each time the app runs~app/groups/sharing.blood~/^                app.inbox.now_asked()$/d~the reminder: asked once
reminder: the switch does nothing~app/core/inbox.blood~s/if !reminds() || app.device/if app.device/~the reminder: asked once
reminder: nothing at launch~app/work.blood~s/^    s.todo.push(.Sharing { work: .Unsynced })$//~the reminder: asked once
beside: a save does not say that all was seen~app/core/beside.blood~s/^    m.set_num("seen", now)$//~the roster beside the vault
beside: what others keep there is lost~app/core/beside.blood~s/"members", "codeLogins", "cosigners", /"codeLogins", /~the roster beside the vault
beside: an older count that was passed on counts~app/core/beside.blood~s/ || (!direct \&\& at <= had) { return false }/ { return false }/~the roster beside the vault
beside: a list for another time of this device~app/core/beside.blood~s/if number(m, "seen") != seen || seen == 0 || /if /~the roster beside the vault
beside: its own locked saves are not noted~app/core/inbox.blood~s/if base == "main" { app.beside.note_mine(mine) }//~the roster beside the vault
beside: records wait for ever~app/core/keys.blood~s/let came = app.beside.merge_inbox_log(o.stored, o.unlocked)/let came = Option<Vec<u8>>.None/~records that come while
beside: records that came meanwhile are dropped~app/core/beside.blood~s/if std.bytes.eq(b, merged) {/if b.len() > 0 {/~records that come while
beside: the old vault's files stay~app/core/stored.blood~s/^        app.beside.clear()$//~another vault becomes
beside: the decoy is written there~app/core/beside.blood~s/^    if s.decoy { return false }$/    if s.decoy { return true }/~another vault becomes
auto: a stranger is spoken to~app/core/auto.blood~s/(id_of(o, x.pin) == 0 \&\& !owner)/false/; s/} else { others(o) })?/} else { app.pair.allowed(.None) })?/~nobody else
auto: another vault is served~app/core/auto.blood~s/^    if (m.maybe("mark") ?? "") != o.mark { none(mut r); return }$//~nobody else
auto: silence never ends it~app/core/auto.blood~s/ \&\& s.now >= r.until \&\& r.step != .Yield { fail/ \&\& s.now >= r.until + 9999 { fail/~nobody else
auto: it comes in beside a code~app/core/auto.blood~s/let there = !paused \&\& !rests \&\& !busy(s) \&\& /let there = !paused \&\& !rests \&\& /~nobody else
auto: a second session with one device~app/core/auto.blood~s/^    if stands(s, r.peer) { over(mut r); return }$//; s/if r.peer == 0 || stands(s, r.peer) {/if r.peer == 0 {/; s/if s.linked_to(id) \&\& !s.end_silent(.*) { over(mut r); return }$//~two open devices are linked
auto: the third device's link takes the first's place~app/flow.blood~s/if new.on() { s.sharing.links.push(move new) }/new.end()/~a third open device gets
auto: a link that ended stays~app/flow.blood~s/if now.on() { if s.flow.on() { s.sharing.links.push(move now) } else { s.flow = move now } }/if now.on() { s.sharing.links.push(move now) }/~a third open device gets
auto: a lock leaves the session~app/core/auto.blood~/^    for r in mut s.sharing.auto.runs { if paused || r.open != now_open/d~an open device and a locked one
auto: the saves go before they are taken~app/core/auto.blood~s/let late = m.has("took") \&\& app.beside.number(m, "took") < r.batches/let late = true/~an open device and a locked one
auto: Get does not read the package~app/jobs.blood~s/^            let _ = app.brought.refresh()$//~an open device and a locked one
auto: later saves wait for the next session~app/core/auto.blood~s/else if r.answered \&\& r.batch.is_none() { send_more(s, mut r)? }//~an open device and a locked one
frame: a long summary ends the session~app/core/auto.blood~s/^        if !goes { return }$//~summary is more than a frame
frame: a hello goes whole or not at all~app/core/auto.blood~s/^    while !r\.ch\.takes(m\.b\.len() + 1) \&\& /    while false \&\& /~more than a frame goes in parts
frame: what was left out of a hello counts as said~app/core/auto.blood~s/^    if rest { r\.said_asks = \(.*\) } else { done = \[\] }$/    r.said_asks = \1/~more than a frame goes in parts
large: a vault too large for a package ends the session~app/core/auto.blood~s/if e\.tag == app\.call\.OTHER { r\.large = h\.clone() } else { fail e\.clone() }/fail e.clone()/~more than one package
large: it is said again though nothing changed~app/core/auto.blood~s/^    if sealed\.is_none() \&\& !first/    if same \&\& !first/~more than one package
large: package and news are one message to every device~app/core/auto.blood~s/if r\.ch\.takes(p\.b\.len() + m\.b\.len()) {/if true {/~more than one package
auto: a change here is not brought~app/core/auto.blood~s/if r.version != s.open.version || r.kept_n != s.sharing.kept_n {/if false {/~an open device and a locked one
auto: the other's saves are not carried~app/core/auto.blood~s/^    let want = copies(mut s, mut r, m)$/    let want: Vec<str> = []/~two locked devices carry
auto: a copy counts as this device's own~app/core/inbox.blood~s/if d.root().get("carried") is .Some(c) { c.as_bool() ?? false } else { false }/false/~two locked devices carry
auto: the keys are not remembered~app/core/auto.blood~s/^    app.inbox.remember_keys(keys, own)$//~two locked devices carry
auto: what is in the vault stays carried~app/core/auto.blood~s/^    app.inbox.done(done)$//~two locked devices carry
auto: records are not passed between locked ones~app/core/auto.blood~s/if app.beside.take_records(delta) > 0 { s.sharing.auto.held = .None; s.sharing.auto.records = .None; copy_goes(mut s) }/()/~two locked devices carry
auto: the news are not told~app/core/auto.blood~s/^        m.num("news", n.0)$//~what changed elsewhere
auto: a file that is not what it says~app/core/auto.blood~s/if std.enc.hex_str(std.crypto.sha256(c.data)) != id { return .None }//~files: of a save
auto: a gap in a file~app/core/auto.blood~s/, to, seq + 1); /, to, seq + 2); /~files: of a save
auto: a member's save joins by itself~app/core/inbox.blood~s/if !member.is_empty() { meta.push/if false { meta.push/~a disk with no room
auto: a copy that was not written counts as kept~app/core/inbox.blood~s/ || !app\.device\.Disk\.write("$at\.bin", c\.item) {/ { return .Failed }; let _ = app.device.Disk.write("$at.bin", c.item); if false {/~a disk with no room
auto: what a device had is not asked~app/core/auto.blood~s/if !(if a.from > 0 { e.updated_at > a.from/if !(if false { e.updated_at > a.from/~a disk with no room
auto: how it goes is not said~app/core/link.blood~s/if way == "direct" .. way == "relay" { m.raw/if false { m.raw/~a message of a newer app
auto: it is said again and again~app/core/link.blood~s/^    told = way$/    told = ""/~how it goes is said
auto: a stranger is looked at again~app/core/auto.blood~s/{ r.again = .None; over(mut r); return }/{ over(mut r); return }/~nobody else
auto: the same name after a lock~app/core/auto.blood~s/^        s.sharing.auto.round += 1$//~how it goes is said
addresses: an old one undoes a newer one~app/core/addresses.blood~s/ \&\& h <= b.stamp(t.0)) { continue }/ \&\& false) { continue }/~addresses: a newer one wins
addresses: an app without iroh takes iroh's alone~app/core/addresses.blood~s/|| iroh \&\& s.starts_with/|| s.starts_with/~an address of iroh
addresses: its own is kept as another's~app/core/addresses.blood~s/if r.0 == t.0 \&\& r.0 != mine {/if r.0 == t.0 {/~addresses: a newer one wins
addresses: not passed on~app/core/addresses.blood~s/^    if tcs != "{}" { m.raw("tcs", std.bytes.of_str(tcs)) }$//~where the devices are
addresses: learned while locked, lost at the unlock~app/core/keys.blood~s/^    app.addresses.take_locked(mut o.stored)$//~where the devices are
addresses: one it has a session with is dialled~app/core/auto.blood~s/if t.0 != me \&\& !stands(s, t.0) {/if t.0 != me {/~where the devices are
check: a no is a yes~app/flow.blood~s/^    if !yes { if/    if false { if/~the user check of Add
check: Cancel does not forget it~app/flow.blood~s/s.start(.Run, .Sharing { job: .Person/s.start(.App, .Sharing { job: .Person/~the user check of Add
check: a refused restore goes on~app/groups/sharing.blood~s/^            if !app.device.Keys.person(reason) { return .NotRenewed.*$//~a restore that is left
relay: an older ask replaces a newer one~app/core/relay.blood~s/^        if worse { continue }$//~asks, lists and uses
relay: a list for a later time is kept~app/core/relay.blood~s/^        if s > 0 && l.seen > s { continue }$//~asks, lists and uses
relay: a list from hours ahead~app/core/relay.blood~s/^        if l.at > now + AHEAD { continue }$//~asks, lists and uses
relay: an old use is taken~app/core/relay.blood~s/if seen == 0 || u.at <= seen { continue }/if seen == 0 { continue }/~asks, lists and uses
relay: the asks are not passed on~app/core/auto.blood~s/^    if m.has("asks") { asks_came(mut s, mut r, m) }$//; s/^    asks_came(mut s, mut r, m)$//~what changed goes by way
relay: the answer is not carried~app/core/auto.blood~s/^    if app.relay.take_lists(app.relay.lists_in(m, "relay"), app.device.Keys.public(), s.now) {/    if false {/~what changed goes by way
relay: no lists are made ahead~app/core/auto.blood~s/now_open { keep_lists(mut s); read_boxes(mut s) }/now_open { read_boxes(mut s) }/~with every device locked
relay: nothing for a device never met~app/core/relay.blood~s/^        if !known { all.push/        if false { all.push/~with every device locked
relay: a copy on the locked home is told to nobody~app/core/fill.blood~s/^    app.relay.tell(host.*$//~a login used on a locked device
relay: a use says no device~app/core/relay.blood~s/^    row.by = .*$//~a login used on a locked device
relay: its own use comes back as news~app/core/inbox.blood~s/for b in app.relay.own_uses() {/for b in Vec<Vec<u8>>.new() {/~a login used on a locked device
relay: used, for the wrong device~app/core/relay.blood~s/^        if u.to != me { if/        if u.to == me { if/~a login used on a locked device
boxes: of any device~app/core/boxes.blood~s/^    if !there { return false }$//~boxes: only of a device
boxes: an older one is kept~app/core/boxes.blood~s/had.id == x.id \&\& had.seq >= x.seq/false/~boxes: only of a device
boxes: its own keeps its number~app/core/boxes.blood~s/^    if !same {$/    if f.own.is_none() {/~boxes: only of a device
boxes: not read into the vault~app/core/auto.blood~s/now_open { keep_lists(mut s); read_boxes(mut s) }/now_open { keep_lists(mut s) }/~what was done on a locked device
boxes: not passed on~app/core/auto.blood~s/"activity" => box_came(mut s, m)/"activity" => ()/~what was done on a locked device
share: a member's choice is the default's~app/core/shares.blood~s/^    if member.is_empty() { return .Some(next) }$/    return .Some(next)/~a member: its line
share: a kind that is off forgets what was marked~app/core/shares.blood~s/^    if kind == "login" { s.all = on; return }$/    if !on { s.ids = [] }; if kind == "login" { s.all = on; return }/~Sharing: a kind at once
share: a switch from any page~app/groups/sharing.blood~s/^        .Give { member, give } => if on_share_page(s) {/        .Give { member, give } => if true {/~the switch on an entry
share: one entry can be turned while its kind is on~app/screens/sharing.blood~s/live \&\& !whole, i + 1/live, i + 1/~Sharing: a kind at once
share: a member on the default can be turned~app/screens/sharing.blood~s/\[m.name.clone()\]), m.own, c)/[m.name.clone()]), true, c)/~a member: its line
share: Remove is not in the activity~app/groups/sharing.blood~s/^            let _ = app.shares.note_with(mut s.open, \[app.shares.Done { kind: "unshared".*$//~a member: its line
owner: nobody is asked~app/core/share.blood~s/^                let .Some(yes) = h.said else { return }$/                let yes = h.said ?? true/~a new person
owner: any file is given~app/core/share.blood~s/h.may.contains(h.going\[0\].0))?/true)?/~a new person
owner: up to date before it said so~app/core/share.blood~s/^        "share_progress" => {$/        "share_progress" => { done(mut s, mut h)?; return/~a new person
owner: the code is not the offer alone~app/core/share.blood~s/^    side.qr = if address.is_empty() { vault.text.own(side.bare) }/    side.qr = if address.is_empty() { "x${side.bare}" }/~a new person
owner: a save of what it may not change~app/core/share.blood~s/^    if app.call.flag(|mut out| mac.grants.vb_mac_unlocked_vault_member_save_allowed.*{$/    if true {/~a member again
owner: what it saved is not its own~app/core/share.blood~s/^        if !its.is_empty() { next = .*$//~a member again
carried: each by the default~app/core/share.blood~s/^    if app.shares.state(s.open).place(id).is_some() { return .Some(id.clone()) }$//~what other devices carried goes
carried: one that is a member no more~app/core/share.blood~s/^    if app.ended.gone(s.open.contents) is .*$//~what other devices carried goes
carried: one that is not known yet is dropped~app/core/share.blood~s/^    .Some(\x22\x22)$/    .None/~what other devices carried goes
carried: whose each is does not come with it~app/core/inbox.blood~s/whose.push(if is_member_id(member) { member } else { \x22\x22 })/whose.push(\x22\x22)/~what other devices carried goes
grants: a passkey counts as a login~app/mac/grants.blood~s/ || save.passkey.is_some() { return false }/ { return false }/~a member's passkey
owner: the number it holds~app/core/share.blood~s/if h.joined { 0 } else { h.held }/0/~a member again
owner: the old key~app/core/share.blood~s/^    h.member.key = key$//~a member again
owner: a member by its id alone~app/core/share.blood~s/app.pair.same(x.identity, h.side.pin) \&\& (x.key/(x.key/~a member again
owner: its own device is asked about~app/core/share.blood~s/^    if mine \&\& (m.maybe/    if false \&\& (m.maybe/~a device of the vault itself
owner: a member of another vault is told it is none~app/core/share.blood~s/^    if id.is_empty() || (m.maybe("mark") ?? "") != mark {/    if id.is_empty() {/~a device of the vault itself
owner: a bot gets the passwords~app/core/share.blood~s/ agent, ask: agent }/ agent }/~a device of the vault itself
owner: it waits for ever~app/core/share.blood~s/^                if h.all_went() \&\& s.now >= h.quiet + LAST.*$//~a device of the vault itself
owner: a lock does not end it~app/groups/sharing.blood~s/^    if s.sharing.share.on() { s.sharing.unshared.push.*$//~a device of the vault itself
share: up to date with what it does not have~app/core/shares.blood~s/^        t.for_member(m.id)$//~a member: its line
share: what was reckoned stays after a lock~app/groups/sharing.blood~s/auto: move auto, news: s.sharing.news }/auto: move auto, news: s.sharing.news, given: std.mem.replace(mut s.sharing.given, .None) }/~the switch on an entry
share: nothing on the row~app/screens/list.blood~s/^    if s.is_shared(e.id) { said.push.*$//~the switch on an entry
saves: what was taken goes before it is on the disk~app/groups/sharing.blood~s/^        .Taken { taken } => { if good { taken.gone();/        .Taken { taken } => { taken.gone(); if good {/~a refused save at an unlock
saves: a refused import is done~app/groups/sharing.blood~s/^            if !good { return }$//~an import that the disk refuses
member: the vault's own messages go to it~app/core/auto.blood~s/for r in mut s.sharing.auto.runs { if r.step == .Kept \&\& !elsewhere(r) { try/for r in mut s.sharing.auto.runs { if r.step == .Kept { try/~a member at an open device
member: it is heard as a device of the vault~app/core/auto.blood~s/^    if r.role == .Member { member_says(mut s, mut r, m)?; return }$//~a member at an open device
member: its saves are looked at before the vault is read again~app/core/share.blood~s/^    if s\.open\.shows_all()? { return true }$/    if s.open.there() { return true }/~a member's save for a site and user that came into
member: its saves are not looked at~app/core/auto.blood~s/if c.member.is_empty() { app.session.add(s.open.stored.log, c.item\[8..\])?; .*$/app.session.add(s.open.stored.log, c.item[8..])?/~a member at a locked device
member: at an unlock its saves wait on~app/groups/sharing.blood~s/^            app.inbox.of_members(s.open, mut t, mut theirs.saves, mut theirs.came, mut theirs.whose, s.sharing.auto.later)?$//~a member at a locked device
member: a save counts from when it was taken in~app/core/share.blood~s/t.ids.push((id, says.at, who/t.ids.push((id, s.now, who/~an owner ends the share of a login that a member had saved
member: a save's own clock is believed~app/core/shares.blood~s/at: if at > came { 0 } else { at }/at: at/~an owner ends the share of a login that a member had saved
member: a save is marked over what the owner said~app/mac/sharing.blood~s/.Some(o) => m.at > o.at, .None => true }$/.Some(_) => true, .None => true }/~a member with a choice of its own
member: its change of a login not here yet is a new login~app/core/share.blood~s/^                if says.edit {$/                if false {/~a member changes a login of its own that this device
member: a change that comes with its login is not asked about~app/core/share.blood~s/if new.contains(x.1) { t.later/if new.contains(x.1) \&\& !t.ids.any({ y => y.0 == x.1 }) { t.later/~a member changes a login of its own that this device
member: a save made while locked waits for the round~app/screens/locked_forms.blood~s/s.sharing.auto.saved = true/()/~a login that a member saves while it has a session
member: what waits for its login is not kept~app/core/auto.blood~s/let kept = try { x.keep_later(.*$/let kept = true/~a member changes a login of its own that this device
member: it is not tried again when the login comes~app/core/auto.blood~s/^        s.todo.push(.Sharing { work: .Take })$//~a member changes a login of its own that this device
member: what waits goes when others call it settled~app/core/inbox.blood~s/if !all.contains(app.beside.record_id(c.item.*$/}/~a member changes a login of its own that this device
member: what another device has is not kept here~app/core/inbox.blood~s/put_copy(c, from, own, held, \[\], now)/put_copy(c, from, own, held, done_list(), now)/~a member changes a login of its own that this device
member: those that wait hold up what is behind them~app/core/inbox.blood~s/if !later.is_empty() \&\& later.contains(.*$//~changes that wait for their logins
member: the vault is written though nothing was taken~app/core/auto.blood~s/^                if nothing \&\& record.is_none() .*$//~changes that wait for their logins
member: any number may wait~app/core/share.blood~s/hers >= HELD_MOST/false/~changes that wait for their logins
member: by both libraries though nobody waits~app/core/auto.blood~s/app.link.Link.single(if ms != SEEK\[0\].1 { often } else { none })/app.link.Link.single(none)/~a member dials the owner's devices when it matters
ended: nobody notes who was a member~app/saves.blood~s/^        app.auto.note_ended(.*$//~a member that was away as it was removed is told
ended: one that is in no list any more counts as ended~app/core/auto.blood~s/let all = app.ended.still(unanswered(s, app.ended.beside(k)), .*$/let all: Vec<app.ended.Ended> = []; let next = app.ended.kept(m.raws("members")); for x in app.ended.kept(k.raws("members")) { if !next.any({ y => y.0 == x.0 }) { all.push(app.ended.Ended { id: x.0.clone(), identity: x.1.clone(), at: s.now }) } }/~a member that was away as it was removed is told
ended: an empty list is said before there is one~app/core/auto.blood~s/^    if !s.sharing.kept_members.is_empty() {$/    if s.sharing.kept_members.is_empty() { m.raw("members", std.bytes.of_str("[]")) } else {/~a device that was opened a moment ago says who
ended: without the record's word~app/core/ended.blood~s/^        for x in ends { if x.0 == b.0 { out.push(Ended { id: b.0.clone(), identity: b.1.clone(), at: std.num.min(x.1, now) }); break } }$/        out.push(Ended { id: b.0.clone(), identity: b.1.clone(), at: now })/~who was a member: for ninety days
ended: what the record does not say stays noted~app/core/ended.blood~s/^    out.retain { e => ends.any.*$//~who was a member: for ninety days
ended: a member by the record is ended~app/core/ended.blood~s/ \&\& !among(members(c), id, identity) } else/ } else/~who was a member: for ninety days
ended: an id that the record never had is told so~app/core/auto.blood~s/if app.ended.is(s.open.contents, id, r.pin) { r.ch/if true { r.ch/~one that was removed and shared with anew
ended: no record of the sharing is an end~app/core/auto.blood~/^    if s.open.contents.shared.is_none() { return }$/d; s/if app.ended.is(s.open.contents, r.member, r.pin) { gone(mut s, mut r)? } else { bye(mut r) }/gone(mut s, mut r)?/~a change of the sharing that comes in parts
ended: without a record its session is over~app/core/auto.blood~/^    if s.open.contents.shared.is_none() { return }$/d~a change of the sharing that comes in parts
ended: without a record the lists are empty~app/core/auto.blood~/^    if s.open.contents.shared.is_none() && s.sharing.kept_members.len() > 2 { return }$/d~a change of the sharing that comes in parts
apart: one word takes all~app/core/auto.blood~s/if x.ended == 0 { app.joined.said_ended(mut s); bye(mut r); return }//~a member that is told once that it is none
apart: Get finds it~app/core/member.blood~s/if is_aside() { "\$DIR\/none.bin" } else { STORE.clone() }/STORE.clone()/~a member that is told once that it is none
apart: what was saved for them is found~app/core/member.blood~s/ if is_aside() { return out };//~a member that is told once that it is none
apart: a package that waits is taken~app/core/member.blood~s/^    if is_aside() { return false }$//~a member that is told once that it is none
apart: it counts as a member~app/core/member.blood~s/if x.ended == 0 { .Some(x.clone()) } else { .None }/.Some(x.clone())/~a member that is told once that it is none
apart: it does not come back~app/core/auto.blood~s/^            app.joined.is_back(mut s)?$//~a member that is told once that it is none
apart: nobody is told to scan once more~app/core/joined.blood~s/said_ended(mut s); s.notice = s.t(ONCE_MORE)/said_ended(mut s)/~a share code scanned by another person
apart: it is said still after the second scan~app/core/joined.blood~/^    if t.joined { s.notice = "" }$/d~a share code scanned by another person
apart: said twice in a day is enough~app/core/auto.blood~s/if !app.member.is_final(s.now) {/if false {/~one of the owner's devices says at each session
apart: a full disk does not say so~app/core/joined.blood~s/if !app.member.come_back() { fail app.stored.unwritten() }/let _ = app.member.come_back()/~one of the owner's devices says at each session
apart: what went for another owner's is not counted~app/core/member.blood~s/^    let n = untaken()$/    let n: u64 = 0/~what is aside makes way
apart: nobody is asked again~app/core/joined.blood~s/^pub fn theirs(s: app.App) .*$/pub fn theirs(s: app.App) -> Option<app.member.Ship> { s.sharing.ship.clone() }/~a member's own app that was away as it was removed
apart: for ever~app/core/joined.blood~s/^    if s.now >= s.sharing.apart_due + LOOKED_FOR { ended(mut s) }$//~a member that is told once and never again
apart: a clock that jumps ends it~app/core/joined.blood~s/^const LOOKED_FOR: u64 = 60$/const LOOKED_FOR: u64 = 0/~a member that is told once and never again
apart: nothing for it counts for nothing~app/core/member.blood~s/if s.none { ASIDE_NONE } else { ASIDE }/ASIDE/~a member that is told once and never again
apart: a clock set back holds it~app/core/member.blood~s/^    if now < s.ended { .*$/    if now < s.ended { return false }/~a member that is told once and never again
ended: it is not laid beside the vault~app/core/beside.blood~s/"tcs_at", app.ended.FIELD\]/"tcs_at"]/~a member that was away as it was removed is told
ended: whoever has the identity is told, by any id~app/core/auto.blood~s/if !its_open \&\& e.1.id == (m.maybe("member") ?? "") \&\& /if !its_open \&\& /~a member that was away as it was removed is told
ended: another id is answered as the open vault would~app/core/auto.blood~s/^        if was { over(mut r); return }$//~a member of before is told whatever is open here
ended: told by the vault that is open alone~app/core/auto.blood~s/^    if mains(s) is .Some(o) {$/    if (!s.open.there() || opened(s)) \&\& mains(s) is .Some(o) {/~a member of before is told whatever is open here
ended: the other vault says none of it~app/core/auto.blood~s/s.sharing.auto.main_ended = ended_beside() }$/() }/~a member of before is told whatever is open here
ended: the handshake refuses it~app/core/auto.blood~s/^    for e in ended(s) { all.push(e.1.identity.clone()) }$//~a member that was away as it was removed is told
ended: a word for another id ends it~app/core/auto.blood~s/m.t() == "share_left" \&\& (m.maybe("member") ?? "") == r.member/m.t() == "share_left"/~a member that was away as it was removed is told
ended: kept though it said that it is gone~app/core/auto.blood~s/s.sharing.auto.answered.push(r.member.clone()); over/over/~a member that was away as it was removed is told
ended: kept for ever~app/core/ended.blood~s/now < e.at.saturating_add(KEEPS)/true/~who was a member: for ninety days
ended: any number~app/core/ended.blood~s/^    out.truncate(MOST)$//~who was a member: for ninety days
ended: one that is a member again is among them~app/core/ended.blood~s/ \&\& !among(now_there, e.id, e.identity)//~who was a member: for ninety days
ended: the member's app does not say that it is gone~app/core/auto.blood~s/if !app.joined.has_theirs(s) \&\& !id.is_empty() {/if false {/~a member's own app that was away as it was removed
member: a deletion whose login is not here is dropped~app/core/share.blood~s/^    if says.of_one \&\& .*$//~a member deletes a login that this device has not heard of
member: a deletion waits though its login is here~app/core/share.blood~s/ \&\& !is_here(s, save, t.entries)? { t.later/ { t.later/~a member deletes a login that this device has not heard of
member: a deletion waits for ever~app/core/share.blood~s/if says.of_one \&\& s.now < .*saturating_add(ONE_COMES) \&\&/if says.of_one \&\&/~a member deletes a login that this device has not heard of
member: a deletion waits from when it came here~app/core/share.blood~s/if says.at > 0 { says.at } else { came })/came)/~a member deletes a login that this device has not heard of
member: its login is told by the save's id~app/core/share.blood~s/ \&\& !is_here(s, save, t.entries)? { t.later/ \&\& !s.open.contents.entries.any({ e => e.id == (app.call.answer(256, |mut out| mac.grants.vb_mac_unlocked_vault_accepted_id_of(s.open.unlocked, save, mut out))?.to_str() ?? "") }) { t.later/~a deletion or an agent's password
member: carried as the vault's own~app/core/auto.blood~s/, item, member: id.clone(), notes:/, item, notes:/~a member at a locked device
member: a newer package goes with the one that was opened~app/core/member.blood~s/^    if app.device.Disk.read(PENDING) == .Some(there) { \(.*\) }$/    \1/~a newer package that comes while the one before it is opened
member: a switch is timed after everything else in the record~app/core/shares.blood~s/mac.sharing.shared_entry_now(f, now, mut out)/mac.sharing.vb_mac_shared_entry(f, mut out)/~a share is turned on two devices that do not hear
member: any key, locked~app/core/auto.blood~s/x.id == id \&\& x.key == key }/x.id == id }/~a member at a locked device
member: any key, open~app/core/auto.blood~s/x.id == id \&\& x.key == key }/x.id == id }/~a member with another key
member: whoever comes is let in~app/core/auto.blood~s/m.bytes("response")?, who_may(s, o))?/m.bytes("response")?, app.pair.allowed(.None))?/~a member at an open device
member: a package at any change~app/core/auto.blood~s/^    if digest == r.digest { return }$//~a member at an open device
member: removed, and it stays~app/core/auto.blood~s/^    if !still { if app.ended.is.*$//~a member at an open device
member: up to date without a package~app/core/auto.blood~s/if r.waiting.is_empty() || !s.open.there() { return }/if !s.open.there() { return }; if r.waiting.is_empty() { r.waiting.push(("x", 9)) }/~a member at an open device
member: a name is kept beside the vault~app/core/auto.blood~s/{."id.":."\${m.id}/&${m.name}/~a member at a locked device
member: a held session goes on in another vault~app/core/auto.blood~s/(r.role == .Member || r.after == .Member || /(r.after == .Member || /~a member's session with a locked device ends without a word
member: one that says who it is is looked up in another vault~app/core/auto.blood~s/ || r.step == .MemberHello) }/) }/~a member's session with a locked device ends without a word
member: without a record its session is over~app/core/auto.blood~/^    if s.open.contents.shared.is_none() { return }$/d~a change of the sharing that comes in parts
saves: a refused restore is told as done~app/screens/backup.blood~s/^    if !good { s.sharing.busy = false; return }$//~a restored backup that the disk refuses
panel: a closed panel is a fault~app/core/filer.blood~s/^        .Cancelled => .None$/        .Cancelled => fail large.clone()/~Choose image
panel: a CSV that is still there is said to be gone~app/groups/sharing.blood~s/^            let gone = a is .Yes || before$/            let gone = true/~the CSV: asked first
panel: a backup that was not saved counts~app/groups/sharing.blood~s/^            .Cancelled => { s.sharing.said = more.clone(); s.lay_out() }$/            .Cancelled => { s.backed_up(mark)?; s.lay_out() }/~the list asks for a backup
panel: an automatic backup that failed is not said~app/groups/sharing.blood~s/s.sharing.auto_failed = !good || /s.sharing.auto_failed = false \&\& /~the page: a backup, a restore
roster: changed without the lock~app/core/beside.blood~s/^    app.device.Disk.alone(ROSTER) { if kept() is .Some(m) { let x = m; if f(mut x) { put(x) } } }$/    if kept() is .Some(m) { let x = m; if f(mut x) { put(x) } }/~the app's other writers
relay: uses are taken without the lock~app/core/relay.blood~s/^    app.device.Disk.alone(FILE) { took = take_uses_(new, own, now) }$/    took = take_uses_(new, own, now)/~the app's other writers
mine: a save for the owner goes into the vault too~app/core/locked.blood~s/if w.shared { app.inbox.MEMBER } else { "main" }/"main"/~only shared logins here
mine: Get does not find what was saved for the owner~app/core/locked.blood~s/let file = if w.shared { app.member.store_now() } else { app.quick.STORE }/let file = app.quick.STORE/~beside a vault of its own
mine: Save to is not looked at~app/screens/with_me.blood~s/s.only_shared() || s.sharing.to_shared }/s.only_shared() }/~beside a vault of its own
mine: Save to is forgotten~app/groups/sharing.blood~s/s.sharing.to_shared = app.kept_number("saveTo.shared") == .Some(1)/()/~beside a vault of its own
mine: a login of the vault is marked as shared~app/screens/way_in.blood~s/if f.shared { shared_mark(s, mut v, c) }/if !f.shared { shared_mark(s, mut v, c) }/~only shared logins here
mine: an item without a vault~app/screens/locked_forms.blood~s/if !s.at_locked_home() || !s.has_main || /if !s.at_locked_home() || /~only shared logins here
mine: a note that was not changed is sent~app/work_items.blood~s/if changes.is_empty() { s.close_form(); return }/()/~only shared logins here
mine: Leave without a word~app/screens/with_me.blood~s/.Leave => if s.sheet == (Sheet.Sharing { sheet: .AskLeave }) {/.Leave => if true {/~only shared logins here
mine: a file that is not here can be opened~app/screens/with_me.blood~s/^    let here = s.items.here == f.blob$/    let here = true/~only shared logins here
mine: the names with no check~app/groups/sharing.blood~s/.WithMe { reason, words } => if app.device.Keys.person(reason) {/.WithMe { reason: _, words } => if true {/~beside a vault of its own
mine: Search is not looked for in the names~app/screens/with_me.blood~s/ if q.is_empty() || n.lower().contains(q)\]/]/~beside a vault of its own
mine: Send code twice~app/screens/share.blood~s/if code.is_empty() || s.sharing.sending_code || /if code.is_empty() || /~Send code: the
mine: a menu that did not come is not told~app/groups/sharing.blood~s/s.version += 1; if bad { fail app.call.Fault/s.version += 1; if false { fail app.call.Fault/~Send code: the
mine: the menu is elsewhere~app/screens/share.blood~s/let y = s.h \* 0.5 + s.share_side() \* 0.5/let y = s.h * 0.5/~Send code: the
left: a phone is not asked for its time while the disk has not all~app/core/leaving.blood~s/ \&\& (s.saving() || s.locks_next()) \&\& / \&\& s.locks_next() \&\& /~Save, and the app is left
left: nor while the Lock waits~app/core/leaving.blood~s/ \&\& (s.saving() || s.locks_next()) \&\& / \&\& s.saving() \&\& /~Save, and the app is left
left: it is asked for ever~app/core/leaving.blood~/^pub fn closes(/s/ \&\& s.now < s.sharing.auto.leave.since + LEAVE_MOST }$/ }/~Save, and the app is left
leaving: it begins while the vault is open~app/core/leaving.blood~s/^    if s.open.there() { if l.away .*$//; s/pub fn leaves(s: app.App) -> bool { !s.open.there() \&\& /pub fn leaves(s: app.App) -> bool { /~it does not begin while
leaving: Android's service for a vault that is open~app/core/leaving.blood~s/pub fn leaves(s: app.App) -> bool { !s.open.there() \&\& /pub fn leaves(s: app.App) -> bool { /~it does not begin while
leaving: it begins while a job still has some of the vault~app/core/leaving.blood~s/ \&\& !s.old_waits() \&\& s.dropped.is_empty() \&\& s.none_out() }/ }/~left while the save
leaving: a disk that hangs is waited for without end~app/core/leaving.blood~s/ \&\& s.now < s.sharing.auto.leave.since + LEAVE_MOST//~left while the save
leaving: it does not wait until the others have it~app/core/leaving.blood~s/ \&\& !all_have(mut s) { return }/ \&\& false { return }/~left with a change: the vault
leaving: it has no end with nobody there~app/core/leaving.blood~s/if s.now < s.sharing.auto.leave.until \&\& !all_have/if !all_have/~left with a change and nobody
leaving: again each time for one change~app/core/leaving.blood~/^    s.sharing.auto.leave.owes = false$/d~left with a change
leaving: an iPhone begins anew as it goes to sleep~app/core/leaving.blood~s/^    s.sharing.auto.leave.rests = true$//~left with a change: the vault
leaving: a vault on one device asks for the time too~app/core/leaving.blood~s/if !more { s.sharing.auto.leave.owes = false; return }/if !more { return }/~it does not begin while
leaving: a save in the app is not told~app/saves.blood~s/if fault.is_none() \&\& then.by_person() { app.auto.changed(mut s) }//~a person's save in the app
leaving: a save made while locked is not told~app/screens/inbox.blood~s/if all.len() > s.sharing.unsynced { app.auto.changed(mut s) }//~a person's save in the app
inbox: a name is not remembered~app/core/auto.blood~s/s.sharing.auto.names.learn(r.pin, called(s, r))/false/~the Inbox says who
inbox: nobody connected is not said~app/screens/inbox.blood~s/if !watch \&\& rows.is_empty() { inbox_note(mut v, s.t("Not connected."), c) }/if rows.is_empty() { }/~the Inbox says who
tries: a piece of a code goes to another person~app/core/auto.blood~s/r.step == .Kept \&\& !elsewhere(r) \&\& (to == 0/r.step == .Kept \&\& r.role != .Member \&\& (to == 0/~a message for one of this vault
fetch: the window waits for all of it~app/flow.blood~s/if s.flow.fetch.on() || s.flow.later.is_some() { s.more = true; s.keep_link(); return true },/(),/; s/^        s.flow.opens = s.opens_first(m.log("delta")?)?$//~a first sync says
fetch: it never ends~app/core/fetching.blood~s/^    if f.ids.is_empty() { f = Fetch {}; return }$//~a first sync says
fetch: an ordinary sync is counted~app/core/fetching.blood~s/^pub const SHOWN: u64 = 50/pub const SHOWN: u64 = 1/~a first sync says
fetch: what is here already is counted~app/core/fetching.blood~s/^    for t in a { out.insert(t.clone()) }$//~a first sync says
mine: a file from another app opens a form that cannot save~app/screens/d_drops.blood~s/(s.at_locked_home() \&\& s.has_main)/s.at_locked_home()/~only shared logins here
map: what came is not handed on~app/groups/sharing.blood~s/^        .RelayMap => { app.link.Link.map_read(.*; app.host.wipe(move a) }$/        .RelayMap => app.host.wipe(move a)/~the relay map is read
refresh: a stranger gets a session~app/flow.blood~s/^    if !app.refresh.admits(s.flow.stored, pin) {$/    if false {/~a new P-256 key
refresh: nobody is asked~app/flow.blood~s/^    if s.flow.changed {$/    if false {/~a changed ML-DSA key
refresh: Cancel is not said~app/flow.blood~s/s.flow.ch.send(app.link.message("denied"))?/s.flow.ch.send(app.link.message("bye"))?/~a changed ML-DSA key
refresh: its own new pin is not written~app/core/refresh.blood~s/if changed(new, v.device, own) {/if false {/~a changed ML-DSA key
refresh: the other's is not~app/core/refresh.blood~s/if changed(new, peer, pin) {/if false {/~a changed ML-DSA key
refresh: the decoy's copy keeps the old one~app/core/refresh.blood~s/v.repin_decoy(new)?/v.repin_decoy(was)?/~a changed ML-DSA key
refresh: the decoy writes~app/core/refresh.blood~s/^    if v.decoy { return false }$//~a changed ML-DSA key
refresh: any P-256 key will do~app/core/refresh.blood~s/whole(pin) \&\& app.pair.same(kept, pin) \&\& /whole(pin) \&\& /~the rules: a pin
refresh: a half identity will do~app/core/refresh.blood~s/{ pin.len() == app.adding.WHOLE }/{ pin.len() > 0 }/~the rules: a pin
refresh: another device's key~app/core/refresh.blood~s/if !whole(pin) || !app.pair.same(pin_of(roster, id), pin) { return .None }/if !whole(pin) { return .None }/~the rules: a pin
refresh: it is not in the activity~app/flow.blood~s/^    if std.mem.replace(mut s.flow.refreshed, false) {/    if false {/~a changed ML-DSA key
mine: a copy of a shared login is a use of this vault's~app/groups/items.blood~s/ || all\[n\].file.is_some() || all\[n\].shared { return }/ || all[n].file.is_some() { return }/~beside a vault of its own
code: the vault closes with it~app/flow.blood~s/^    if s.open.there() { s.linked_again(u)?; return }$//~a third device opens
code: the link there was is lost~app/flow.blood~s/^    if s.flow.on() { s.sharing.links.push(std.mem.replace(mut s.flow, Flow.new())) }$/    s.flow.end()/~a third device opens
keypic: the picture of an export stays on the host~app/screens/d_export.blood~s/^    if x.hidden != 0 {/    if x.hidden != 0 \&\& x.host {/~an export with a picture by three
keypic: a vault on three is made to check~app/screens/key_pictures.blood~s/(s.step == .Made \&\& s.system.keys.check) }/s.step == .Made }/~an export with a picture by three
keypic: the host's name is not said~app/screens/key_pictures.blood~s/, \[s.called(l.host_name)\])/, [""])/~an export with a picture by three
keypic: the host passes nothing on~app/core/picture_link.blood~s/if l.host \&\& l.others.len() > 1 {/if false {/~three devices: a guest
keypic: only the first piece goes~app/core/picture_link.blood~s/if to < all { l.going\[0\].seq += 1; continue }//~three devices: a guest
keypic: a second picture is not taken~app/core/picture_link.blood~s/if n <= l.whole || n <= l.dropped { return }/if l.whole > 0 || n <= l.dropped { return }/~three devices: a guest
keypic: everywhere before the last guest has it~app/core/picture_link.blood~s/if !o.maker \&\& o.got < n { return }/if false { return }/~three devices: a guest
keypic: a guest that made its own is waited for~app/core/picture_link.blood~s/if !o.maker \&\& o.got < n/if o.got < n/~a device that made a picture
keypic: what is being made here is given up~app/core/picture_link.blood~s/!l.made_here \&\& !hiding \&\& l.may_make/!l.made_here \&\& l.may_make/~a device that made a picture
keypic: a guest is not told that the host is gone~app/core/picture_link.blood~s/^                    out.push(.Closed.*$//~a device that made a picture
keypic: a piece may be missing~app/core/picture_link.blood~s/number(m, "seq") != .Some(now.seq) || //~a picture that skips
keypic: pieces of two are mixed~app/core/picture_link.blood~s/if n > now.n { wipe(mut now); now.n = n; now.seq = 0 }/if n > now.n { now.n = n }/~a picture that skips
keypic: another device's name will do~app/core/picture_link.blood~s/if l.made_on.is_empty() || by != l.made_on { return }/if l.made_on.is_empty() { return }/~a picture that skips
keypic: a picture of another key is said to be here~app/core/picture_link.blood~s/if !l.on || !good || n <= l.shown/if !l.on || n <= l.shown/~a picture that skips
keypic: no end is an end~app/core/picture_link.blood~s/ || !(whole || is_false(m, "last"))//~a picture that skips
keypic: left before all have it~app/screens/key_pictures.blood~s/^pub fn App.key_waits(s: App) -> bool { .*$/pub fn App.key_waits(_s: App) -> bool { false }/~the screens while a picture
keypic: an earlier picture takes a later one's place~app/core/picture_link.blood~s/ || n <= l.shown { return false }/ { return false }/~the screens while a picture
keypic: the code's words stay in their fields~app/screens/key_pictures.blood~s/^                    s.typed\[PHRASE\].wipe()$//~the screens while a picture
keypic: a JPEG is called a PNG~app/screens/key_pictures.blood~s/else { ".jpg" }/else { ".png" }/~the screens while a picture
keypic: the check of the other device is not kept~app/screens/key_pictures.blood~s/^    s.key_is_kept()?$/    s.stop()/~the screens while a picture
keypic: the device it came to can change it~app/screens/key_pictures.blood~s/if s.on_shared_key() { s.sharing.pics.live.makes() != 0 }/if s.on_shared_key() { true }/~the screens while a picture
keypic: the choice stays when the host is gone~app/screens/key_pictures.blood~s/if !made \&\& s.screen == .EmergencyPicture/if made \&\& s.screen == .EmergencyPicture/~the host is gone before
keypic: the sessions close with the setup~app/screens/key_pictures.blood~s/^    s.sharing.pics.live = app.picture_link.begin/    let _ = app.picture_link.begin/~the host is gone before
keypic: a picture is offered without a key~app/screens/key_pictures.blood~s/s.step == .Setup \&\& s.sharing.pics.live.on }$/s.step == .Setup }/~messages that do not belong: no form
code: the older link stays beside the new~app/flow.blood~s/if s.flow.turn == .Linked \&\& s.flow.peer == peer { s.flow.ch.gives_way(); s.hang_up("bye") }/if false { s.flow.ch.gives_way(); s.hang_up("bye") }/~linked by an older link
code: opened with a key it is shown too~app/groups/sharing.blood~s/s.screen == .Unlocked \&\& !s.by_key \&\& /s.screen == .Unlocked \&\& /~opened with its key
code: the foot says one way for all~app/screens/devices.blood~s/if all.all({ x => x.2 == way }) {/if all.len() > 0 || way.is_empty() {/~line: one way said once
get: the size of the store tells how many sites there are~app/core/quick.blood~s/recent, 16 - sites % 16, mut out/recent, 0, mut out/~counted without a point
round: a later share is written over~app/core/stored.blood~s/if std.bytes.eq(d.mark, mark_of(blob)) { return .None }/return .None/~a vault on two devices gets its third
unlock: not noted~app/work.blood~s/if how is .Other { s.unlock_event() }/if false { s.unlock_event() }/~a vault on two devices gets its third
round: with no chance an order that tells~app/core/stored.blood~s/catch { _ => { app.places.even(); return false } }/catch { _ => break }/~with no random order
round: what changed is waited for by itself~app/core/stored.blood~s/if !app.device.again(f, body(n.bytes)) { good = false }/if !app.device.again(f, body(n.bytes)) || !app.device.Disk.settled("slots") { good = false }/~a save writes every slot once
round: the last wait is forgotten~app/core/stored.blood~s/^    if !app.device.Disk.settled("slots") { good = false }$//~with no random order
round: two at once~app/core/stored.blood~s/app.device.Disk.alone(WRITING) { done = try write_held(new) }/done = try write_held(new)/~two saves at once
round: what would not be read again is written~app/core/stored.blood~s/^    keys.reads_back(s, slot, .*$//~what would not be read again
round: what is not checked yet of an older epoch stops every save~app/core/stored.blood~s/(if wrote == now { wrote } else { .None })/wrote/~what would not be read again
round: it is read again, and nobody looks at what it says~app/core/stored.blood~s/^    if !same { fail unwritten() }$//~what would not be read again
round: the box is newer than the slots~app/core/session.blood~/^    let _ = o.told(mut x.decoy)$/{h;d}; /^    try { o.round(/{p;x}~after any unlock
soon: a slot keeps the rights it had~app/core/device.blood~s/bytes, name.starts_with("slots\/"))/bytes, false)/~a file that lies elsewhere too
round: a new vault and its decoy apart~app/core/keys.blood~s/let _ = a.stored.saved_with(.Some(d.sealed()?))?/a.stored.save()?; d.save()?/~a new vault and its decoy
setup: what comes before the roster is refused~app/core/pair.blood~s/^        if !waits || .*$/        return .Some(move m)/~a host that passes on
setup: what came before the roster is forgotten~app/core/pair.blood~s/^    if hears \&\& !s.early.is_empty() { .*$//~a host that passes on
get: its store is made again for nothing~app/core/quick.blood~s/if now == w.had \&\& there(STORE) \&\& there(DECOY)/if false/~a new login is one round
get: what changed is not in its store~app/core/quick.blood~s/if now == w.had \&\& there(STORE) \&\& there(DECOY)/if !w.had.is_empty()/~a new login is one round
scan: export asks once it is locked~app/screens/d_export.blood~s/^    s.ask_to_scan("export")$//~Export and Add device say it
scan: Add device asks once it is locked~app/screens/adding.blood~s/^    s.ask_to_scan("add")$//~Export and Add device say it
scan: the page comes over a picture that is read~app/screens/scan_asks.blood~s/ || s.is_reading() || s.in_flow()/ || s.in_flow()/~two devices, both locked, with a session
scan: an ask before its code ends at once~app/screens/scan_asks.blood~s/^    if !s.items.scans.ahead.is_empty() .*$//~Export and Add device say it
round: the decoy has one of its own~app/core/session.blood~s/^    try { o.round(std.mem.replace(mut x.decoy.new, .None), x, now)? }/    if move std.mem.replace(mut x.decoy.new, .None) is .Some(d) { app.stored.write_all([move d])? }; try { o.round(.None, x, now)? }/~a save writes every slot once
round: only what changed is written~app/core/stored.blood~s/if !own { if app.device.Disk.read(f)/if false { if app.device.Disk.read(f)/~a save writes every slot once
round: the use of a new login has one of its own~app/saves.blood~s/if then is .Form { id, .. } { s.use_now(id);/if then is .Form { id, .. } { for e in s.uses_to_share("") { all.push(e.clone()) } }; if false { let id = \"\";/~a new login is one round
lock: it writes though nothing is new~app/jobs.blood~s/if o.owes || !o.stored.recent_is_kept() {/if true {/~with nothing new a Lock writes no slot
lock: what a disk refused is not tried again~app/core/stored.blood~s/let .Some(d) = s.on_disk else { return false }/let .Some(d) = s.on_disk else { return true }/~a new login is one round
soon: a file's rights are lost~app/core/device.blood~s/if mode != 384 { std.os.fchmod/if false { std.os.fchmod/~a file that lies elsewhere too
last session: the files after a round are left as they were~app/core/stored.blood~s/^    after()$//~leave the files beside the slots alike
last session: the log and the roster too~app/core/stored.blood~s/^    for f in app.places.AMONG { files.push(f.clone()) }$//~leave the files beside the slots alike
last session: another vault's moves no time~app/core/beside.blood~s/^            m.set_num("seen", now)$//~leave the files beside the slots alike
last session: another vault's keeps the count~app/core/beside.blood~s/^            m.drop("news")$//~leave the files beside the slots alike
last session: the time moves with no tags~app/core/beside.blood~s/ || number(m, "from") == 0 || / || /~or one that nobody noted a time for
last session: the help that was read is left as it was~app/core/places.blood~/^pub const AMONG/s/, "main.help-done.json"\]/, "main\/main.log"]/~leave the files beside the slots alike
last session: the box is not written again~app/core/places.blood~/^pub const AMONG/s/"main.activity.bin"/"main\/main.log"/~leave the files beside the slots alike
last session: the list of taken saves is the newest~app/core/inbox.blood~s/^    app.stored.level()$//~leave the files beside the slots alike
last session: an unlock writes the main vault's file anew~app/core/places.blood~s/app.device.Disk.read(name) == .Some(bytes.to_vec()) || put/put/~leave the files beside the slots alike
last session: a refused save counts as told~app/core/session.blood~s/^fn Open.untold(mut o: Open) .*/fn Open.untold(mut _o: Open) { }/~takes nothing from the decoy
last session: the roster keeps its own time~app/core/places.blood~s/"main.roster.json", "main.done.json", "main.alone.bin", "passkeys.json"/"main\/done.json", "main\/done.json", "main\/alone.bin", "passkeys.json"/~have one time
soon: a name that was left stops it~app/core/device.blood~s/if code != std.os.EEXIST { fail/if true { fail/~a file that lies elsewhere too
shown first: the other device waits for this disk~app/saves.blood~s/^    if s.open.there() \&\& s.open.unlocked == o.unlocked { s.tell_unread() }$//~a change is shown here
told first: many records in one part are opened by the window~app/flow.blood~s/{ parts.len() > 1 || .* > 16 }$/{ parts.len() > 1 }/~a change of many parts, or of many
told first: many parts go before their order is known~app/flow.blood~s/^        if s.tells_unread \&\& is_long(all)? {.*$//~a change of many parts, or of many
told first: many parts wait for the disk~app/saves.blood~s/^        s.tell_read()$//~a change of many parts, or of many
told first: the other device waits until it is read here~app/saves.blood~s/^    o.stops = s.own_linked()$//~has a change before it is read here
told first: what brings nothing is read and written~app/flow.blood~s/if m.has("n") || s.refused || s.log_version() != was { s.came = \(.*\) }$/s.came = \1/~brings nothing new
told first: a refused disk is not tried again~app/flow.blood~s/if m.has("n") || s.refused || s.log_version() != was/if m.has("n") || s.log_version() != was/~brings nothing new
asked once: it asks again before it was answered~app/flow.blood~s/^    if s.flow.sketches.asked > 0 \&\& .*$//~on a slow line a device asks once
asked once: first words go for every link~app/flow.blood~s/ \&\& s.flow.made == s.links_made { try/ { try/~two links with one device for a moment
asked once: both links are answered~app/flow.blood~s/if !s.flow.sketches.heard \&\& s.answered.contains(s.flow.peer) {/if false {/~two links with one device for a moment
asked once: the second link is never answered~app/flow.blood~s/ \&\& s.now < s.flow.put_off_at + 2 { return false }/ { return false }/~two links with one device for a moment
log sketch: what the disk refused is said to be here~app/core/auto.blood~s/if opened(s) \&\& (s.refused || s.saving()) { return }/if opened(s) \&\& s.saving() { return }/~a disk that refuses: a locked device
shown first: it is said to be here before the disk has it~app/flow.blood~s/^    if s.refused || s.saving() || s.came.is_some() || s.reads_after || s.flow.early.any() || s.todo.any({ d =>.*$//~a device shows what came
shown first: the window writes for the agent~app/screens/d_ssh.blood~s/^    let _ = s.start(.App, .Agent { .*$/    let _ = app.ssh.keep(s.open)/~the window's own thread writes nothing
shown first: a use is a whole save~app/saves.blood~s/^    if then is .Used {$/    if false {/~the window's own thread writes nothing
shown first: Get's store is made anew for each use~app/saves.blood~s/^    if s.quick_of == before .*$//~the window's own thread writes nothing
shown first: what is owed is not written at Lock~app/jobs.blood~s/if o.owes || !o/if !o/~what the log has and the disk has not
shown first: Get's store does not wait for the agent's list~app/work.blood~s/^    if s.system.ssh.of != s.open.version { return }$//~Get's store waits for the agent's list
shown first: a use moves one on without the other~app/saves.blood~s/^    if s.quick_of == before \&\& s.system.ssh.of == before {/    if s.quick_of == before {/~Get's store waits for the agent's list
round: what an earlier session left is a round of its own~app/work.blood~/^    \/\/ What an earlier session left/,+1s/s.uses_to_share("")/[]/~a session makes the same saves
waits: of few it goes alone and first~app/flow.blood~s/^    if few { return if waits.is_empty() .*$/    if few { let o: Vec<Vec<u8>> = []; for own in [true, false] { for x in app.link.read(all[0])?.raws("records") { if waits.contains(x) == own { o.push(of_records([x.clone()])) } } }; return o }/~what waits for the owner goes to another device behind
waits: of many parts it goes first~app/flow.blood~s/^    for i in 0..5u64 {$/    for i in [WAITS_LAST, 0, 1, 2, 3] {/~what waits for the owner goes to another device behind
opened beside: the window opens them all~app/core/aside.blood~s/^const IN_A_TURN: u64 = 12$/const IN_A_TURN: u64 = 100000/~many logins that come at once
opened beside: what is behind them goes first~app/flow.blood~s/^    if s.flow.later.is_some() \&\& s.runs(s.flow.opens) { return false }$//~many logins that come at once
opened beside: a reading in between is not seen~app/jobs.blood~s/{ id != 0 \&\& s.last_read > id }/{ false }/~many logins that come at once
parts that came: what is made here after them is taken for the other's~app/flow.blood~s/^    defer s.note_theirs()$//; s/^    if t != "delta" { s.note_theirs() }$//~a change goes over an open link at once
both retire: it is sent at once~app/flow.blood~s/ \&\& only_retired(parts)? { s.flow.has/ \&\& false { s.flow.has/~what both devices retire for the same change
both retire: it is never sent~app/flow.blood~s/^    if s.now < s.flow.sketches.moved + RETIRED_WAITS { return false }$/    return false/~what both devices retire for the same change
both retire: what the person settled waits too~app/flow.blood~s/^        if !s.settles \&\& s.flow.ch/        if s.flow.ch/~what the person settles is told at once
both retire: who was synced with is written in the middle~app/groups/sharing.blood~s/^            if s.is_coming() { s.synced_after.*$//~what comes in many changes, one behind
both retire: what is lacking is not asked meanwhile~app/flow.blood~s/ \&\& s.now < s.flow.sketches.moved + OVER { return }/ { return }/~does not keep a device from asking
both retire: records wait too~app/flow.blood~s/{ if !app.link.read(p)?.raws("records").is_empty() { return false } }; true }$/{ let _ = p }; true }/~what comes in many changes, one behind
a long frame is silence~app/flow.blood~s/^    if brought < s.flow.brought.count .*$//~bytes that arrive keep a link
a ping that is taken is a sign of life~app/flow.blood~s/^pub const ALIVE: u64 = 2000$/pub const ALIVE: u64 = 1/~bytes that arrive keep a link
bytes keep a link for ever~app/flow.blood~s/ || now >= heard.at + NO_FRAME }$/ }/~bytes that arrive keep a link
a link that gives way drops all~app/core/link.blood~s/if is_log(m.t) { m.wipe() }/if true { m.wipe() }/~a link that gives way to a newer one
a link that gives way says all that waits~app/core/link.blood~s/if is_log(m.t) { m.wipe() }/if false { m.wipe() }/~a link that gives way to a newer one
long change: what is retired goes first to everybody~app/flow.blood~s/^        if i == 1 \&\& !first {.*$//; s/^    if first { for m in gone/    if true { for m in gone/~a change of many parts: behind each
long change: what is deleted goes with the records~app/flow.blood~s/^        return std.num.max(got, 0).to_u64()$/        return if got == 1 { 0u64 } else { std.num.max(got, 0).to_u64() }/~a change of a few records: all but the activity
long change: whatever is retired goes in at once~app/core/aside.blood~s/^    if entries.is_empty() \&\& saves.is_empty() { return/    if true { return/~parts in the order of the log, and the link
long change: a save that was settled is not kept for the end~app/core/aside.blood~s/^    for d in saves { let _ = app.beside.apply(log, vault, d)? }$//~a save that was settled and its login deleted
long change: it is read between the parts~app/flow.blood~s/^pub fn App.is_half(s: App) -> bool {.*$/pub fn App.is_half(_s: App) -> bool { false }/~a save that was settled and its login deleted
long change: nobody asks when it is quiet~app/core/aside.blood~s/^    if e.asked == 0 || e.brought { .Ask } else/    if e.asked == 0 || e.brought { .No } else/~a save that was settled and its login deleted
long change: what came to a locked device goes in as it is~app/core/beside.blood~s/app.aside.of_inbox(unlocked, s.log, rest)?/rest/~a locked device has the first part
long change: a whole one that came to a locked device counts as cut~app/core/aside.blood~s/^    if entries.is_some() { rest } else { delta.to_vec() }$/    rest/~a long change came whole while the vault was locked
long change: a locked device sends it in the order of the log~app/flow.blood~s/^    if parts.len() < 2 || late.is_empty() .*$/    if true { return parts.to_vec() }/~a locked device sends what is retired behind
long change: marked parts are read at once~app/core/aside.blood~s/^    if more == LOCKED { e.unread = true }$//~a locked device sends its parts marked
long change: another message ends a marked run~app/core/aside.blood~s/^fn Early.goes_on(e: Early) -> bool { e.marked ||/fn Early.goes_on(e: Early) -> bool {/~says more follow and sends something else
long change: slow parts are asked for~app/core/aside.blood~s/^    if e.goes_on() || e.asked != 0/    if e.asked != 0/~marked parts that come slowly
long change: whatever comes after a question ends it~app/core/aside.blood~s/^    if e.asked == 0 || e.brought { .Ask }/    if e.asked == 0 { .Ask }/~parts that say nothing of those behind them
long change: half a minute counts from the question~app/core/aside.blood~s/^    let since = std.num.max(e.at, e.asked)$/    let since = e.asked/~marked parts that come slowly
long change: any message ends it~app/core/aside.blood~s/ \&\& is_behind(t) }$/ }/~parts that say nothing of those behind them
long change: a vault not read yet sends in the order of the log~app/flow.blood~s/if !first { return retired_behind(all, waits, most)? } }$/if !first { return all } }/~a vault that is not read yet sends
long change: a vault not read yet marks its parts as one that is~app/flow.blood~s/{ app.aside.OPEN } else { app.aside.LOCKED } }$/{ app.aside.OPEN } else { app.aside.OPEN } }/~a vault that is not read yet sends
long change: which part is the last is not heard~app/core/aside.blood~s/^    app.link.one(m, "last") || e.counted/    e.counted/~a locked device sends its parts marked
aside: not in a session~app/core/auto.blood~s/^    let rest = app.aside.take(mut s, delta)?$/    let rest = delta.clone()/~a change that comes from another device before its login
waits: in no order while the log is not read~app/flow.blood~s/^    if parts.len() > 1 \&\& app.session.log_size(.*$/    if true { return those }/~what waits for the owner goes to another device behind
waits: a locked device sends it among the rest~app/flow.blood~s/{ if late.contains(x) { end.push/{ if false { end.push/~a locked device sends a few records in one delta
waits: a locked device sends it in no order~app/core/auto.blood~s/^    app.retired_behind(parts, app.beside.unsure(parts)?, most)?$/    parts.to_vec()/~a locked device sends a few records in one delta
waits: a locked device does not know what waited~app/core/beside.blood~s/came.contains(id) || tags.contains(tag_of_record(id))/came.contains(id)/~a locked device sends the smallest first
waits: the tags of what waits go before the newest~app/core/beside.blood~s/^    let out: Vec<str> = \[\]$/    let out: Vec<str> = [tag_of_record(p.record) for p in c.pending]/~what waits for the owner has its tag
waits: a locked device does not know what came since~app/core/beside.blood~s/came.contains(id) || tags.contains(tag_of_record(id))/tags.contains(tag_of_record(id))/~a locked device sends the smallest first
aside: not over a link~app/flow.blood~s/let rest = app.aside.take(mut s, d)?$/let rest = d.clone()/~a change that comes from another device before its login
aside: not at the unlock~app/core/beside.blood~s/let (rest, apart) = app.aside.parted(unlocked, \(delta_of.*\))?$/let (rest, apart): (Vec<u8>, Vec<Vec<u8>>) = (\1, [])/~a change that comes from another device before its login
aside: the file goes with the first save~app/core/beside.blood~s/if apart.is_empty() { .Some(b) } else { .None }$/.Some(b)/~a change that comes from another device before its login
aside: what the file has is not looked at again~app/core/aside.blood~s/if !std.mem.replace(mut s.sharing.aside.looked, true) {/if false {/~a change that comes from another device before its login
aside: one that is over stays~app/core/aside.blood~s/^        if over.contains(id) { continue }$//~a change whose login comes later
aside: the time of its reading stays~app/core/beside.blood~/^    \/\/ Read whether it counts or not: each/,/^}/s/^    app.places.even()$//~what waits beside the vault for its login is read
aside: one session reads it and the other does not~app/core/beside.blood~/^pub fn left_apart/,/^}/s/^    let .Some(b) = app.device.Disk.read(INBOX_LOG) else { return .None }$/    if !is_main(o.stored) { return .None }; let .Some(b) = app.device.Disk.read(INBOX_LOG) else { return .None }/~what waits beside the vault for its login is read
aside: the time of its own reading stays~app/core/aside.blood~/^fn lay/,/^}/s/^    app.places.even()$//~what waits beside the vault for its login is read
aside: the file goes with more in it than were looked at~app/core/aside.blood~s/{ s.sharing.aside.more = true; break }/{ break }/~more changes than are looked at at once
aside: the file stays for good~app/core/aside.blood~s/ { app.beside.drop_inbox_log(b); app.places.even() }/ { let _ = b }/~a change that comes from another device before its login
aside: the file goes though the disk refused~app/core/aside.blood~s/if !s.refused \&\& !s.open.behind {/if true {/~what waits beside the vault for its login stays
aside: they join at once~app/core/aside.blood~s/if waits.contains(id) { go.push/if true { go.push/~a change that comes from another device before its login
L
if [ $# -gt 2 ]; then grep -- "$3" "$to/list" > "$to/some"; mv "$to/some" "$to/list"; fi
rm -f "$to"/part? "$to"/out?; touch "$to/part0" "$to/part1" "$to/part2"
n=0
while IFS= read -r line; do printf '%s\n' "$line" >> "$to/part$((n % 3))"; n=$((n + 1)); done < "$to/list"
one() {
    k=$1; ws=$to/ws$k; rm -rf "$ws"; mkdir -p "$ws"
    # All of it but the core as it was gathered, and what the compiler keeps.
    for f in "$from"/*; do case ${f##*/} in ports) ;; *) cp -R "$f" "$ws/";; esac; done
    while IFS='~' read -r what file how test; do
        cp "$ws/$file" "$to/keep$k"
        sed "$how" "$to/keep$k" > "$ws/$file"
        if cmp -s "$to/keep$k" "$ws/$file"; then echo "NOT BROKEN  $what"; continue; fi
        out=$(cd "$ws" && blood test app -k "$test" --skip-tag slow 2>&1)
        if echo "$out" | grep -qE 'refused=[1-9]'; then echo "DOES NOT BUILD  $what"; echo "$out" | grep rejected | head -2
        elif echo "$out" | grep -qE 'failed=[1-9]'; then echo "caught  $what"
        else echo "MISSED  $what"; fi
        cp "$to/keep$k" "$ws/$file"
    done < "$to/part$k"
}
one 0 > "$to/out0" & one 1 > "$to/out1" & one 2 > "$to/out2" & wait
cat "$to"/out?
rm -f "$to"/part? "$to"/keep?
! grep -vq '^caught' "$to"/out?
