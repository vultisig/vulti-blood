#!/bin/sh
# Does a test notice? Each line breaks one thing in a copy of the workspace, by a
# sed on one file; the test it names must then fail. In three copies at once.
#   broken.sh <folder made by workspace.sh> <folder for the copies> [only lines with this]
# All of them: about two minutes on 4 cores.
set -u
from=$(cd "$1" && pwd); mkdir -p "$2"; to=$(cd "$2" && pwd)
"$(dirname "$0")/../../scripts/compiler.sh" broken || exit 2
# Blood keeps some 90 MB for each folder it has seen and never lets it go: a cache of its own, which goes at the end.
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 BLOOD_CACHE_DIR=$to/cache
trap 'rm -rf "$to/cache" "$to"/ws?' EXIT
cat > "$to/list" <<'L'
what a locked device left keeps the time of its reading~app/core/lockbox.blood~s/^    app.places.even()$//~what the locked device left is read
the secret field is a plain box~app/screens/fields.blood~s/if s.secure_now(at) \&\& masks \&\& !lines {/if false {/~a login's page
a hidden value stays in its store~app/state.blood~s/s.unfit = ""; if s.seen is .Some(cell) { cell.clear() } }/s.unfit = "" }/~a login's page masks
a password is shown unasked~app/screens/entry.blood~s/let masked = hidden \&\& s.reveal != key/let masked = false/~a login's page
the row tells the password~app/screens/list.blood~s/else { "$one, $two" }$/else { "$one, ${e.password}" }/~the list: recent
two different names are taken~app/state.blood~s/(!create || s.names_same())/true/~add a vault
a short passphrase is taken~app/core/keys.blood~s/if n < emergency.MIN_PASSPHRASE { return .Some(.Short) }//~the code's passphrase
the vault's name as its passphrase~app/core/keys.blood~s/if same_name(passphrase, name) { return .Some(.Name) }//~the code's passphrase
the code is kept after leaving~app/state.blood~/zeroize(mut s.code)/,+1d~the key screens
a check without a picture~app/state.blood~s/if s.step == .Picture \&\& s.picture.is_some()/if s.step == .Picture/~the key screens
the vault is written before the checks~app/core/keys.blood~/^pub fn alone(/s/needs {/needs { app.device.Disk,/; s/^    a.stored.share = with$/    a.stored.share = with; let _ = app.device.Disk.write("slots\/early", [1])/~made, saved
a wrong name opens nothing~app/core/stored.blood~s/^    let other = load(decoy_slot, name)?/    let other = load(slot, name)?/~made, saved
a login is not written~app/core/stored.blood~s/^    if !round(new) { fail unwritten() }$/    let _ = new/~made, saved
lock leaves the vault open~app/jobs.blood~/^        .Close { open, unsaved } =>/,/^        }/s/^            o.end()$//~a save beside the window
DELETE in any case~app/state.blood~s/== "DELETE"/!= ""/~settings: Delete
a letter's tile opens nothing~app/state.blood~s/s.letter = if s.letter == letter { "" } else { letter }/s.letter = ""/~a long list
all rows are drawn at once~app/screens/list.blood~s/for i in at.first..std.num.min(at.end, s.lines.len())/for i in 0..s.lines.len()/~a long list
a plural is not looked up~app/core/words.blood~s/if t is .Some(x) { x } else { plain(en) }/plain(en)/~another language
a code of another level is not read~app/core/qr.blood~s/for k in 0..32 {/for k in 24..32 {/~a code as Core Image makes one
letters are counted in pairs of 46~app/core/qr.blood~s/LETTERS.byte(x \/ 45)/LETTERS.byte(x \/ 46)/~a code as Core Image makes one
digits lose their noughts~app/core/qr.blood~s/if k >= 2 { out.push/if x >= 10 { out.push/~a code as Core Image makes one
a part that is cut off is taken~app/core/qr.blood~s/if at + n > 8 \* b.len() { return .None }/if at + n > 8 * b.len() { return .Some(0) }/~a code as Core Image makes one
the code's mask is wrong~app/core/qr.blood~s/4 => (x \/ 3 + y \/ 2)/4 => (x \/ 2 + y \/ 2)/~a code of another
the key's picture has no large one~app/state.blood~s/ || (s.screen == .EmergencyPicture \&\& s.picture.is_some())) }$/) }/~the key screens
quitting leaves the copied password~app/state.blood~s/c.forget_copied(); c.quit()/c.quit()/~the window closes
a stranger's answer is taken~app/core/refresh.blood~s/^    id != 0 \&\& id != v.device .*$/    true/~a stranger gets no finish
a change made while another comes is lost~app/flow.blood~s/if all_told { s.flow.told = s.log_version() }/s.flow.told = s.log_version()/~a second device
the new device keeps nothing~app/core/adding.blood~s/^    a.stored.save()?$//~a second device
the old share stays~app/core/keychange.blood~s/^    s.change(share, roster, before, waiting)$/    app.call.end(share)/~a second device
a frame that was changed is taken~app/core/link.blood~s/let plain = app.call.bytes(64 + sealed.len(), .*$/let plain = sealed.clone()/~raw sealed frames
a raw frame that was changed is taken~app/core/link.blood~s/let plain = app.call.bytes(64 + f.len(), .*$/let plain = f[1..].to_vec()/~a run that is left
a raw frame before there is a session is taken~app/core/link.blood~s/if c.session == 0 { fail bad("raw frame") }/if c.session == 0 { continue }/~a raw frame before there is a session
bytes that no field names are passed over~app/core/link.blood~s/{ if !rest.is_empty() { fail bad("raw frame") }; return m }/{ return m }/~what a raw frame holds
the big bytes may be any field's~app/core/link.blood~s/if k.is_empty() || k == "t" || m.has(k) {/if k.is_empty() {/~what a raw frame holds
a device from before raw frames gets them~app/core/link.blood~s/c.raw = one(m, "raw");/c.raw = true;/~what the other side reads
packed ones go to who reads none~app/core/link.blood~s/c.packs = c.raw \&\& one(m, "pack")/c.packs = c.raw/~what the other side reads
a file goes before a change~app/core/link.blood~s/let first = try { Option<Out>.Some(if c.waits.is_empty() {/let first = try { Option<Out>.Some(if !c.files.is_empty() {/~two queues
what waits goes to a device that is removed~app/flow.blood~s/^    if s.flow.ch.holds() \&\& .*$//~what waits for a device
a link over several ways keeps what was for a device that is removed~app/core/link.blood~s/ || c.many.any({ x => x.link.waits() }) }/ }/~what a link keeps for the next way
a device that is removed joins again~app/core/auto.blood~s/let done = id != 0 \&\& s.flow.peer == id \&\& app/let done = app/~a way that comes from a device
a link seeks its next way from a place of its own~app/core/auto.blood~s/let seekers = book(mut s)/let seekers = if s.open.there() { app.addresses.of_vault(s.open.stored) } else { app.addresses.beside() }/~a link seeks its next way
a session is named before its keys are proved~app/core/auto.blood~s/^    if !c.stands() { return }$//; s/let pin = c.peer() catch { app.call.Fault { .. } => return }/let pin = c.peer() catch { app.call.Fault { .. } => [] }/; s/if roster.any({ r => app.pair.same(r, x.0) })/if x.0.is_empty() || roster.any({ r => app.pair.same(r, x.0) })/~the network is told which sessions
a session by a code is named before its keys are proved~app/core/auto.blood~s/{ if c.session != 0 { out.push/{ if c.there() { out.push/~two whose code was just scanned
a share's session is named~app/core/auto.blood~s/^    for r in s.sharing.finishing { for x in r.sides { stood(mut out, x.ch) } }$/    stood(mut out, s.sharing.share.side.ch); stood(mut out, s.sharing.joining.side.ch)/~two whose code was just scanned
a session is named whoever it is with~app/core/auto.blood~s/if roster.any({ r => app.pair.same(r, x.0) }) { out/if true { out/~the network is told which sessions
two that opened by a code stay on one way~app/flow.blood~/^    s\.more_ways()?$/d~two that opened by a code
a way that brings a long message is taken for dead~app/core/lanes.blood~/Link\.came(/d~a long message on a slow way
of two links with one device both stay~app/core/auto.blood~s/^    doubled(mut s)$//~both devices dial at one moment
of two links without a name both stay~app/core/auto.blood~s/^    if dialled_twice(mut s) { return }$//~both devices dial at one moment and no link
of two links without a name the one that the higher number dialled stays~app/core/auto.blood~s/s.open.stored.device < a.0)$/s.open.stored.device > a.0)/~of two links without a name the one
of two links without a name each side keeps what it dialled~app/core/auto.blood~s/(a.0, s.open.stored.device < a.0)$/(a.0, true)/~both devices dial at one moment and no link
of two links with a released device one is ended here as well~app/core/link.blood~s/c.blood = one(m, "p"); if c.blood {/c.blood = true; if one(m, "p") {/~a released device says no p
of two links with a released device the wrong one may be ended~app/flow.blood~s/ \&\& f.ch.blood \&\& / \&\& /~both dial at one moment and the other is a released
a new login's use does not go with it~app/core/uses.blood~s/^    if !coming.is_empty() { live.insert(coming.clone()) }$//~a login that was used here
a device from before gets packed parts~app/core/adding.blood~s/^    a.packed = m.yes(.*$/    a.packed = true/~a new device gets a long log in packed parts
the new device is believed before all has gone~app/core/adding.blood~s/^    if a.packed \&\& !a.parts.is_empty() { fail .*$//~pairing blocks reject
the vault goes before the last part~app/core/adding.blood~s/^    if a.part_at == a.parts.len() {$/    if a.part_at + 1 == a.parts.len() {/~a new device gets a long log in packed parts
a saved login waits for the record of uses~app/flow.blood~s/^    if few { return if waits.is_empty() { small_first(.*$/    if few { return all }/~a change of a few records: all but the activity
one vault of a device sends a record fewer than its other~app/work.blood~/^fn App.uses_to_share(/a\    if s.open.stored.decoy { return [] }~a login that is added, changed, used and deleted
what an answer hid is asked for after two seconds~app/flow.blood~s/(!through \&\& s.now </(s.now </~an answer that ends with another fingerprint
it asks before it has answered~app/flow.blood~s/s.flow.sketches.sent = !s.flow.sketches.heard;/s.flow.sketches.sent = false;/~an answer that ends with another fingerprint
what is on its way counts as hidden~app/flow.blood~s/^            s.flow.sketches.through = !s.flow.sketches.next$/            s.flow.sketches.through = true/~an answer that ends with another fingerprint
it is asked again for every fingerprint~app/flow.blood~s/asked == 0 \&\& (answered || s.flow.sketches.next) {/asked == 0 {/~an answer that ends with another fingerprint
the answer to one before counts for the last~app/flow.blood~s/s.flow.sketches.asked == 0 \&\& (answered/(answered/~an answer that ends with another fingerprint
what is retired goes with the activity~app/flow.blood~s/^    let out: Vec<Vec<u8>> = \[m.whole()\]$/    let g = m.raw("retired") ?? []; m.set("retired", std.bytes.of_str("{}")); let out: Vec<Vec<u8>> = [m.whole()]; m.set("retired", g); m.set("records", std.bytes.of_str("[]")); out.push(m.whole())/~a change of a few records: all but the activity
an unlock ends a handshake~app/core/auto.blood~s/^        if goes_through(us, r) {.*$//~an unlock while two devices
a device that the vault has no more goes through an unlock~app/core/auto.blood~s/ \&\& (r.peer == 0 || id_of(o, r.pin) == r.peer)$//; s/^    if r.open { if own(s) is .Some(now) .*$//~an unlock while two devices
a session begun for one vault goes on for another~app/core/auto.blood~s/if now.mark != o.mark || id_of(now, r.pin)/if id_of(now, r.pin)/~while two devices shake hands
a lock leaves the handshake~app/core/auto.blood~s/^    let us = if !paused \&\& now_open \&\& .*$/    let us = own(s)/~while two devices shake hands
the open vault's list is not asked before the first word~app/core/auto.blood~s/^    if r.open { if own(s) is .Some(now) .*$//~an unlock while two devices
who woke believes the session of before~app/core/auto.blood~s/ \&\& !slept_through(r) {/ {/~this device slept and woke
who woke believes the link of before~app/core/auto.blood~s/ \&\& !s.has_slept(id) {/ {/~this device slept and woke
who woke waits for the road's own pace~app/core/auto.blood~s/ || waits || woke, dial)/ || waits, dial)/~this device slept and woke
a session that lived through the sleep is replaced~app/core/auto.blood~s/ \&\& r.before == .Some(r.ch.got) }/ \&\& r.before is .Some(_) }/~this device slept and woke
a link that lived through the sleep is replaced~app/flow.blood~s/ \&\& f.before == .Some(f.ch.got) }/ \&\& f.before is .Some(_) }/~this device slept and woke
an open device is turned away by a locked one~app/core/auto.blood~s/^    h.yes("turn")$//~an open device connects to a locked one
one that is not open begins where nobody said it may~app/core/auto.blood~s/ || !m.yes("turn") { return false }/ { return false }/~an open device at a locked one: where it says
one that is not open begins with another device's number~app/core/auto.blood~s/id == 0 || app.beside.number(m, "device") != id.to_u64() ||/id == 0 ||/~an open device at a locked one: where it says
one that is not open begins for another vault~app/core/auto.blood~s/ || (m.maybe("mark") ?? "") != o.mark { return 0 }/ { return 0 }/~an open device at a locked one: where it says
one goes on as the guest by another rule~app/core/auto.blood~s/^    if opened(s) || !r.host ||/    if s.open.there() || !r.host ||/~a device whose main vault is not open
one that is not open exchanges by another rule~app/core/auto.blood~s/^    if s.open.there() \&\& !opened(s) \&\& !m.yes("unlocked") {$/    if false {/~a device whose main vault is not open and a locked one
one that is not open serves what it has not~app/core/auto.blood~s/^            if opened(s) { serve(mut s, mut r, m)? }/            if s.open.there() { serve(mut s, mut r, m)? }/~a device whose main vault is not open and a locked one
one that is not open says where the others are by another book~app/core/auto.blood~s/^    if s.open.there() \&\& !opened(s) \&\& s.sharing.auto.book_of == .*{ s.sharing.auto.book.say(mut m, to) } else { \(.*\) }$/    \1/~a device whose main vault is not open and a locked one
one that is not open forgets where the others say they are~app/core/auto.blood~s/^        if mains(s) is .Some(o) { s.sharing.auto.book.heard(.*$//~a device whose main vault is not open and a locked one
half a code is heard out by another list~app/core/auto.blood~s/ else if mains(s) is .Some(o) { id_of(o, r.pin) } else { 0 }$/ else { 0 }/~a device whose main vault is not open and a locked one
a device of the main vault is not let in~app/core/auto.blood~s/^    if s.open.there() \&\& !opened(s) { if mains(s) is .*$//~a device whose main vault is not open
who may still have a session is asked by another rule~app/core/auto.blood~s/^    if mains(s) is .Some(o) { id_of(o, r.pin) != 0 } else { false }$/    if own(s) is .Some(o) { id_of(o, r.pin) != 0 } else { false }/~a device whose main vault is not open
whose activity is here is said by another number~app/core/auto.blood~s/^    let .Some(o) = mains(s) else { return \[\] }$/    let .Some(o) = own(s) else { return [] }/~a device whose main vault is not open
another device's activity is kept by another list~app/core/auto.blood~/^fn box_came/,/^}/s/= mains(s) else/= own(s) else/~a device whose main vault is not open
whose files are offered is said by another list~app/core/auto.blood~/^fn offer_files/,/^}/s/= mains(s) else/= own(s) else/~a device whose main vault is not open
the log that sessions go by is another one~app/core/auto.blood~/^fn log_here(/,/^}/s/if opened(s) {/if s.open.there() {/~what a log holds is said as a sketch
the log beside the vault is read for each session~app/core/auto.blood~s/^    if s.sharing.auto.copy_of != s.open.unlocked { copy_goes/    if true { copy_goes/~what a log holds is said as a sketch
the log's fingerprint is another one's~app/core/auto.blood~/^fn log_fp(/,/^}/s/if !opened(s) {/if !s.open.there() {/~what a log holds is said as a sketch
where there is no log beside the vault it is looked for again and again~app/core/auto.blood~s/^    if s.sharing.auto.copy_of != s.open.unlocked { copy_goes/    if s.sharing.auto.copy_of != s.open.unlocked || s.sharing.auto.copy == 0 { copy_goes/~where there is no log beside the vault
what came is said at once by another rule~app/core/auto.blood~s/^            if r.ch.held { r.looked_at = 0 }$/            if r.ch.held \&\& !s.open.there() { r.looked_at = 0 }/~what a log holds is said as a sketch
the fingerprint of an open log is an old one~app/core/auto.blood~s/ \&\& x.1 == at { return x.2.clone() }/ { return x.2.clone() }/~an open device takes records from a locked one
a locked device says later what it has now~app/core/auto.blood~s/^            if r.ch.held { r.looked_at = 0 }$//~an open device has records that a locked one lacks
what a sketch hid never comes out~app/core/auto.blood~s/^    if r.listed_for.contains(both) { return }$/    if r.held_seq < u64.MAX { return }/~what a log holds is said as a sketch
all the ids go again and again~app/core/auto.blood~s/^    r.listed_for.push(move both)$//~what a log holds is said as a sketch
a sketch goes to one that does not read it~app/core/auto.blood~s/ else if r.ch.held \&\& r.said is .None/ else if r.said is .None/~a device whose main vault is not open
a member is told of the log~app/core/auto.blood~s/^    if r.role == .Member { member_says/    if r.role == .Member \&\& m.t() != "log_sketch" { member_says/; s/^            let ours = .*$/            let ours = true/~a member that says what a log holds
an open device takes an open one for its guest~app/core/auto.blood~s/opened(s) \&\& !m.yes("unlocked") \&\& r.peer != 0/opened(s) \&\& r.peer != 0/~an open device that came to another
an open device takes another number for its guest's~app/core/auto.blood~s/ \&\& app.beside.number(m, "device") == r.peer.to_u64() \&\& / \&\& /; s/^    if id == 0 || its != id.to_u64() { over(mut r); return }$//~an open device that came to another
an open device answers what is no guest's hello~app/core/auto.blood~s/if begins { said_hello(mut s, mut r, m)? } else { over(mut r) }/said_hello(mut s, mut r, m)?/~an open device that came to another
who woke waits for the other's dial~app/core/auto.blood~s/^\(fn just_woke.*; \)at != 0 .*$/\1false }/~this device woke, with the higher number
who opened the vault waits for the other's dial~app/core/auto.blood~s/at != 0 \&\& s.now <= at + JUST/false/~a vault that was opened a moment ago
it never waits for the other's dial~app/core/auto.blood~s/at != 0 \&\& s.now <= at + JUST/at != 0/~a vault that was opened a moment ago
a code asked for waits for somebody else's word~app/work.blood~s/^    if s.has_word() \&\& !s.saving() .*$//; s/s.has_word() || //g~Get on a locked device asks
a question that nobody has answered lets the loop rest~app/work.blood~s/ || s.is_owed()//~a question that nobody has answered
a deleted login is news of its uses for ever~app/core/uses.blood~s/if live.contains(id) { own.push/if true { own.push/~a login that was used here
the code tells its text~app/screens/joining.blood~s/app.look.code(mut v, qr, s.t("Vulti code"), s.code_side(), c)/app.look.code(mut v, qr, qr, s.code_side(), c)/~a code for another
Get shows the password~app/screens/way_in.blood~s/f.password, true, c)/f.password, false, c)/~Get while locked
what Get found stays~app/state.blood~s/if at == GET .*$//~Get while locked
a refused save says nothing~app/screens/d_help.blood~s/if s.error.is_empty() { return }/if s.error.is_empty() || s.sheet != .None { return }/~a save that is refused
an error on the list is not told~app/screens/d_help.blood~s/if s.error.is_empty() { return }/if s.error.is_empty() || s.path.is_empty() { return }/~what went wrong is one alert
whole: what the secret store refuses is dropped~app/core/typed.blood~s/^        if holds(c, text) { return true }$/        let _ = took(c, text); return true/~typed: a value is held
whole: a value that is held can be typed into~app/core/typed.blood~s/^    if t.held { return false }$//~typed: a value is held
whole: a copy that was not made says it is done~app/state.blood~s/if !app.typed.holds(clip, t) {/if false {/~a value the block cannot
whole: an empty text is revealed~app/state.blood~s/if app.typed.holds(cell, t) {/if true {/~a value the block cannot
whole: a long paste is dropped in silence~app/core/typed.blood~s/if !took(c, x) { return false }/let _ = took(c, x)/~a paste that is too long
whole: a username is saved from its field~app/work.blood~s/if !s.untouched(USER, before.username) {/if true {/~a login, opened in its form
whole: other sites are cleaned unasked~app/work.blood~s/if e.host != before.host || .*{ e.alt/if true { e.alt/~a login, opened in its form
whole: a title is saved from its field~app/work_items.blood~s/else if !s.untouched(SITE, it.title) {/else {/~every kind of item, every
layout: a setup screen lies at the top left~app/screens/way_in.blood~s/min_h: high, gap, align: .Center/min_h: high, gap, align: .Start/~a screen's column, and a sheet
layout: Save scrolls out of view~app/screens/entry.blood~s/h: if height > 0.0 { .Fill } else { .Hug }, max_h: if phone { most - 84.0 } else { most - SHEET_TOP - SHEET_END }, /h: .Hug, /~a form is a sheet
layout: what is over the list is not counted~app/state.blood~s/ + s.over_list() + if s.shows_health()/ + if s.shows_health()/~the pill
idle: the vault never locks by itself~app/core/autolock.blood~s/!flow \&\& idle > .*$/false }/~the idle lock
idle: an ask holds it open for ever~app/core/autolock.blood~s/if ask { AFTER + ASK }/if ask { idle }/~the idle lock
idle: a grant does not hold it off~app/state.blood~s/^    if s.system.grant.is_some() { return }$//~the idle lock
idle: the tick counts as somebody~app/state.blood~s/msg is .Tick || //~the idle lock
a full disk holds the vault open~app/jobs.blood~s/try { o.stored.save()? } catch { _ => lost = unsaved }/o.stored.save()?/~a disk that refuses: the vault locks
closing the window leaves it open~app/state.blood~s/if s.open.there() { s.todo.push(.Lock) } else { s.end_found() }$/s.end_found()/~the window closes
closing the window ends the agent~app/state.blood~s/if !app.system.stays(s) { c.forget_copied(); c.quit() }/c.forget_copied(); c.quit()/~the window closes
the Mac sleeps before it is locked~app/work.blood~s/^                s\.lock()$/                s.todo.push(.Lock)/;s/^                s\.all_gone()$//~the Mac sleeps
the Mac sleeps while a job has the keys~app/work.blood~s/^                s\.all_gone()$//~the Mac sleeps
a job that is done rings nobody~app/jobs.blood~s/^        ui_shell.bell.ring(bell)$//~two threads take every job
one question left takes them all~app/jobs.blood~s/s.asks.retain { a => a.n != n }/s.asks = []/~what the system is asked
one question left is not told~app/jobs.blood~/^pub fn App.unask/,/^}/s/s.left_asks.push(a.ticket)/()/~what the system is asked
Quick Look stays when its page is left~app/screens/files.blood~s/^    if s.items.looking .*unask.*$//~Quick Look: Back closes
throttle: a keychain that does not answer allows~app/core/throttle.blood~s/^const UNKNOWN: u64 = 60/const UNKNOWN: u64 = 0/~throttle: a clock or a keychain
a second try makes a second login~app/saves.blood~s/if fault.is_some() { if here { now_an_edit(mut s, id) } }/if fault.is_some() { }/~a save that is refused
a helper that asks rings nobody~app/screens/d_sockets.blood~s/^    ui_shell.bell.ring(d.with_mutex.*$//~an ask and its reply
an open door keeps the window busy~app/screens/d_work.blood~s/ \&\& !s.belled//~a window with a bell
layout: Get is as wide as a page's button~app/screens/look.blood~s/.Get => (std.num.max(96.0, words + 52.0), 60.0)/.Get => (WIDE, 60.0)/~every screen fits
layout: the home screen does not scroll~app/screens/way_in.blood~/^    \/\/ As high as the window/,/min_h: high, gap: 20/s/v.scroll("page"/v.col("page"/~every screen fits
in the decoy, Delete vault leaves the others~app/work.blood~s/^            let all = s.open.stored.decoy$/            let all = false/~Delete vault in the decoy: every
in the decoy, what waits for the vault stays~app/core/stored.blood~s/^    for n in waiting .*$//~Delete vault in the decoy: every
in the decoy, the files stay~app/core/stored.blood~s/^    for n in blobs .*$//~Delete vault in the decoy: every
in the decoy, a deletion that failed is said to be done~app/core/stored.blood~s/^    if still { fail unwritten() }$//~Delete vault in the decoy that the disk
Delete vault takes the other vaults too~app/work.blood~s/^            let all = s.open.stored.decoy$/            let all = true/~Delete vault: that vault goes
a deleted vault leaves one slot more~app/core/stored.blood~s/\.Some(there) => if there { let _ = try filler() }/.Some(_) => { let _ = try filler() }/~Delete vault: that vault goes
what was copied stays in the app after Lock~app/state.blood~s/^    if s.clip is .Some(cell) { cell.clear() }$//~a login's page masks
a question is not left at Cancel~app/jobs.blood~s/if a.ticket != 0 { s.left_asks.push(a.ticket) }/if a.ticket != 0 { }/~what the system is asked
an object in use is refused, not waited for~app/mac/patient.blood~s/.Busy => { rest(); .*$/.Busy => return false,/~an object in use
Lock ends nothing that a job may use~app/jobs.blood~s/^    if s.old_waits() .*$//~Lock while a job
a cancelled job's answer lands~app/jobs.blood~s/if !wanted {/if false {/~opened beside
an agent's fill to a helper no browser started~app/screens/d_browser.blood~s/"agent-fill" => if from_browser {/"agent-fill" => if true {/~an agent's fill only
the words sought where the app was started~app/main.blood~s/if end == 0 { "words" } else { "${t\[0..end\]}\/words" }/"words"/~the words come from the bundle
the pack of the languages is not looked for~app/main.blood~s/try { std.sys.Fs.read("$folder.pack")? } catch { _ => return app.words.Words.english() }/return app.words.Words.english()/~the words come from the bundle
the open vault's + has no Secret key~app/screens/menus.blood~s/add_kinds(s, mut out, \[\], \[\])/add_kinds(s, mut out, [], [item.SECRET])/~a key made on this Mac goes with its item
a site's page takes a row's place for its entry's~app/screens/entry.blood~s/^            let row = all\[i\].0$/            let row = i/~a site with two accounts
the gallery waits for something to wake it~app/work.blood~s/ || thumbs_due(s) || / || /~the gallery comes on by a press
the home is as high as the window, whatever stands over it~app/screens/way_in.blood~s/^    let high = s.h$/    let high = v.vp().h/~a lost key is said over every screen
browser: a device with shared logins alone has no vault~app/screens/d_work.blood~s/let has = s.gets() || open/let has = s.has_main || open/~a browser beside a device that has shared logins alone
browser: the logins shared with this device are not looked at~app/core/browse.blood~s/for file in \[app.quick.STORE.clone(), app.member.STORE.clone()\]/for file in [app.quick.STORE.clone()]/~a browser beside a device that has shared logins alone
browser: a save for the owner stays in this device's inbox~app/core/browse.blood~s/if shared { for_the_owner(e, host, now)?; return .Saved }/let _ = shared/~a browser beside a device that has shared logins alone
browser: what came while locked is not taken first~app/core/browse.blood~s/^    if l.what != .Ask { app.fill.take_waiting() }$//~have what the other device saved meanwhile
AutoFill: what came while locked is not taken first~app/core/fill.blood~s/^    let _ = app.brought.refresh()$//~have what the other device saved meanwhile
AutoFill: the logins shared with this device are not looked at~app/core/fill.blood~s/for l in move find_in(app.member.STORE, q)?/for l in move find_in("nothing", q)?/~a browser beside a device that has shared logins alone
a code on a page beside other things is not read~app/core/files.blood~s/let t = clean ?? on_a_page(mut p)?/let t = clean?/~a code on a page is read
a revealed value stays after the login has another~app/state.blood~s/^    s.reveal_again()$//~that is revealed is the
a revealed value stays when its login has gone~app/state.blood~s/else { s.hide(); return }/else { return }/~a login that is revealed and goes
the list behind Settings takes the sheet's width~app/state.blood~s/std.num.min(COLUMN, s.w - 2.0 \* s.aside())/std.num.min(COLUMN, s.page_wide() - 2.0 * s.aside())/~the list behind Settings
hung disk: the vault is ended under a save that is out~app/jobs.blood~s/if s.old_waits() \&\& !s.saving() {/if s.old_waits() {/~a save that hangs at any of its files
hung disk: a refusal after Lock is not told~app/saves.blood~s/^    if !s.open.there() \&\& fault.is_some() \&\& then.by_person() .*$//~a save that hangs at any of its files
hung disk: a round that is given up keeps its times~app/saves.blood~s/^    if s.cut \&\& .*$//~a round that is given up
hung disk: the times wait behind the call that is out~app/saves.blood~s/^\(    if s\.cut .*\) \&\& !Worker\.stuck() {/\1 {/~a round that is given up
hung disk: what the app notes of a sync is told as the person's~app/groups/sharing.blood~s/s.change(\[e.twin()\], .Told { n: 0 })/s.change([e.twin()], .Nothing)/~a round that is given up
full disk: what is lost at Lock is not told~app/jobs.blood~s/catch { _ => lost = unsaved }/catch { _ => () }/~a disk that refuses: the vault locks
full disk: the app's own saves are told of~app/saves.blood~s/| .Sharing { then: .Again { .. } } => false, _ => true }/| .Sharing { then: .Again { .. } } => true, _ => true }/~a save that the disk refused, and room again
full disk: another save begins while a Lock waits~app/work.blood~s/if d is .Lock { return s.open.there() }/let _ = d/~while a Lock waits for a save
full disk: Lock waits for ever in its turn~app/work.blood~s/ \&\& !(todo is .Lock \&\& s.lock_late())//~a disk that does not answer
full disk: the vault goes on loan twice~app/work.blood~s/^    if !s.saving() {$/    if true {/~a disk that does not answer
systems: the Mac's words on each of them~app/core/words.blood~s/if w.os != .Mac {/if false {/~as a screen reader and the Tab key have them
systems: Linux has an SSH agent in the menu bar~app/screens/d_ssh.blood~s/^    if !s.words.os.agent() { return }$//~as a screen reader and the Tab key have them
systems: Windows has Safari's extension~app/screens/d_browsers.blood~s/if os.apple() { told_row/if true { told_row/~as a screen reader and the Tab key have them
systems: a phone has the browsers' extension~app/screens/d_browsers.blood~s/^        if os.phone() { return }$//~as a screen reader and the Tab key have them
systems: a key made in this Mac, on Android~app/screens/d_ssh.blood~s/if s.words.os.agent() { app.titled/if true { app.titled/~a key made on this Mac goes with its item
systems: the Mac's keychain on Linux~app/core/os.blood~s/^    ("This device's keychain can't.*$/    ("no such text", [SAME, SAME, SAME, SAME])/~a lost key is said over every screen
systems: the Mac's keys on Windows~app/core/words.blood~s/return w.os.keys(w.stands(w.os.says(en)))/return w.stands(w.os.says(en))/~on each system
systems: the count of what waits says this Mac~app/core/words.blood~s/^    let en = w.os.says(mac)$/    let en = mac/~each system's words
systems: Linux asks for a fingerprint~app/core/words.blood~s/if w.os == .Linux {/if false {/~each system's words
systems: Linux's sheet of browsers is System Settings'~app/screens/d_help.blood~s/} else if w.os.computer() { Topic.Chrome.panels(w) }/} else if false { Topic.Chrome.panels(w) }/~every help sheet
systems: Passwords' export on Windows~app/screens/d_help.blood~s/if w.os.apple() { \[(w.with("In Passwords/if true { [(w.with("In Passwords/~every help sheet
English whatever the person speaks~app/main.blood~s/app.words.pick(if end < t.len() { t\[end + 1..\].clone() } else { "" })/"en"/~the words come from the bundle
traditional Chinese taken for simplified~app/core/words.blood~s/ \&\& place != "TW" \&\& place != "HK" \&\& place != "MO"//~the first of the person's languages
released: a vault takes the other one's colour~app/core/released.blood~s/if p.colour(p.other()?) == colour || /if /~a released store with two vaults
a test run on the released app's network~app/core/way_out.blood~s/^pub const TESTS: str = .*/pub const TESTS: str = "_vulti._tcp"/~a program over a test folder
a test run on the real app's port~app/core/way_out.blood~s/parse_u16(port ?? "") ?? 0/parse_u16(port ?? "") ?? 47823/~a program over a test folder
a living app's socket is taken~shell/ui_shell/door.blood~s/if (try std.sys.Fs.lock(fd, .ExclusiveNonBlocking)) is .Ok(_) {/if true {/~a socket that another process
a taken socket is not said~app/screens/d_sockets.blood~s/, .Err(e) => if e.code == std.os.EADDRINUSE { note_taken(d) } }/, .Err(_) => () }/~a socket that another process
a taken SSH socket is not said~app/screens/d_sockets.blood~s/.Err(e) => { if e.code == std.os.EADDRINUSE { note_taken(d) }; return }/.Err(_) => return/~a socket that another process
the first app's keychain items~app/core/own_name.blood~s/"org.vulti.blood.screens.shared"/"org.vulti.blood.shared"/~no name is the first
another app's group~app/core/own_name.blood~s/dot > 0 \&\& g\[dot + 1..\] == SHARED/dot > 0/~no name is the first
it starts in any bundle~app/core/own_name.blood~s/{ i == ID }/{ true }/~no name is the first
a stranger at the door~shell/ui_shell/door.blood~s/if d.check.allows(raw) {/if true {/~a stranger is closed unread
a check that was refused counts as yes~app/screens/d_work.blood~s/else if !x.yes { fail_with("Cancelled") }/else if false { fail_with("Cancelled") }/~a check that is refused
no check is asked~app/core/browse.blood~s/if !app.device.Keys.person(l.reason) { return Seen {} }//~each after one check
two checks at once~app/screens/d_work.blood~s/^    if s.system.looking != 0 { return }$//~one check at a time
a save after the lock~app/screens/d_work.blood~s/if !open { return fail_with("Not saved") }//~a lock while the person
a card's PIN is told~app/screens/d_browser.blood~s/cvv: own_of(it, "cvv")/cvv: own_of(it, "pin")/~each after one check
a passkey, item or retired login is edited~app/screens/d_browser.blood~s/if e.deleted || e.retired_at != 0 || e.file.is_some() || e.item.is_some() || e.passkey.is_some() { continue }//~which logins a page changes
a page of a look-alike host~app/screens/d_browser.blood~s/if (sites.rules.site_of_login(at) ?? "") != key { continue }/if !at.contains(key) { continue }/~which logins a page changes
the code's secret goes out~app/screens/d_browser.blood~s/o.text("code", c.text)/o.text("code", t.secret)/~a login for the page
a second frame before the answer~app/screens/d_sockets.blood~s/let rests = lines\[i\].ask != 0 \&\& lines\[i\].out.is_empty()/let rests = false/; s/if l.ask != 0 { return .Open }//~the second is read only after
a frame of any length~app/screens/d_sockets.blood~s/else { n <= MOST } }/else { true } }/~what is no frame
a page's text as a reason~app/screens/d_browser.blood~s/if why == k { r.reason/if !why.is_empty() { r.reason/~each request
the sheet comes up without end~app/screens/d_agent.blood~s/^const MOST_CLOSED: u64 = 3/const MOST_CLOSED: u64 = 300/~after three sheets
a forward window for a question counts as the person's~app/screens/d_agent.blood~s/if s.system.asking.is_none() { s.system.closed.times = 0 }/s.system.closed.times = 0/~after three sheets
Allow works at once~app/screens/d_agent.blood~s/^const MOMENT: u64 = 2/const MOMENT: u64 = 0/~an agent asks for access
a login that is not on the sheet is ticked~app/screens/d_agent.blood~s/for l in all { if l.0 == id { if s.system/for l in all { if true { if s.system/~an agent asks for access
closing the sheet is no answer~app/screens/d_agent.blood~s/if a.since != 0 \&\& !sheet_up(s) { answer_agent(mut s, .None) }//~after three sheets
nothing asks for the turn that says no~app/screens/d_agent.blood~s/return if a.since != 0 { !sheet_up(s) } else/return if a.since != 0 { false } else/~after three sheets
Allow does not wake~app/main.blood~s/^    if app.system.answers_soon(s) { return true }$//~an agent asks for access
a full history takes one more~app/core/agent_host.blood~s/^    n > HISTORY$/    false/~a full history
the lock is not told~app/groups/system.blood~s/s.system.lapsed = true;//~a lock while the access sheet
the access has no end~app/screens/d_agent.blood~s/if s.now \* 1000 >= g.until_ms/if false/~a full history
a question over another sheet~app/screens/d_agent.blood~s/if a.since == 0 \&\& s.sheet == .None \&\& /if a.since == 0 \&\& /~a question waits
the agent's save drops the rest of the login~app/core/agent_host.blood~s/let e = l.entry(a\[1\]) ?? { return no("failed") }/let e = vault.entry.Entry { id: a[1].clone() }/~an agent sorts logins
the person's no is a yes~app/screens/d_agent.blood~s/if w.0 == 1 { "1" } else { "0" }/if true { "1" } else { "0" }/~a password goes to a site
more is shown as at risk before the report~app/screens/d_agent.blood~s/\&\& says_risk(s.system.messages\[0\].1) { break }/\&\& false { break }/~a question waits
the agent is told a login's password as its notes~app/core/agent_host.blood~s/^        word(mut b, e.notes)$/        word(mut b, e.password)/~an agent asks for access
an agent's access is not said~app/screens/list.blood~s/^        app.system.draw_banner(s, mut v, c)$//~way to stop it
the agent's door takes the browser's helper~app/screens/d_sockets.blood~s|programs/vulti-mcp|programs/vulti-native-host|~the doors are in the folder
the doors of a test's folder are the real app's~app/screens/d_sockets.blood~s|^    if !at.starts_with("/") .*$|    let at = app.own_name.folder(at)|~the doors are in the folder
a test's folder takes the real Safari door~app/screens/d_sockets.blood~s/if at != own || !group/if !group/~the doors are in the folder
an SSH signature with nobody asked~app/screens/d_ssh.blood~s/if !app.device.Keys.person(reason) { return .Signed { n, signature: \[\] } }//~a key made on this Mac
another device's signature with nobody asked~app/screens/d_ssh.blood~/let no: SshAnswer = .Cosigned/,+1s/if !app.device.Keys.person(reason) { return no }//~two devices sign together
the asker's person is not asked~app/screens/d_ssh.blood~/let no: SshAnswer = .Begun/,+1s/if !app.device.Keys.person(reason) { return no }//~two devices sign together
Sign once allows 15 minutes~app/screens/d_ssh.blood~s/keep: how == .Allow/keep: true/~two devices sign together
an allowance outlives the lock~app/groups/system.blood~s/ end_all_allowed(mut s); close_bots/ close_bots/~allowed for 15 minutes
an allowance has no end~app/screens/d_ssh.blood~s/a.until <= now/false/~allowed for 15 minutes
an allowance for one device is for all~app/screens/d_ssh.blood~s/a.from != ask.from ||//~allowed for 15 minutes
an ask is answered too late~app/screens/d_ssh.blood~s/ || s.now >= ask.at + ASK_FOR//~two devices sign together
an ask waits for ever~app/screens/d_ssh.blood~s/if s.now >= w.at + ASK_FOR { late/if false { late/~two devices sign together
an ask sent again shows again~app/screens/d_ssh.blood~s/if x.0 == id { return .None }//~an ask that is not whole
two asks for one key~app/screens/d_ssh.blood~s/if w.key_id == q.key.key_id { out = true }//~two devices sign together
a key that was not saved stays~app/screens/d_ssh.blood~s/if m.here { s.system.ssh.drop.push(m.blob) } }$/}/~a key made on this Mac:
a deleted item's key stays~app/screens/d_ssh.blood~s/if blob is .Some(b) { s.system.ssh.drop.push(b.clone()) }//~a key made on this Mac goes
another device's key is offered~app/core/ssh.blood~s/if !two \&\& signer != device_signer(me) { continue }//~a key made on this Mac goes
ssh's length is read little end first~app/screens/d_sockets.blood~s/if from != .Ssh { return 4 + std/if true { return 4 + std/~SSH agent's socket
Esc takes the help's (?) away too~app/groups/system.blood~s/if got \&\& has_help(s, t)/if has_help(s, t)/~a help sheet at every size
a help sheet comes at every start~app/screens/d_help.blood~s/if s.system.help.seen.contains(t) || !has_help(s, t) { return }/if !has_help(s, t) { return }/~the two sheets that show themselves
a page's link opens anything~app/core/help.blood~s/if to.starts_with("https:\/\/") { .Site/if true { .Site/~a line's bold
the help names a switch that is not here~app/core/help.blood~s/if t.contains(NOT_HERE) { .None } else { .Some(t) }/.Some(t)/~the help speaks of no switch
help that is half there is shown~app/core/help.blood~s/id: t.get("id")?.own()?, group: t.get("group")?.own()?, title: t.get("title")?.own()?/id: t.get("id")?.own()?, group: t.get("group")?.own()?, title: ""/~help.json is read whole
the extension's folder keeps what was added~app/core/extension.blood~s/if same(had, files) { return false }/if had.len() >= files.len() { return false }/~the extension's two copies
Firefox gets Chrome's manifest~app/core/extension.blood~s/if name == "key" || name == "background"/if name == "background"/~the extension's two copies
another extension may talk to the helper~app/core/extension.blood~s/o.push_byte('a' + h\[i\] \/ 16)/o.push_byte('b' + h[i] \/ 17)/~the extension's two copies
the switch says on when macOS refused~app/screens/d_ssh.blood~s/on }).yes() { return }/on }).yes() { }/~the menu bar has Vulti
an error is not said~app/screens/d_help.blood~s/^    draw_error(s, mut v, c)$//~what went wrong is one alert
throttle: the person is asked first~app/work.blood~s/^fn App.look_up(\(.*\)needs { /fn App.look_up(\1needs { app.device.Keys, /; s/^    if wait > 0 {$/    if wait > 0 \&\& !app.device.Keys.person("") {/~the sixth miss
throttle: a find gives the misses back~app/core/throttle.blood~s/^    if found { s.finds =/    if found { s.misses = MISS_CAP }; if found { s.finds =/~five misses
throttle: a restart refills~app/core/throttle.blood~s/^    if now >= s.at {$/    if now < s.at { return State { at: now } }; if now >= s.at {/~five misses
throttle: a lookup is not counted~app/work.blood~s/^    app.throttle.record(.*$//~the sixth miss
throttle: each refusal is recorded~app/core/throttle.blood~s/{ return false } }$/{ () } }/~a refusal is recorded
keyboard: a phone's plain fields take their keys themselves~app/state.blood~s/^    if s.words.os.phone() { return true }$//~on an iPhone every field
partial: the right key on a vault without its slots is told to open the matching vault~app/screens/restore.blood~s/^        if s.partial \&\& !s.open.there() .*//~a vault whose file is here and
partial: its own backup is taken for an update of it~app/screens/restore.blood~s/^    let same = !s.partial \&\& /    let same = /~a vault whose file is here and
twin: saves of another vault are taken for this one's~app/core/places.blood~s/ || app.device.given_whole("$g\/vault.bin", 65536)? != mine {/ {/~what was saved beside a vault that had lost
twin: what is in the vault comes once more~app/core/inbox.blood~s/^    let held = done_list()$/    let held: Vec<str> = []/~what was saved beside a vault that had lost
twin: a member's save comes as the vault's own~app/core/inbox.blood~s/let what = if end == "meta" { meta.clone() } else/let what: Option<Vec<u8>> = if end == "meta" { .None } else/~what was saved beside a vault that had lost
twin: nobody looks for them~app/groups/sharing.blood~s/^            if app.inbox.from_twin() > 0 .*$//~what was saved beside a vault that had lost
partial: a vault that is whole is told from one without slots by nothing~app/core/stored.blood~s/{ all.is_empty() } else { false }) }$/{ true } else { false }) }/~a vault whose file is here and
left: a page loses the room of its picture, and its place~app/screens/pictures.blood~s/^    s.items.pictures.rooms = rooms$//~pictures: a phone's file page that is left
first start: the system's folder is made over a vault whose folder went~app/core/places.blood~s/^    if !group.is_empty() { for all in .*//~an iPhone whose own folder has gone
first start: a new phone is left without the system's folder~app/core/places.blood~s/^    let _ = try std.sys.Fs.make_dir_all(over)$//~an iPhone that never had it
first start: the system's folder is made though its Library has gone~app/core/places.blood~s/ || !app.device.is_folder(own\[.*\]) { return }/ { return }/~an iPhone whose own folder has gone
throttle: a clock that says No is taken for the start of time~app/core/throttle.blood~s/^    if !(clock is .Text { .. }) { return .None }$/    if !(clock is .Text { .. }) { return .Some(0.0) }/~a clock that says No
throttle: an iPhone has no clock~app/core/phone_lookups.blood~s/^        .Boot => .*/        .Boot => .Some(.Text { text: "1" })/~an iPhone gives lookups back
throttle: the count in the folder is forgotten~app/core/throttle.blood~s/^    let a = read(old)?$/    let a = State { at: now }/~the count that an iPhone
throttle: the count in the folder is joined again and again~app/core/phone_lookups.blood~s/!(try { std.os.unlink(at)?; true } catch { _ => false })/false/~the count that an iPhone
get: what is found stays on a locked device that nobody touches~app/state.blood~s/^    if !s.open.there() { if s.shows_found() .*/    if !s.open.there() { return }/~what Get found on a locked
get: nothing looks whether a locked device is touched~app/state.blood~s/^        .LookIdle => s.look_idle = .*/        .LookIdle => s.look_idle = s.open.there(),/~what Get found on a locked
get: what is found stays at sleep and at the lock screen~app/work.blood~s/{ s.end_found(); s.leave_unlock(); return }/{ s.leave_unlock(); return }/~what Get found on a locked
left: an open phone never counts the time before in which nobody touched it~app/state.blood~s/^    s.left_idle = std.num.min(idle.*/    s.left_idle = 0/~how long a vault was left
left: what comes from another device begins the quarter of an hour anew~app/state.blood~s/^    s.left_idle = std.num.min(idle, (s.now - std.num.min(s.opened_at, /    s.left_idle = std.num.min(idle, (s.now - std.num.min(std.num.max(s.synced_at, s.opened_at), /~how long a vault was left
left: what was uncovered stays on a phone that is left~app/state.blood~s/^    s.cover_secrets()$/    s.reveal = "x"/~a phone that is left
left: the vault's name stays in its field on a phone that is left~app/state.blood~s/^    for i in .NAME, AGAIN, PHRASE, PHRASE_AGAIN. .*//~a phone that is left
left: a phone that is left locks only without the time before~app/state.blood~s/gone.saturating_add(if s.is_left { s.left_idle } else { 0 })/gone/~how long a vault was left
left: a phone that comes back goes on as one that is left~app/state.blood~s/^    if std.mem.replace(mut s.is_left, false) .*//~how long a vault was left
get: a form goes with what was found~app/state.blood~s/^    empty(mut s.fields\[GET\])$/&; s.close_form()/~what was typed into a form over
get: nobody is told that what was found is gone~app/state.blood~/^pub fn App.end_found/,/^}/s/^    s.version += 1$//~what Get found is off the picture
get: a window that closes over a locked vault keeps what was found~app/state.blood~s/{ s.todo.push(.Lock) } else { s.end_found() }/{ s.todo.push(.Lock) }/~what Get found is off the picture
copies: a key that could not be read back counts as saved~app/screens/way_in.blood~s/^    if !checked { s.picture_error = UNCHECKED; .*$//~a copy of the key that could not be read back
first start: the system's folder is made over a vault whose folder went~app/core/places.blood~s/^    if !group.is_empty() { for all in .*//~an iPhone whose own folder has gone
first start: a new phone is left without the system's folder~app/core/places.blood~s/^    let _ = try std.sys.Fs.make_dir_all(over)$//~an iPhone that never had it
first start: the system's folder is made though its Library has gone~app/core/places.blood~s/ || !app.device.is_folder(own\[.*\]) { return }/ { return }/~an iPhone whose own folder has gone
throttle: what is no state is taken as none left~app/core/throttle.blood~s/number(d, "at")? }/number(d, "at") ?? 0.0 }/~what the AutoFill
bots: codes go to a login whose row said none~app/core/bots.blood~s/if l.coded { if e.totp/if true { if e.totp/~a bot asks: the person
bots: the codes are of one period later~app/core/bots.blood~s/let first = app.code_now(t, now) ?? { return false }/let first = app.code_now(t, now + 30) ?? { return false }/~a change grant answers
bots: a repeated answer says the time of the first~app/core/bots.blood~s/^    b.push_str(",\\"now\\":$now}")$/    b.push_str(",\\"now\\":1766700100}")/~a change grant answers
bots: the codes end early~app/core/bots.blood~s/^const CODES_AHEAD: u64 = 300/const CODES_AHEAD: u64 = 240/~a change grant answers
bots: the sheet does not say that codes go too~app/screens/d_bots.blood~s/^        if codes {$/        if false {/~a change grant answers
asks: a login is known by its site alone~app/core/code_asks.blood~s/.Some(sites.clean(raw)) }/app.browse.site(raw) }/~a member's ask for a login on a subdomain
asks: a locked device gives the first login's code~app/core/quick.blood~s/quick_store_code_finish(s, host,/quick_store_code_finish(s, app.browse.site(host) ?? host,/~a member's ask for a login on a subdomain
asks: a login that is not shared is answered~app/screens/member_codes.blood~s/if ids.contains(s.open.contents.entries\[at\[k\]\].id) {/if true {/~the owner's sheet: Share
asks: a site's only login is not listed by it~app/core/auto.blood~s/ \&\& l.0 != site { out.push/ \&\& l.0 == site { out.push/~the login that an ask is for
bots: a person's device asks as a bot does~app/screens/d_bots.blood~s/if !all.members\[k\].agent { return .None }//~a bot asks: declined
bots: what is always available is asked for too~app/screens/d_bots.blood~s/all.members\[k\].ask \&\& !open.contains(e.id)/all.members[k].ask/~a bot asks: the person
bots: more than 50 logins are taken~app/core/bots.blood~s/ || v.len() > MOST_LOGINS { return .None }/ { return .None }/~a bot's asks: the limits
bots: more than ten asks in an hour~app/core/bots.blood~s/^const PER_HOUR: u64 = 10/const PER_HOUR: u64 = 11/~a bot's asks: the limits
bots: an ask stays open~app/core/bots.blood~s/now >= p.at + LIFETIME/now > p.at + LIFETIME/~a bot's asks: the limits
bots: two asks of one bot~app/core/bots.blood~s/if p.member == who.id { old.push/if false { old.push/~a bot's asks: the limits
bots: a bot ends another's ask~app/core/bots.blood~s/if m.pending\[at\].member == from {/if true {/~an ask ends when its own
bots: its words may turn the text round~app/core/bots.blood~s/if !bad { out.push/if true { out.push/~a bot's words
bots: given without a check~app/screens/d_bots.blood~s/if !yes || !s.open.there() { return }/if !s.open.there() { return }/~a bot asks: declined
bots: what was not ticked is given~app/core/bots.blood~s/^        if !ids.contains(l.id) { continue }$//~a bot asks: the person
bots: what changed meanwhile is given~app/screens/d_bots.blood~s/for l in who.logins { if a.ids.contains(l.id) { still.push/for l in s.system.bots.model.pending[i].logins { if a.ids.contains(l.id) { still.push/~a bot asks: declined
bots: a grant without an end~app/core/bots.blood~s/^    let until = now + time \* 60$/    let until = now + LONGEST/~a bot asks: the person
bots: a sheet that is closed comes again~app/screens/d_bots.blood~s/s.system.bots.aside.push(s.system.bots.shown.clone())//~a bot asks: declined
bots: an ask outlives the lock~app/screens/d_bots.blood~s/^    s.system.bots.model.locked()$//~a bot asks: declined
bots: an ask is over by the lock~app/core/bots.blood~s/^    m.pending = \[\]$/    for p in m.pending { m.finished.push((p.id.clone(), p.at)) }; m.pending = []/~an ask that waits at the lock
bots: an ask of before the lock begins anew~app/core/bots.blood~s/at: before ?? now })/at: now })/~an ask that waits at the lock
bots: an ask of before the lock counts twice~app/core/bots.blood~s/^        if before.is_none() {$/        if true {/~an ask that waits at the lock
bots: an ask of before the lock has no end~app/core/bots.blood~s/{ now < at + LIFETIME }/{ now >= at }/~an ask that waits at the lock
bots: End access is not told to the bot~app/core/bots.blood~s/^    m.to_member(member, plain("login_end", id))$//~two devices of the vault: an answer
bots: a grant that was ended comes back~app/core/bots.blood~s/ || m.is_ended(id) { return true }$/ { return true }/~two devices of the vault: an answer
bots: the vault does not keep the grant~app/screens/d_bots.blood~s/if g is .Some(x) { save_grant(mut s, x)? }/let _ = g/~a bot asks: the person
bots: a changed password does not reach the bot~app/core/bots.blood~s/if y.0 == id \&\& std.bytes.eq(y.1, digest)/if y.0 == id/~a bot asks: the person
bots: any grant answers for a 2FA code~app/core/bots.blood~s/g.member == member \&\& g.change \&\& g.until/g.member == member \&\& g.until/~a change grant answers
bots: a code for longer than 8 hours~app/core/bots.blood~s/ \&\& now < g.at + CHANGE_CODES//~a change grant answers
fill: another site's login is filled at once~app/core/fill.blood~s/ \&\& g.of_site \&\& !g.similar$/ \&\& g.of_site/~AutoFill: a site's one
fill: what was typed is filled at once~app/core/fill.blood~s/ \&\& g.of_site \&\& !g.similar$/ \&\& !g.similar/~AutoFill: a site's one
fill: a site's logins without a check~app/core/fill.blood~s/^            if !app.device.Keys.person(words.with("Get {0}", \[host.clone()\])) { return }$//~AutoFill: a check that
fill: a passkey made without a check~app/core/fill.blood~s/^            if !app.device.Keys.person(words.with("Save a passkey for .*$//~AutoFill: a check that
fill: a passkey is used unasked where a password would do~app/core/fill.blood~s/^        else if f.keys.len() == 1/        if f.keys.len() == 1/~AutoFill: a passkey made
fill: a passkey for any site~app/core/fill.blood~s/vb_mac_quick_store_passkeys_finish(s, rp_id, ids/vb_mac_quick_store_passkeys_finish(s, rp_id, app.call.list([])/~AutoFill: a passkey made
fill: a passkey the account has is made again~app/core/fill.blood~s/^                if g.exists { return }$/                g.exists = false/~AutoFill: a passkey made
fill: a passkey that the vault never hears of~app/core/fill.blood~s/^            let _ = app.inbox.add(e, .*$//~AutoFill: a passkey made
fill: no limit on lookups~app/core/fill.blood~s/^    if wait > 0 {$/    if false {/~AutoFill: too many
fill: no limit on the browser's lookups~app/screens/d_work.blood~s/^        if wait > 0 {$/        if false {/~AutoFill: the browser
fill: a miss is not counted~app/core/fill.blood~s/^    app.throttle.record(.*$//~AutoFill: too many
fill: a spent code is filled~app/core/fill.blood~s/if c.until > now + MARGIN/if c.until > now/~AutoFill: a code's field
fill: another's code is taken~app/core/fill.blood~s/if (text(x, "id") ?? "") != id { continue }//~AutoFill: a code's field
fill: pieces pile up~app/core/fill.blood~s/^const MOST_CODES: u64 = 10/const MOST_CODES: u64 = 100/~AutoFill: a code's field
fill: an owner's code is offered~app/core/fill.blood~s/^        if t.fixed || (t.secret.is_empty() \&\& t.piece == 0) { continue }$//~AutoFill: what the system
fill: the panel's foot is pushed out~app/screens/d_fill.blood~s/v.scroll("body", ui.Box { h: .Fill, gap: 10.0 })/v.col("body", ui.Box { gap: 10.0 })/~AutoFill: its panel
locked activity: a filled login is not in Recent~app/core/lockbox.blood~s/if use_of(mut o, e) { changed = true }/changed = changed/~AutoFill: a site's one
locked activity: it shows the kinds nobody should see~app/core/lockbox.blood~s/if e.kind == ALT_SITE {/if e.kind == "none" {/~AutoFill: a site's one
saves: a save beside a locked app without a check~app/core/browse.blood~s/^    if !app.device.Keys.person(l.reason) { return Seen {} }$//~the browser saves, edits
saves: an edit that does not reach the vault~app/core/browse.blood~s/^                let _ = app.inbox.add(e, app.device.Keys.public(), now)?$//~the browser saves, edits
saves: a code is no change of its login~app/core/browse.blood~s/^            e.edit_of = .Some(vault.text.own(all\[k\].username))$//~the browser saves, edits
saves: a code goes on whichever login is first~app/core/browse.blood~s/if names.len() > 1 { return .Pick/if false { return .Pick/~the browser saves, edits
saves: Get does not know the edit~app/core/browse.blood~s/^                app.fill.put_in(s, host, .Some(vault.text.own(before)).*$//~the browser saves, edits
codes out: the app and AutoFill write at once~app/core/device.blood~s/^        let held = try std.sys.Fs.lock_path.*$/        let held: Result<(), ()> = .Err(())/; s/^        match move held .*$/        if held is .Ok(_) { return }/~two that write the codes
roster: a save is noted without the lock~app/core/beside.blood~s/{ app.device.Disk.alone(ROSTER) { put_mine(ids) } }/{ put_mine(ids) }/~two that note their saves
uses: one is added without the lock~app/core/relay.blood~s/{ app.device.Disk.alone(OWN_USES) { put_own(sealed) } }/{ put_own(sealed) }/~two that note their saves
codes out: a piece is added without the lock~app/core/fill.blood~s/^    app.device.Disk.alone(CODES_OUT) { left = add_piece(b, now) }$/    left = add_piece(b, now)/~two that write the codes
helpers: told before the disk has the change~app/screens/d_work.blood~/^fn tell(/s/if telling_at(s, n) is .Some(i) { .* } else { give(s, n, move reply) }/give(s, n, move reply)/~a helper's change is saved beside
helpers: a refused save is told as saved~app/screens/d_work.blood~/^pub fn saved(/,/^}/s/^    if fault is .Some(e) {$/    if fault is .Some(e) \&\& n == 0 {/~a helper's change is saved beside
helpers: a second ask does not wait for the first one's change~app/screens/d_work.blood~s/^    while !s.saving() {$/    while true {/; s/^    if s.saving() { return }$//~a helper's change is saved beside
helpers: a save that Lock overtakes is never told~app/saves.blood~s/if then is .Told { n } { app.system.saved(mut s, n, fault) }; return }/return }/~a helper's change is saved beside
helpers: no turn comes for what waited~app/screens/d_work.blood~s/s.system.turned != s.open.version || //~a helper's change is saved beside
helpers: a refused save is told to the person too~app/saves.blood~s/if !(then is .Told { .. } || then is .TakenIn { .. }) { fail f.clone() }/fail f.clone()/~a helper's change is saved beside
bots: of two accesses that are over only one is ended~app/screens/d_bots.blood~s/among(ids, r.members\[i\].grants\[j\].id)/r.members[i].grants[j].id == ids[0]/~the person ticks and allows
bots: an end that was refused is tried at once and for ever~app/screens/d_bots.blood~s/!late.is_empty() \&\& s.now >= s.system.bots.late_at/!late.is_empty()/~the person ticks and allows
agent: Esc in the times closes the sheet~app/screens/d_agent.blood~s/^                v.key(.Escape, ui.Mods {}, .System { msg: .PickMinutes { open: false } })$//~the agent's two sheets
notes: an empty note is kept~app/screens/d_note.blood~s/if n.there || no_words(t) {/if n.there {/~a new note: typed
notes: a note left is not saved~app/screens/d_note.blood~s/if note_entry(mut s, mut n)? is .Some(e) { all.push(e) }/()/~a new note: typed
notes: an early pause saves too~app/screens/d_note.blood~s/if s.items.note.on() \&\& stamp == s.items.note.stamp/if s.items.note.on()/~a new note: typed
notes: Lock forgets what was typed~app/work.blood~s/^    note_locks(mut s)$//~Lock keeps what
notes: one deleted elsewhere comes back~app/screens/d_note.blood~s/if n.there || no_words(t) {/if no_words(t) {/~Lock keeps what
notes: any address opens~app/core/note_text.blood~/^pub fn openable/,/^}/s/^    false$/    true/~a note's title
notes: a picture another note shows goes~app/screens/d_note.blood~s/if used.contains(id) { continue }//~a note's pictures
notes: pictures outlive their note~app/screens/d_note.blood~/^fn gone_with_note/,/^}/s/if !is_note(e) { return \[\] }/return []/~a note's pictures
notes: a picture that came is not drawn~app/screens/d_note.blood~s/if now == was { return }/if now.dark == was.dark { return }/~a note's pictures
notes: the cursor is gone after an error~app/screens/d_note.blood~s/if s.items.note.under \&\& !under {/if false {/~Lock keeps what
notes: a box in the text does nothing~app/screens/d_note.blood~s/if tap.tag == TAP_BOX/if tap.tag == 99/~the bar, its keys
notes: a bar's button forgets the selection~app/screens/d_note.blood~s/let (at, len) = t.selection()/let (at, len) = (t.selection().0, 0u64)/~the bar, its keys
notes: code ends with its first line~app/screens/d_note.blood~s/    carry = if fence { 1 } else { 0 }/    carry = 0/~each kind of line
notes: a list does not go on~app/screens/d_note.blood~s/|x, at| rich(app.note_text.newline(x, at))/|_x, _at| .None/~a new note: typed
help: a screenshot from any address~app/core/help.blood~s/path.is_empty() || path.contains(":\/\/") || path.starts_with("\/\/")/path.is_empty()/~a screenshot's address
help: the light's screenshot in the dark~app/screens/d_shots.blood~s/if s.dark { i.dark } else { i.light }/i.light/~the help's screenshot
help: room for a screenshot that did not come~app/screens/d_shots.blood~s/^    if p.none.contains(url) { return }$//~the help's screenshot
help: a screenshot stays when its page is left~app/screens/d_shots.blood~s/else { p.gone.push(x.id) }/else { have.push(x.clone()) }/~the help's screenshot
a new key: the share from before goes before the others have saved~app/core/export.blood~s/x.stored.roster.clone(), x.who.clone(), x.two())?/x.stored.roster.clone(), [], x.two())?/~three devices: a co-signer goes
a new key: a guest drops its share from before when one is silent~app/core/export.blood~s/if !x.silent.is_empty() { d.raw("all", std.bytes.of_str("false")) }//~three devices: a co-signer goes
a new key: a run that was left after the commit is dropped~app/screens/d_export.blood~s/if !x.committed { x.fail_with("cancelled"); continue }/x.fail_with("cancelled"); continue/~a vault on two devices: a new code
a new key: who is silent is not named~app/screens/d_export.blood~s/line: not_confirmed(s, x) }/line: "" }/~three devices: a co-signer goes
a new key: the co-signer goes when the run begins~app/screens/d_export.blood~s/^            s.system.export = move x$/            s.system.export = move x; cosigner_gone(mut s, removing, false)/~three devices: a co-signer goes
a new key: it is not said to be unsaved~app/core/export.blood~s/x.who.clone(), x.two())?/x.who.clone(), false)?/~a vault on two devices: a new code
a new key: the vault stays open while its keys change~app/screens/d_export.blood~/^fn export_key/,/^}/s/^    s.close()$//~a vault on two devices: a new code
a new key: any passphrase does~app/screens/d_export.blood~s/&& phrase_line(s).is_empty() //~a vault on two devices: a new code
a new key: the decoy's is saved~app/core/keychange.blood~s/^    if s.decoy { app.call.end(share); return }$//~in the decoy a new key
a new key: the decoy takes any code as its own~app/screens/d_export.blood~s/mut out))? == epoch }/mut out))? != 0 }/~in the decoy a new key
new keys: saved before they are checked~app/screens/d_export.blood~s/^    s.screen = .EmergencyPicture$/    s.screen = .EmergencyPicture; s.todo.push(.Commit)/~new keys on one device
new keys: the old code passes for the new~app/screens/d_export.blood~s/if epoch == 0 { return app.keys.fits(key, share) }/if epoch == 0 { return true }/~new keys on one device
new keys: the co-signer stays~app/screens/d_export.blood~s/if removing != 0 { cosigner_gone(mut s, removing, decoy) }//~new keys on one device
co-signers: a list without the open vault's proof is taken~app/core/cosigners.blood~s/if good != 1 { return false }//~two open devices tell each other
co-signers: a removed one comes back~app/core/cosigners.blood~s/if out\[i\].at > h.at ||/if/~of each co-signer the newer
co-signers: any id is one~app/core/cosigners.blood~s/fn valid_id(id: u64) -> bool { .*$/fn valid_id(id: u64) -> bool { id < 256 }/~a record that is none
co-signers: old parts replace new ones~app/core/cosigners.blood~s/if w.1 < h.1 {/if true {/~what waits for a co-signer
co-signers: the others do not hear of a removal~app/screens/d_cosign.blood~/^fn cosigner_removed/,/^}/s/s.system.cosign.say = true//~two open devices tell each other
co-signers: the decoy takes one from the vault~app/screens/d_cosign.blood~s/^    if decoy { if !s.system.*$//~Settings lists them
co-signers: it goes without a question~app/groups/system.blood~s/if s.sheet == (app.Sheet.System { sheet: .AskCosigner { id } }) {/if true {/~Settings lists them
drops: a hidden file comes too~app/core/drops.blood~s/if e.hidden || e.name.starts_with(".") { continue }//~a folder brings the files
drops: a package is opened~app/core/drops.blood~s/if !shut(.*, e.name) { inside/if true { inside/~a folder brings the files
drops: what macOS says of a folder is not heard~app/core/drops.blood~s/app.device.Disk.package(path) ?? package(name)/package(name)/~a folder that macOS
drops: no end to one drop~app/groups/items.blood~s/app.drops.expand(paths, app.drops.LIMIT)/app.drops.expand(paths, 100000)/~dropped on an open vault
drops: kept while locked without a check~app/core/drops.blood~s/^    if !app.device.Keys.person(reason) { return .None }$//~dropped on the locked home
drops: a locked home takes none~app/groups/items.blood~s/ \&\& !(msg is .Over { .. } || msg is .Dropped { .. }) { return }/ { return }/~dropped on the locked home
drops: the window's sign is in the way~app/screens/d_drops.blood~s/ui.Style { pad: ui.Insets.all(16.0), fade_enter: true }/ui.Style { pad: ui.Insets.all(16.0), overlay: true, blocks_input: true }/~dropped on the locked home
drops: what waits is lost at the next unlock~app/state.blood~s/^    offer_held(mut s)$//~without a vault they wait
rows: Move to offers where it is~app/screens/d_rowmenu.blood~s/on: p != here, msg/on: true, msg/; s/on: !here.is_empty(), msg/on: true, msg/~a row's menu
rows: a press is a drag~app/screens/d_rowmenu.blood~s/^const DRAG_FROM: f32 = 4.0$/const DRAG_FROM: f32 = 0.5/~a file dragged onto a folder
rows: any text moves a file~app/screens/d_rowmenu.blood~s/if item.starts_with(CARRIED) { item\[CARRIED.len()..\].clone() } else { "" }/if item.starts_with(CARRIED) { item[CARRIED.len()..].clone() } else { item.clone() }/~a file dragged onto a folder
rows: a screen reader finds no menu~app/screens/d_rowmenu.blood~s/^        v.on_action(ui.ACT_SHOW_MENU.*$//~a row's menu
date: a day there is not is taken~app/screens/d_date.blood~s/ || !day.is_real() || / || /~an ID's date in the desktop's
activity: a line beside the window is lost~app/saves.blood~s/if !notes.is_empty() { try/if notes.len() > 99 { try/~an unlock with another device is noted
activity: an event is recorded without the lock~app/core/lockbox.blood~s/^        app.device.Disk.alone(BOX) { ok = add(/        { ok = add(/~two that record
activity: the decoy's share is told without the lock~app/core/lockbox.blood~s/^    app.device.Disk.alone(BOX) { ok = tell(/    { ok = tell(/~two that record
codes out: they are taken without the lock~app/core/fill.blood~s/^    app.device.Disk.alone(CODES_OUT) { if app/    { if app/~two that write the codes
listed: the system's list is never made~app/jobs.blood~s/s.ask(.App, move list, .System { wanted: .Nothing }) }/app.host.spent(move list) }/~the system's list is made
listed: a deleted vault stays listed~app/work.blood~s/; s.ask(.App, .ListClear, .System { wanted: .Nothing }) }/ }/~the system's list is made
listed: a site's logins are one already~app/core/fill.blood~s/for l in move code_logins(entries) {/for l in move listed_codes(entries, []) {/~the system's list is made
help: it is never fetched~app/screens/d_docs.blood~s/^    s.ask(.App, .Fetch .*$//~the help's file
help: it is fetched again and again~app/screens/d_docs.blood~s/^    if s.system.about.loading { return }$//~the help's file
help: a reply that does not read is told over the copy~app/screens/d_docs.blood~s/else if s.system.about.doc.is_none() {/else {/~the help's file
fill panel: a row has the password~app/core/fill_panel.blood~s/two: all\[i\].site.clone()/two: all[i].password.clone()/~the panel as data has every word
fill panel: it does not warn of another site~app/core/fill_panel.blood~s/else if f.similar {/else if false {/~the panel as data has every word
fill panel: no way to the page's passwords~app/core/fill_panel.blood~s/^    if site.is_some() { out.push(.*$//~the panel as data has every word
fill panel: a row picks the one before it~app/core/fill_panel.blood~s/what: PICK, i, clock/what: PICK, i: i + 1, clock/~the panel as data has every word
places: main is a folder in the group's~app/core/places.blood~s/let rest = name\[5..\].clone()/let rest = name.clone()/~every name of the app lies
places: Get's store is in the app's own~app/core/places.blood~s/return .Some((.Group, name.clone()))/return .Some((.Own, name.clone()))/~every name of the app lies
places: a name leaves the folder~app/core/places.blood~s/ || part == \"..\"//~every name of the app lies
places: the slots are in the group's folder~app/core/places.blood~s/if side == .Own || group.is_empty()/if group.is_empty()/~one disk over two folders
places: a lock that holds nobody~app/core/places.blood~s/let _ = try std.sys.Fs.lock(fd, .Exclusive)$//~two that write the codes
places: a slot's time shows~app/core/places.blood~s/{ all.push(\"slots\/$n\") }/{ if n != \"b\" { all.push(\"slots\/$n\") } }/~the slots, their folder
places: the store's time shows~app/core/places.blood~s/^    for n in BESIDE { all.push(n.clone()) }$//~the slots, their folder
places: the folder's time shows~app/core/places.blood~s/^    all.push(\"slots\")$//~the slots, their folder
device keys: in the stand-in the end of a job takes every check~app/core/device.blood~s/{ s.asked.retain { x => x != by } }/{ s.asked = [] }/~the stand-in for the device's keys
device keys: in the stand-in a job goes by another's check~app/core/device.blood~s/{ s.mine = s.asked.contains(by);/{ s.mine = !s.asked.is_empty();/~the stand-in for the device's keys
device keys: a lost identity is made anew~app/core/device_keys.blood~s/ui_keys.identity(own, vault_here)/ui_keys.identity(own, false)/~an identity that is lost
device keys: no quick key where the identity is lost~app/core/device_keys.blood~s/if said is .Lost { .. } { put_quick.*$//~an identity that is lost
device keys: one is made though the keychain cannot be read~app/core/device_keys.blood~s/if said is .Lost { .. } { put_quick/if true { put_quick/~an identity that is lost
device keys: the quick key is in the app's own store~app/core/device_keys.blood~s/ui_keys.quick(shared, make) }/ui_keys.quick(own, make) }/~a new device makes its keys
device keys: the quick key in the app's own store is not looked for~app/core/device_keys.blood~s/^    (own.service != .*/    false/~the quick key that lies in the app
device keys: the app's own goes before the shared store's~app/core/device_keys.blood~s/ \&\& ui_keys.quick_absent(shared) \&\& !ui_keys.quick_absent(own)$/ \&\& !ui_keys.quick_absent(own)/~the quick key that lies in the app
device keys: the app's own is taken where the shared store cannot be read~app/core/device_keys.blood~s/ \&\& ui_keys.quick_absent(shared) \&\& !ui_keys/ \&\& !(ui_keys.quick(shared, false) is .Some(_)) \&\& !ui_keys/; s/^\(fn elsewhere.* needs { \)/\1ui_keys.Keys, /~no quick key is made, and none
device keys: one is made beside an own store that cannot be read~app/core/device_keys.blood~s/{ ui_keys.quick(own, false) } else/{ match move ui_keys.quick(own, false) { .Some(k) => .Some(move k), .None => ui_keys.quick(shared, make) } } else/~no quick key is made, and none
device keys: one is made beside a vault once the keychain opens~app/core/device_keys.blood~s/quick_of(own, shared, !vault_here)/quick_of(own, shared, true)/~a keychain that opens while it is asked
device keys: it is told as lost by the shared store alone~app/core/device_keys.blood~s/ui_keys.quick_absent(shared) \&\& !elsewhere(own, shared)$/ui_keys.quick_absent(shared)/~the quick key that lies in the app
device keys: a key works under no check~app/core/device_keys.blood~s/^        if n == 0 { return false }$//~a key works under the check
device keys: a check stays open after its job~app/core/device_keys.blood~s/^    fn done() {.*$/    fn done() { }/~a key works under the check
device keys: a lock leaves the vault's check open~app/core/device_keys.blood~s/^    fn let_go() {.*$/    fn let_go() { }/~a key works under the check
device keys: a check ends while a key is at work~app/core/device_keys.blood~s/now = o.uses == 0/now = true/~a lock while a key
device keys: a check that is over is used~app/core/device_keys.blood~s/if o.check == n \&\& !o.over {/if o.check == n {/~a lock while a key
device keys: an SSH key that stays is told as gone~app/core/device_keys.blood~s/^    fn ssh_drop(.*$/    fn ssh_drop(blob: [u8]) -> bool { let _ = ui_keys.ssh_forget(own, blob); true }/~an SSH key
device keys: a slot is no vault~app/core/device_keys.blood~s/^    if !app.stored.has_no_vault() .*$//~whether a vault is here
device keys: a deleted vault is not noted~app/core/stored.blood~s/^        let _ = app.device.Disk.write(NO_VAULT, \[\]); /        /~whether a vault is here
device keys: the note stays beside a new vault~app/core/stored.blood~s/^    app.device.Disk.remove(NO_VAULT)$//~whether a vault is here
agents: how long an access was is forgotten~app/screens/d_agent.blood~s/let _ = app.host.Host.now(.Keep { key: KEPT_MINUTES, value: s.system.minutes })/let _ = 0u64/~how long an agent's access
breach: it is on before anybody turned it on~app/screens/d_breach.blood~s/if app.host.Host.now(.Flag { key: KEPT_BREACH }).yes() {/if true {/~the breach check: off
breach: more than four questions at once~app/screens/d_breach.blood~s/^const AT_ONCE: u64 = 4/const AT_ONCE: u64 = 5/~the breach check: off
breach: a prefix that failed is asked for without end~app/screens/d_breach.blood~s/s.system.breach.incomplete = s.system.breach.failed$/s.system.breach.incomplete = s.system.breach.failed; s.system.breach.look = true/~the breach check: off
breach: the replies stay after Lock~app/groups/system.blood~s/; forget_ranges(mut s) }/ }/~the breach check: off
breach: the report does not count with the replies~app/groups/items.blood~s/app.health_with(all, used, now, ranges)/app.health_with(all, used, now, std.BTreeMap.new())/~the breach check: off
browser: a refusal in the app's language~app/screens/d_work.blood~s/app.throttle.said(app.words.Words.english(), wait)/app.throttle.said(s.words, wait)/~AutoFill: the browser
ssh: a key that the keychain keeps is not told~app/screens/d_ssh.blood~s/s.error = s.t(KEY_STAYS)/let _ = 0u64/~
a change: the form goes before the disk has it~app/work.blood~s/^    s.change_one(e.twin(), .Form.*$/    s.close_form(); s.change_one(e.clone(), .Nothing); let _ = at.len()/~a save that is refused
a change: refused, the next try makes another login~app/saves.blood~s/if here { now_an_edit(mut s, id) }/()/~a save that is refused
what needs a key does not wait for it~app/work.blood~s/if s.own.wait || (s.saving()/if (s.saving()/~a locked keychain is asked again
a locked keychain is asked at every turn~app/own_keys.blood~s/s.own.again_at = s.now + 2;/s.own.again_at = 1;/~a locked keychain is asked again
a new identity is made unasked~app/own_keys.blood~s/let told = !make \&\& app.device_keys.vault_here()/let told = false/~a lost key is said
a keychain that refuses the new key is not told~app/own_keys.blood~s/if make { s.own.trouble = KEY_UNWRITTEN.clone() }/if make { s.own.trouble = "" }/~a lost key is said
a key the others do not know is not told~app/own_keys.blood~s/^    if pinned.is_empty() || std.bytes.eq(own, pinned) { .Same }/    if true { .Same }/~this device
an image without a key is not said~app/images.blood~s/^const NO_KEY: str = .*/const NO_KEY: str = ""/~an image without a key
a key's file that is not saved is not told~app/groups/sharing.blood~s/if a is .Failed { "Not saved" } else if/if/~the key's file is made
the key's file has a telling name~app/work.blood~s/"${s.key_name(true)?}.png"/"Emergency key.png"/~the key's file is made
a backup: one that nobody could read back counts~app/groups/sharing.blood~s/^            .Saved { .. } => fail app.call.Fault { tag: app.call.OTHER, why: app.UNCHECKED }$/            .Saved { path } => s.backup_saved(path, mark, more)?/~each backup has a name of its own
a backup: another file there is not told~app/groups/sharing.blood~s/why: app.TAKEN }$/why: app.UNCHECKED }/~each backup has a name of its own
a backup: one name for those of a day~app/core/backup.blood~s/^    "${10000 + .*/    "0000"/~each backup has a name of its own
a backup: the day of Greenwich~app/core/backup.blood~s/{ n \* 86400 } else { now }/{ now } else { now }/~each backup has a name of its own
a restore: its hour is that of Greenwich~app/screens/backup.blood~s/^    let date = "$MOMENT.*/    let date = s.moment(r.created_at)/~the page: a backup, a restore of it
late passcode: the quick key waits for a new start~app/core/device_keys.blood~s/^        if a.quick.is_none() \&\& a.makes .*$//~a phone that gets its passcode
late passcode: a new key beside the vault here opens the way for another~app/own_keys.blood~s/(app.device_keys.vault_here() || (app.device.Disk.vaults/((app.device.Disk.vaults/~a new key beside a vault, here or
late passcode: a new key beside the other place's vault opens the way for another~app/own_keys.blood~s/ || (app.device.Disk.vaults(.Status) ?? app.device.VaultInfo {}).other != 0)/)/~a new key beside a vault, here or
late passcode: one is made beside a vault~app/core/device_keys.blood~s/a.makes = !vault_here; /a.makes = true; /~a phone that gets its passcode
a list of passwords: the right to it stays after Lock~app/groups/sharing.blood~s/State { holds: s.sharing.holds, left/State { left/~the CSV: asked first
a list of passwords: the right to it is never let go~app/jobs.blood~s/^    app.sharing.let_go(mut s)$//~the CSV: asked first
a list of passwords: one that will not go is told as Failed~app/groups/sharing.blood~s/^    if !s.words.os.phone() || name.is_empty() { return unwritten() }$/    if true { return unwritten() }/~the CSV: asked first
a new key: after a restart nothing says to keep both pictures~app/work.blood~s/^        if s.open.stored.owes_after_new_key() .*$//~a new key that the disk refuses
a new key: its decoy does not say it after a restart~app/core/keychange.blood~s/^        d.boxed_anew(boxed, now)$/        d.keep_box(boxed, now); d.forget_backup()/~an older build wrote one
a new key: the decoy's slot is not told again~app/core/alone_key.blood~s/let same = equal \&\& its_again == again/let same = equal/~an older build wrote one
a new key: the vault's slot is not told again~app/core/alone_key.blood~s/let again = m.again || its_again/let again = m.again/~an older build wrote one
a new key: a box given back says nothing of it~app/core/alone_key.blood~s/seen: i.seen, again: i.again })/seen: i.seen })/~an older build wrote one
a new key: a box given says nothing of it~app/core/alone_key.blood~s/seen: m.seen, again }) }$/seen: m.seen }) }/~an older build wrote one
a list of passwords: nothing is said of a cloud folder~app/core/os.blood~s/"A cloud folder may still have it under Recently Deleted."/""/~the CSV: asked first
a list of passwords: one that was gone before is there still~app/groups/sharing.blood~s/let before = a is .No \&\& s.words.os.phone()/let before = false/~the CSV: asked first
a list of passwords: deleted on a phone, the page says what it holds~app/screens/backup.blood~/if s.sharing.file_gone \&\& s.words.os.phone()/d~import: the sheet
a code from the Camera app: another device's is answered beside an open vault~app/screens/link_page.blood~s/^    if s.open.there() \&\& t.0 != app.share.SHARE { return }$//~from the Camera app is taken
a code from the Camera app: a share's is not taken beside an open vault~app/screens/link_page.blood~s/^    if s.open.there() \&\& t.0 != app.share.SHARE { return }$/    if s.open.there() { return }/~from the Camera app is taken
a code from the Camera app: it is lost on the first run's pages~app/screens/add_code.blood~/^    if app.system.in_first_run(s) { s.items.code_at/d~from the Camera app is taken
a code from the Camera app: it comes up however late~app/screens/add_code.blood~s/^    let late = .*/    let late = false/~from the Camera app is taken
a code from the Camera app: a Lock loses it~app/groups/items.blood~s/ code_link: move code_link, code_at,//~from the Camera app is taken
a code from the Camera app: it stays in memory at the end~app/jobs.blood~/^    std.text.zeroize(mut s.items.code_link)$/,/^    s.items.code_link = ""$/d~from the Camera app is taken
the Scan page that comes by itself: the system's question comes with it~app/screens/camera.blood~s/if s.words.os.phone() \&\& !s.items.scans.opened.is_empty() {/if false {/~does not ask for the camera where it was never given
the Scan page that comes by itself: a person who pressed Scan is not asked either~app/screens/camera.blood~s/if s.words.os.phone() \&\& !s.items.scans.opened.is_empty() {/if s.words.os.phone() {/~does not ask for the camera where it was never given
the Scan page that comes by itself: a camera that was given waits for a press~app/screens/camera.blood~s/if app.host.Host.now(.CameraMay) is .No {/if true {/~does not ask for the camera where it was never given
the Scan page that comes by itself: its button does nothing~app/screens/camera.blood~s/|| s.items.eye.no != .NotAsked || !s.window/|| s.items.eye.no == .NotAsked || !s.window/~does not ask for the camera where it was never given
the Scan page that comes by itself: a press for an earlier one counts~app/screens/camera.blood~/^fn eye_allow/,/^}/s/if turn != s.items.eye.turn || /if /~does not ask for the camera where it was never given
the Scan page that comes by itself: over a code that came by a link~app/screens/scan_asks.blood~/^    if !s.items.code_link.is_empty() { return false }$/d~does not ask for the camera where it was never given
a code by a link: nobody asks before it goes on~app/screens/link_page.blood~s/^    if !go \&\& !over { return }$/    if over { return }/~has its own page first
a code by a link: a press that was on its way counts~app/screens/link_page.blood~s/ \&\& std.perf.now_ns() >= s.items.link_page.came + LINK_DEAF//~has its own page first
a code by a link: another one slips under the finger~app/screens/link_page.blood~s/, came: std.perf.now_ns() }/, came: s.items.link_page.came }/~has its own page first
a code by a link: the page stays~app/screens/link_page.blood~s/let (go, over) = (s.items.link_page.go, .*/let (go, over) = (s.items.link_page.go, false)/~has its own page first
a code by a link: a Lock leaves it up~app/work.blood~/^    if !s.open.there() \&\& s.at_link_page() { s.stop(); s.rest() }$/d~has its own page first
a code by a link: an iPhone that is left keeps the page~app/state.blood~s/^    let asks = \(if s.screen is .System .*\) else { s.at_link_page() }$/    let asks = \1 else { false }/~has its own page first
a code by a link: leaving keeps the code~app/state.blood~/^    drop_link_page(mut s)$/d~has its own page first
a code from the Camera app: any text is one~app/screens/add_code.blood~/^    if code.len() == link.trim().len() || /d~from the Camera app is taken
Join on a phone: the person's no is told as a failure~app/screens/join.blood~/^        .Cancelled => ""$/d~a phone: iOS's own words
Join on a phone: Android says that it joined~app/screens/join.blood~s/if os == .Android { "Saved {0}" } else { "Joined {0}" }/"Joined {0}"/~a phone: iOS's own words
a file out: no figures on an iPhone~app/core/backup.blood~s/^    if os != .Ios { return name.clone() }$/    if true { return name.clone() }/~when a backup is asked for
a file out: an entry's file goes without them~app/screens/files.blood~s/try { name_for(s, name, mut b)? } catch.*/name.clone()/~a file that leaves an iPhone
a file out: the list of passwords goes without them~app/groups/sharing.blood~s/let name = app.name_for(s, app.backup.csv_name(s.now), mut b)?/let name = app.backup.csv_name(s.now)/~the CSV: asked first
a file out: without a name what was in it stays~app/screens/files.blood~s/catch { e => { data.zeroize(); fail e } }/catch { e => fail e }/~a system without random
a file out: without a name the page stays busy~app/groups/sharing.blood~s/^            let b = move data$/            s.sharing.busy = true; let b = move data/~the CSV: asked first
a key's page: nothing says that a copy is missing~app/screens/way_in.blood~s/^            if s.pictures_kept == 1 \&\& s.picture_error != FIRST_AGAIN .*$//~each key's files have a name
the key's name: one for every key~app/screens/key_pictures.blood~s/^        no = app.backup.figures()?$/        no = "0000"/~each key's files have a name
the key's name: another for each copy~app/screens/key_pictures.blood~s/^    if no.is_empty() {$/    if true {/~each key's files have a name
the key's name: the next key keeps it~app/state.blood~s/^    s.picture_no = ""$//~each key's files have a name
the key's name: the code's stays after the page~app/state.blood~s/^    s.code_no = ""$//~each key's files have a name
the key's name: another file there is not told~app/groups/sharing.blood~s/ else if a is .Taken { app.TAKEN }//~each key's files have a name
what is no picture is not told~app/images.blood~s/s.picture_error = "That file isn't a picture"/s.picture_error = ""/~a picture of one
the backup's page stays after a backup~app/state.blood~s/^    s.screen = if s.came_from == .New { .SecondDevice } else { .Unlocked }$//~an image without a key
Lock does not end a rebuild~app/core/quick.blood~s/if gone(unlocked) {/if false {/~Lock ends a rebuild
Get's store: a Lock over it writes nothing~app/jobs.blood~/the order in which the files were made tells/,+1s/^                app.stored.agent_again().*$//~a Lock while Get's store
Get's store: its times are left~app/jobs.blood~/the order in which the files were made tells/,+1s/ app.places.even()$//~a Lock while Get's store
Get's store: a new one leaves the list of passkeys before it~app/jobs.blood~s/ else { app.stored.list_again() }$//~a Lock while Get's store
sent while locked: the package keeps its own time~app/core/brought.blood~/^pub fn store(/,/^}/s/^    app.places.even()$//~what another device sends
sent while locked: the last one that was used keeps its own time~app/core/brought.blood~/^fn gone(/,/^}/s/^    app.places.even()$//~what another device sends
sent while locked: the roster keeps its own time~app/core/beside.blood~/^fn put(m/s/; app.places.even() }$/ }/~what another device sends
sent while locked: the news keeps its own time~app/core/beside.blood~s/write(NEWS, b); app.places.even() }/write(NEWS, b) }/~what another device sends
sent while locked: a record keeps its own time~app/core/beside.blood~/write(INBOX_LOG, b)$/,+1s/^        app.places.even()$//~what another device sends
sent while locked: what is passed on keeps its own time~app/core/relay.blood~s/write(FILE, b); app.places.even() }/write(FILE, b) }/~what another device sends
sent while locked: another device's activity keeps its own time~app/core/boxes.blood~s/^    app.places.even()$//~what another device sends
pasted: a handler of the field is given the text and lets go of it~app/screens/fields.blood~s/v.on_input_masked(ui.InputMask.focus_change())/v.on_input_masked(ui.InputMask.all())/~a password that is pasted
pasted: two texts are joined in a block that nobody wipes~app/core/typed.blood~s/let x = std.text.with_capacity(was.len() + text.len() + 1)/let x = "$was$text"; x = std.text.with_capacity(was.len() + text.len() + 1)/~a password that is pasted
Get's store: a Lock between two turns writes nothing~app/state.blood~s/^    if s.quick_part.total != 0 \&\& !s.is_running("quick") {.*$//~a Lock between two turns
Get's store: a turn whose answer comes after Lock is forgotten~app/jobs.blood~s/^            if answer is .QuickPart { .. } {.*$//~a Lock between two turns
the last run's end takes the new run's check~app/flow.blood~s/^    s.let_key = went is .Err(_)$/    s.let_key = true/~a check that comes at once
the check goes a turn too late~app/work.blood~/^    \/\/ Before a job may ask for the next one.$/,+1d~a check that comes at once
the check stays after Cancel~app/work.blood~s/if std.mem.replace(mut s.let_key, false) \&\& !s.open.there()/if false/~a check that comes at once
an opening has the numbers of the last~app/work.blood~/^    s.open.version += s.openings << 32$/d~a vault is shown before it is written
what was opened is not written~app/work.blood~s/then: .First { came } })$/then: .First { came } }); s.jobs.clear(); s.running.clear()/~a vault is shown before it is written
the link reads before the vault is open~app/flow.blood~s/^    if s.flow.turn == .Entering { return false }$/    if s.flow.turn == .Entering { fail app.call.Fault { tag: app.call.OTHER, why: "early" } }/~a second device: added
the column is wider than the Mac's~app/state.blood~s/^pub const COLUMN: f32 = 704.0$/pub const COLUMN: f32 = 740.0/~the grouped column
no line between two rows~app/state.blood~s/^\(fn App.high_at.*\){ 1.0 } else/\1{ 0.0 } else/~the grouped column
a heading stands too high~app/screens/list.blood~s/s.list_pad(), top: 30.0,/s.list_pad(), top: 10.0,/~the grouped column
what the list begins with is kept from the last frame~app/screens/list.blood~s/^    if at.first == 0 { v.col("lines"/    if false { v.col("lines"/~while an agent has access
the real app does not read the relay map~app/core/way_out.blood~s/reads_map: true/reads_map: false/~the app's network
a way of 2FA shows all codes~app/core/listing.blood~s/if way is .Some(x) { q.push_byte(1)/if way is .Some(x) \&\& false { q.push_byte(1)/~2FA by kind: the ways
the addresses stay after Lock~app/state.blood~s/^    for x in mut s.ways { x.wipe() }$/    if true { return }/~2FA by kind: the ways
a store that takes long is not told~app/screens/list.blood~s/s.now >= s.quick_at + 2 }/false }/~a store that takes longer
the settings are a page of the window~app/state.blood~s/^    if s.path.is_empty() || !(s.path\[0\] == .Settings/    if true || !(s.path[0] == .Settings/~Settings is a sheet
Done goes back one page alone~app/state.blood~s/.PageDone => { while !s.path.is_empty() { s.up() } }/.PageDone => { s.up() }/~Settings is a sheet
Return deletes~app/screens/entry.blood~s/^            v.describe_name(q.title)$/            v.describe_name(q.title); v.key(.Enter, ui.Mods {}, q.msg.clone())/~a form is a sheet
the line on the key has a button that does nothing~app/screens/list.blood~s/.Hug, st, .System { msg: .KeyForm })/.Hug, st, .Up)/~a vault on two devices: a new code
"with me" has no line of its own~app/state.blood~s/s.sharing.ship.is_some() \&\& s.list_column() < 380.0/s.sharing.ship.is_some() \&\& s.list_column() < 0.0/~beside a vault of its own
a waiting save is not told~app/screens/list.blood~s/if !s.open.contents.pending.is_empty() { held_line/if false { held_line/~saves that wait are told
Keep both throws it away~app/core/session.blood~s/.AddAsNew => how.push_byte(1)/.AddAsNew => how.push_byte(2)/~saves that wait are told
settled twice~app/work.blood~s/{ if p.record == record { s.settles = true; s.change(\[\], .Held { record: record.clone(), how: how.clone() }); break } }/{ s.change([], .Held { record: record.clone(), how: how.clone() }); break }/~saves that wait are told
an empty page of waiting saves stays~app/state.blood~/s.path\[0\] == .Held { s.path = \[\] }/d~saves that wait are told
a settled save tells the password's age wrong~app/core/session.blood~s/3 => .New, _ => .Same/_ => .Same/~saves that wait are told
an edit tells what it does not set~app/screens/held.blood~s/if p.changes.contains("note_line")/if true/~what a save that waits says
a long note is shown whole~app/screens/held.blood~s/if n == HELD_CHARS ||/if/~what a save that waits says
a change: what touches the vault does not wait~app/work.blood~s/^        if s.own.wait || (s.saving() .*continue }$//~a save beside the window
a change: other answers do not wait~app/jobs.blood~s/^        if s.saving() \&\& !answer.beside() .*$//~a save and a form
a change: an item's key goes though the item stayed~app/saves.blood~s/if fault.is_none() { app.system.ssh_gone/if true { app.system.ssh_gone/~a save and a form
a change: Lock writes no Recent~app/jobs.blood~s/try { o.stored.save()? } catch { _ => lost = unsaved }/()/~Lock writes last
while locked: an add without a check~app/core/locked.blood~s/^    if !app.device.Keys.person(w.reason) { return false }$//~a login added while locked
while locked: Get does not know what was added~app/core/locked.blood~s/^    if store is .Some(b) .*$/    let _ = store.is_some()/~a login added while locked
while locked: an edit takes all of the login~app/screens/locked_forms.blood~s/^        e.changes = s.edits()$/        e.changes = ["password", "username", "notes"]/~Edit of a found login
while locked: a photo stays that nobody saved~app/core/locked.blood~s/^        for f in w.photos { app.blobs.remove(f.blob) }$//~an item, a card
while locked: what came too late is shown~app/work.blood~s/ || s.fields\[GET\].value.trim() != site { app.quick.wipe/ { app.quick.wipe/~Get runs beside
times: what is written beside the slots moves their time~app/core/device.blood~s/if t\.slots > 0 { t\.slots } else { t\.all }/t.all/~have one time
times: an unlock shows which slot it was~app/core/places.blood~s/^    app.device.Disk.one_time(all)$//~after any unlock
times: Get's store tells that the vault was opened~app/jobs.blood~s/^            app.places.even()$//~after any unlock
lock: what the screen said stays~app/state.blood~s/c.forget_drawn() }/() }/~the lock screen's frame
sleep: the Mac sleeps before the lock screen is shown~app/work.blood~/^            s\.heeding = true$/,/^            return$/d~the Mac sleeps
at rest: the locked device's activity is never read~app/work.blood~s/ || app.system.box_waits(s) || / || /~a window at rest after an unlock
accounts: a file of anybody counts~app/core/accounts.blood~s/if owner == from { return .Some(move bytes) }/if from != 0 { return .Some(move bytes) }/~a card of an account
accounts: a card of another account's number is listed~app/core/accounts.blood~s/ || m.num("uid")? != id.to_u64()//~a card of an account
accounts: a key that is none is shared with~app/core/accounts.blood~s/ || !app.share.is_key(key) { return .None }/ { return .None }/~a card of an account
accounts: any account's save is taken in~app/core/accounts.blood~s/if ours \&\& !bytes.is_empty()/if !bytes.is_empty()/~what the account saves goes
accounts: a save of any size is taken in~app/core/accounts.blood~s/ \&\& bytes.len() <= app.share.SAVE_MOST//~what the account saves goes
accounts: a hidden file in the inbox is read~app/core/accounts.blood~s/ || n.starts_with(".") { continue }/ { continue }/~what the account saves goes
accounts: what was taken in stays in the inbox~app/saves.blood~s/if fault.is_none() { app.accounts.taken_in(paths) }/()/~what the account saves goes
accounts: the notes stay in the inbox~app/core/accounts.blood~s/if p.ends_with(".bin") { remove(.*$/ } }/~what the account saves goes
accounts: a package under another vault's mark is taken~app/core/accounts.blood~s/if app.auto.mark_of(p.vault) != o.mark { fail .*$//~a package counts from its owner
accounts: the owner of the file is not kept~app/core/accounts.blood~s/own, .Some(o.owner.to_u64()))/own, .None)/~an account of this Mac
accounts: Use asks nobody~app/screens/d_accounts.blood~s/if !app.device.Keys.person(reason) { return .Used.*$//~an account of this Mac
accounts: this account's own vault is offered~app/core/accounts.blood~s/!is_mark(mark) || mark == own/!is_mark(mark)/~a package counts from its owner
accounts: the owner is not told what was taken~app/core/accounts.blood~s/if took is .Ok(true) { write_seen(s.mark, seq, now) }//~an account of this Mac
accounts: one that was removed keeps its package~app/core/accounts.blood~s/if !there.contains(id) { remove_member(id, k.mark, mine) }//~an account of this Mac
accounts: one that was removed goes on~app/work.blood~s/if app.system.left_if_removed(mut s) { return }//~an account of this Mac
accounts: sharing again leaves the word that it ended~app/core/accounts.blood~s/^fn clear_removed(.*$/fn clear_removed(_id: u32, _mark: str, _mine: u32) needs { app.device.Disk } { }/~an account of this Mac
accounts: a package is written at every look~app/core/accounts.blood~s/if has_package(id, k.mark, mine) \&\& sent == digest/if false/~an account of this Mac
accounts: a time to come is believed~app/screens/d_accounts.blood~s/let at = std.num.min(x.1, now)/let at = x.1/~an account of this Mac
accounts: a file no longer shared stays in the folder~app/core/accounts.blood~s/if !want.contains(n) { remove("$folder\/$n") }//~a shared file is read where
accounts: a blob is written before it is the shared one's~app/core/accounts.blood~s/if is_from("$folder\/$b", mine, blob.MAX_BLOB) { continue }/if app.device.Disk.others(.Names { path: folder.clone() }) is .Names { all } { if all.contains(b) { continue } }/~a shared file is read where
accounts: Not now holds till the next look alone~app/screens/d_accounts.blood~s/put_off: a.put_off.clone()/put_off: []/; s/s.system.accounts.offers = look.offers.clone()/s.system.accounts.offers = look.offers.clone(); s.system.accounts.put_off = []/~a package counts from its owner
a new key: the cursor is not in its passphrase~app/screens/d_export.blood~s/v.col("fields", ui.Box { gap: 14.0, max_w: 400.0 })/v.col("form", ui.Box { gap: 14.0, max_w: 400.0 })/~more screens as a screen reader
exchange: a token counts each time it comes~app/core/exchange.blood~s/ \&\& came != s.sharing.exchange.last {/ {/~an export from another app: shown
exchange: it is fetched while the vault is locked~app/core/exchange.blood~s/^    if !s.open.there() { return }$//~an export while the vault is locked
exchange: nobody is told to unlock~app/core/exchange.blood~s/^        if !s.open.there() { s.notice = .*$//~an export while the vault is locked
exchange: a refusal says nothing~app/core/exchange.blood~s/x => { app.host.wipe(move x); s.error = s.t(LOST) }/x => { app.host.wipe(move x) }/~an export while the vault is locked
exchange: it takes a form's place~app/groups/sharing.blood~s/let over = plan.exchanged \&\& s.sheet != .None/let over = false/~an export that comes over a form
exchange: the sheet speaks of a file for the Trash~app/screens/backup.blood~s/^            if p.exchanged { return }$//~an export from another app: shown
exchange: a passkey alone is not counted~app/core/exchange.blood~s/if more == 0 { c.skipped += 1 }//~the items of the Swift's own test
exchange: the issuer is not the title where there is none~app/core/exchange.blood~s/if c.issuer.is_empty() { title.clone() } else { c.issuer.clone() }/c.issuer.clone()/~an item with several logins
exchange: the second login has no code~app/core/exchange.blood~s/for l in x.logins { row(mut to, x.title, x.url, l.0, l.1, x.notes, x.otp) }/for l in x.logins { row(mut to, x.title, x.url, l.0, l.1, x.notes, x.otp); x.otp.clear() }/~an item with several logins
exchange: what was read of an item stays~app/core/exchange.blood~/^fn item(/,/^}/s/^    defer x.wipe()$//~a wipe leaves nothing
setup: no choice of the agent~app/screens/d_setup.blood~s/.Setup { which: SETUPS\[i\] }/.Setup { which: SETUPS[0] }/~the health page: an agent
setup: the text is not copied~app/screens/d_setup.blood~s/^    s.todo.push(.CopyPlain.*$//~the health page: an agent
setup: the mark stays with another choice~app/screens/d_setup.blood~s/^    if s.copied == COPIED .*$//~the health page: an agent
setup: the app does not say where its helper is~app/screens/d_work.blood~s/^    setup_turn(mut s)$//~the health page: an agent
rings: they never rest though the processor draws them~app/screens/motion.blood~s/else if s.by_processor { .None } //~where the processor draws
setup: Unix quotes on Windows~app/screens/d_setup.blood~s/helper.ends_with(.*vulti-mcp.exe") ||//~on Windows the text
setup: the Mac's text on Linux~app/screens/d_setup.blood~s/ || helper.ends_with("\/bin\/vulti-mcp")//~on Linux the text
setup: a path with a space is not quoted~app/screens/d_setup.blood~s/helper.contains(" ")/false/~text for each agent
setup: the page has no such section~app/screens/health.blood~s/^            app.system.draw_setup(s, mut v, c)$//~the health page: an agent
reach: an agent's All and None are not there~app/screens/d_agent.blood~s/^ *app.look.button(mut v, "\(all\|none\)".*$//~an agent's two questions
reach: an agent's Allow is not there~app/screens/d_agent.blood~s/^            app.look.button(mut v, "allow".*$//~an agent's two questions
reach: an SSH ask cannot be allowed for a while~app/screens/d_ssh.blood~s/^                app.look.button(mut v, "allow".*$//~another device's SSH ask
reach: a bot's page is not under Sharing~app/screens/sharing.blood~s/^        app.system.draw_bot(s, mut v, id, c)$//~a bot: its ask is ticked
reach: a co-signer has no Remove~app/screens/d_cosign.blood~s/^            app.say_button(s, mut v, "remove".*$//~Settings lists them under
reach: an account here has no Share~app/screens/d_accounts.blood~s/^                app.say_button(s, mut v, "share".*$//~an account of this Mac: listed
dates: what a draw wants is not asked for~app/core/dates.blood~s/^        if !b.wants.contains((at, kind)) .*$//~days as the system writes
dates: a day the system does not say is asked for ever~app/core/dates.blood~s/^            b.have.insert(key(w.0, w.1), .*$/            if !text.is_empty() { b.have.insert(key(w.0, w.1), (minute(w.1, now), text.clone())) }/~days as the system writes
dates: they stay after Lock~app/state.blood~s/^    app.dates.forget(s.words.book)$//~days as the system writes
dates: nobody looks for them~app/work.blood~s/ || app.dates.wants(s.words.book) }/ }/~a turn of the window's work asks
dates: a turn does not ask~app/work.blood~s/^    if app.dates.tell(.*$//~a turn of the window's work asks
dates: how long ago is never asked again~app/core/dates.blood~s/if kind == .Ago { now \/ 60 } else { 0 }/0/~how long ago: what
dates: a day and a moment are one~app/core/dates.blood~s/.DayTime => 1/.DayTime => 0/~how long ago: what
dates: the book grows for ever~app/core/dates.blood~s/^            if b.have.len() >= MOST .*$//~a book holds
wipe: a save's password, a copy of it~app/core/browse.blood~/^pub fn Put.wipe/,/^}/{s/match move std.mem.replace(mut p, .Add {[^}]*}) {/match p {/;s/gone(move password)/gone(password.clone())/g;s/gone(move username)/gone(username.clone())/g;s/gone(move before)/gone(before.clone())/g;s/let x = move code/let x = code.clone()/;}~a wipe leaves nothing
wipe: what goes back to the page, a copy of it~app/core/fill.blood~s/match move std.mem.replace(mut e, .Cancel) {/match e {/; s/let p = move password;/let p = password;/; s/let c = move code;/let c = code;/~a wipe leaves nothing
wipe: the codes the system lists are copied~app/core/fill.blood~s/let .Some(t) = e.totp else { continue }/let t = e.totp ?? continue/~a wipe leaves nothing
wipe: the half that is left is copied~app/core/fill.blood~s/let .Some(t) = l.totp else { return "" }/let t = l.totp ?? { return "" }/~a wipe leaves nothing
wipe: an agent's code is copied~app/core/agent_host.blood~s/let .Some(t) = e.totp else { return good() }/let t = e.totp ?? { return good() }/~a wipe leaves nothing
wipe: an agent's notes go through a list~app/core/agent_host.blood~s/^        word(mut b, e.notes)$/        for t in [e.notes] { word(mut b, t) }/~a wipe leaves nothing
wipe: an older note is put together as it grows~app/core/note_text.blood~s/^    let b = std.bytes.Bytes.with_capacity(4 + t.len() + notes.len())$/    let b = std.bytes.Bytes.new(); b.push_str(notes); b.clear()/~a wipe leaves nothing
wipe: a word for an agent goes by a copy~app/core/agent_host.blood~s/fn word(mut b: std.bytes.Bytes, s: str) { room(mut b, s.len()); b.push_str(s) }/fn word(mut b: std.bytes.Bytes, s: str) { field(mut b, std.bytes.of_str(s)) }/~a wipe leaves nothing
wipe: an agent's address is copied~app/core/agent_host.blood~s/if e.login_url is .Some(u) { word(mut b, u) } else { word(mut b, "") }/word(mut b, if e.login_url is .Some(u) { u } else { "" })/~a wipe leaves nothing
wipe: an agent's login keeps its file's name~app/core/agent_host.blood~s/defer app.session.wipe_entry(mut e)/defer e.wipe()/~a wipe leaves nothing
wipe: the panel's password goes through a list~app/core/fill_panel.blood~s/part(mut b, "value", p.value)/for x in [p.value.clone()] { part(mut b, "value", x) }/~a wipe leaves nothing
wipe: an event nobody waits for, a copy of it~app/groups/sharing.blood~s/for b in move events { let c = move b; c.zeroize() }/for b in events { let c = b; c.zeroize() }/~a wipe leaves nothing
wipe: an event that landed, a copy of it~app/groups/sharing.blood~s/for b in move events { let c = move b; if/for b in events { let c = b; if/~a wipe leaves nothing
wipe: an agent's password, a copy of it~app/core/agent_host.blood~s/if n == 0 { word(mut b, e.password) } else { word(mut b, e.password_history\[n - 1\].password) }/word(mut b, if n == 0 { e.password } else { e.password_history[n - 1].password })/~a wipe leaves nothing
wipe: the fields of a page's fill stay~app/screens/d_agent.blood~s/^    defer app.agents.wipe_all(mut f)$//~a wipe leaves nothing
wipe: a card's holder stays~app/screens/d_browser.blood~s/ std.text.zeroize(mut k.holder) }/ }/~a wipe leaves nothing
wipe: a card's field, a copy of it~app/screens/d_browser.blood~/^fn own_of(/,/^}/s/^    app.field_of(it, k)$/    let t = app.field_of(it, k); vault.text.own(t)/~a wipe leaves nothing
wipe: a note's letters stay after its title~app/core/note_text.blood~/^fn title_in(/,/^}/s/^    defer forget(mut t)$//~a wipe leaves nothing
wipe: a note's letters stay after its pictures~app/core/note_text.blood~/^fn pictures_read(/,/^}/s/^    defer forget(mut t)$//~a wipe leaves nothing
wipe: what sign-in found keeps its notes~app/core/quick.blood~s/^    std.text.zeroize(mut f.notes)$//~a wipe leaves nothing
check: the restored vault's is not kept~app/groups/sharing.blood~s/.Ok(alone) => { app.device.Keys.keep(); /.Ok(alone) => { /~slow:a vault restored from its backup, its code and its picture, by the screens
check: the restored vault's is let go of~app/screens/restore.blood~s/^    s.keep_check()$//~a restore that is left
check: a yes after Cancel is kept~app/jobs.blood~s/if answer.kept() \&\& /if false \&\& /~a check that comes at once
wipe: the panel's bytes grow~app/core/fill_panel.blood~s/let b = std.bytes.Bytes.with_capacity(room)/let b = std.bytes.Bytes.new()/~a wipe leaves nothing
wipe: the half that is left grows~app/core/fill.blood~s/let b = std.bytes.Bytes.with_capacity(128 + 6 \* (host.*$/let b = std.bytes.Bytes.new()/~a wipe leaves nothing
rest: a code's seconds are drawn here, a picture each~app/screens/look.blood~s/by_clock: by_clock(left, period, now) })/by_clock: false })/~one picture for as long
rest: what another clock counts is left to this one~app/screens/look.blood~s/{ period != 0 \&\& (now + left.to_u64()) % period.to_u64() == 0 }/{ period != 0 }/~ends at another time than
drag: the key's file stays when it is let go~app/screens/key_drag.blood~/^    if !held {/,/^    }/s/^        s.sharing.key_drag.file.zeroize()$//; /^    if !held {/,/^    }/s/^        s.sharing.key_drag.file = \[\]$//~a key's file for a drag that is over
drag: the key goes out though its page is gone~app/screens/key_drag.blood~s/if !there { p.forget(); s.sharing.key_drag.out = .None }; return/return/~a key's file for a drag that is over
drag: a picture dropped on the key's page is kept as a file~app/screens/d_drops.blood~s/ || (s.screen == .EmergencyPicture \&\& s.picture.is_none() \&\& !s.hiding) }/ }/~a picture dropped where one is chosen
damaged decoy: the vault does not open~app/core/stored.blood~s/ catch { e => if is_damaged(real.decoy_slot, blob) { .None } else { fail e } }$/ catch { e => fail e }/~the vault opens and is saved, and its decoy
damaged decoy: it is not written over~app/core/stored.blood~s/ catch { e => if s.anew \&\& is_damaged(s.slot, blob) { return .None } else { fail e } }$/ catch { e => fail e }/~the vault opens and is saved, and its decoy
damaged: what is open writes over its own slot~app/core/stored.blood~s/if s.anew \&\& is_damaged(s.slot, blob)/if is_damaged(s.slot, blob)/~the slot of what is open
later version: a decoy is taken for damaged~app/core/stored.blood~s/if is_damaged(real.decoy_slot, blob) { .None }/if true { .None }/~a decoy that a later version wrote
later version: any slot is taken for damaged~app/core/stored.blood~s/catch { e => e.tag == app.call.OTHER \&\& e.why == "decryption failed" }/catch { _ => true }/; s/^    try { let p = opened_of(slot, blob)?; p.zeroize(); false }/    try { let p = opened_of(slot, blob)?; p.zeroize(); true }/~a decoy that a later version wrote
later version: its number is not looked at~app/core/stored.blood~s/^    if d.root().get("v") is .Some(v) { if v.as_u64() != .Some(1) { fail bad() } }$//~a decoy that a later version wrote
later version: not said~app/core/stored.blood~s/{ fail app.call.Fault { tag: app.call.OTHER, why: NEWER } }/{ fail e }/~a decoy that a later version wrote
later version: written over by what is open~app/core/stored.blood~s/ catch { e => if s.anew \&\& is_damaged(s.slot, blob) { return .None } else { fail e } }$/ catch { _ => return .None }/~the slot of what is open
damaged decoy: no new keys~app/core/keychange.blood~0,/^    let held = held_decoy(s)?$/s//    let held = load(s.decoy_slot, s.name)?/~new keys, their confirmation
damaged decoy: no confirmation~app/core/keychange.blood~/^pub fn Stored.confirmed/,/^}/s/held_decoy(s)?/load(s.decoy_slot, s.name)?/~new keys, their confirmation
damaged decoy: no device pinned again~app/core/keychange.blood~/^pub fn Stored.repin_decoy/,/^}/s/held_decoy(s)?/load(s.decoy_slot, s.name)?/~new keys, their confirmation
unread slot: taken for an empty one~app/core/stored.blood~s/else { fail unread() }$/else { return .None }/~slots that cannot be read are no
unread slot: the decoy opens for the vault's name~app/core/stored.blood~s/^        if !known { v.end_keeping_slot(); fail unread() }$//~one read that fails
unread slot: no vault here, where neither could be read~app/core/stored.blood~s/^    if !known { fail unread() }$//; s/^    let other = load(decoy_slot, name)?/    let other: Option<Stored> = if known { load(decoy_slot, name)? } else { .None }/~slots that cannot be read are no
unread slot: refused before the decoy's was looked for~app/core/stored.blood~s/\.None => { known = false }/.None => { fail unread() }/~a name whose slot cannot be read
unread slot: free for another name~app/core/devices.blood~s/app\.stored\.slot_file(slot)?\.is_some()/app.device.Disk.read(app.stored.file_of(slot)?).is_some()/~a vault is not renamed into
unread slot: the decoy's is as none~app/core/stored.blood~s/slot_file(real\.decoy_slot)?/app.device.Disk.read(file_of(real.decoy_slot)?)/~slots that cannot be read are no
taken slot: a vault that is made goes over another~app/core/stored.blood~s/^    if !same \&\& !s\.decoy { fail .*$//~a vault that is made is never
taken slot: a decoy does not go over another one's~app/core/stored.blood~s/if !same \&\& !s\.decoy {/if !same {/~a vault that is made is never
unread file: the main vault counts as another~app/core/stored.blood~s/^    let \.Some(was) = app\.device\.Disk\.checked_read(MAIN) else .*$/    let was = app.device.Disk.read(MAIN)/~the main vault's file: an unlock
unread file: the main vault is said to be gone~app/core/stored.blood~s/{ main_there() == \.Some(false) }/{ !has_main() }/~the main vault's file: an unlock
unread file: the roster is written over~app/core/beside.blood~s/^    if !known { return }$//; s/if known { put(m) }/put(m)/~the roster, the log's copy
unread file: what came goes though the roster was not written~app/core/beside.blood~s/^    if !known { return }$//~the roster, the log's copy
unread file: an empty log over the copy~app/core/beside.blood~s/if !(app\.device\.Disk\.checked_read(LOG) is \.Some(\.None)) {/if app.device.Disk.read(LOG).is_some() {/~the roster, the log's copy
unread file: what came for the lock is written over~app/core/beside.blood~s/if app\.stored\.sure_read(INBOX_LOG)? is/if app.device.Disk.read(INBOX_LOG) is/~the roster, the log's copy
unread file: what came for the lock goes at its second read~app/core/beside.blood~/^pub fn merge_inbox_log/,/^}/s/log_of(b)/log_in(INBOX_LOG)/~the roster, the log's copy
unread file: a new box over the lock's activity~app/core/lockbox.blood~s/if app\.stored\.sure_read(BOX)? is/if app.device.Disk.read(BOX) is/~the activity of the lock
unread file: a new box at the start~app/core/lockbox.blood~s/app\.device\.Disk\.checked_read(BOX) is \.Some(\.None)/app.device.Disk.read(BOX).is_none()/g~the activity of the lock
unread file: the other devices' boxes are written over~app/core/boxes.blood~s/{ if app\.device\.Disk\.checked_read(FILE)? is/{ if app.device.Disk.read(FILE) is/~the activity of the lock
unread file: the number of the last package is forgotten~app/core/brought.blood~s/if app\.stored\.sure_read(app\.beside\.PACKAGE_OF)? is/if app.device.Disk.read(app.beside.PACKAGE_OF) is/~a package that waits
unread file: a package goes when the vault's file is not read~app/core/brought.blood~s/^    if k\.is_empty() \&\& !app\.stored\.no_main() { return false }$//~a package that waits
unread file: what is held for others is written over~app/core/relay.blood~s/= app\.stored\.sure_read(FILE)? else/= app.device.Disk.read(FILE) else/~what is held for the other
unread file: what others used is written over~app/core/relay.blood~s/told_in(app\.stored\.sure_read(TOLD)?)/told()/~what is held for the other
unread file: what others used goes with the roster unread~app/core/relay.blood~s/if app\.beside\.kept_surely()? is/if app.beside.kept() is/~what is held for the other
unread file: this device's uses are written over~app/core/relay.blood~s/^    if app\.device\.Disk\.checked_read(OWN_USES)\.is_none() { return }$//~what is held for the other
unread file: a save joins though its note is not read~app/core/inbox.blood~s/checked_read("$FOLDER\/$at\.meta")? else/read("$FOLDER\/$at.meta") else/~a save whose note cannot be read
unread file: a save is passed on without its note~app/core/inbox.blood~s/let \.Some(said) = app\.device\.Disk\.checked_read("${i\.at}\.meta") else { continue }/let said = app.device.Disk.read("${i.at}.meta")/~a save whose note cannot be read
unread file: the list of what is in the vault is written over~app/core/inbox.blood~s/^    if app\.device\.Disk\.checked_read(DONE)\.is_none() { return }$//~the list of the saves
unread file: a save that is in the vault comes back~app/core/inbox.blood~s/^    if app\.device\.Disk\.checked_read(DONE)\.is_none() { return \.Failed }$//~the list of the saves
unread file: the devices' keys are written over~app/core/inbox.blood~s/ || app\.device\.Disk\.checked_read(PEERS)\.is_none() { return }/ { return }/~the list of the saves
unread file: what comes for a member counts as taken~app/core/member.blood~s/(ship_surely()?, app/(ship(), app/~a membership that cannot be read
unread file: what waits for a member is written over~app/core/member.blood~s/app\.stored\.sure_read(PENDING)?)/app.device.Disk.read(PENDING))/~a membership that cannot be read
unread file: what waits for a member goes~app/core/member.blood~s/^    if app\.device\.Disk\.checked_read(SHIP)\.is_none() || .*$//~a membership that cannot be read
unread file: a member counts as none~app/core/member.blood~s/{ if app\.stored\.sure_read(SHIP)? is/{ if app.device.Disk.read(SHIP) is/~a membership that cannot be read
unread file: an empty store for Get~app/core/fill.blood~s/app\.stored\.sure_read(app\.quick\.STORE)?/app.device.Disk.read(app.quick.STORE)/~Get's store, the codes
unread file: a login into an empty store~app/core/locked.blood~s/else { app\.stored\.sure_read(file)? }$/else { app.device.Disk.read(file) }/~Get's store, the codes
unread file: the codes left are written over~app/core/fill.blood~s/^    if app\.device\.Disk\.checked_read(CODES_OUT)\.is_none() { return false }$//~Get's store, the codes
unread file: the codes left go unread~app/core/fill.blood~s/{ if app\.device\.Disk\.checked_read(CODES_OUT)\.is_some() { all = pieces_left(now); app\.device\.Disk\.remove(CODES_OUT) } }/{ all = pieces_left(now); app.device.Disk.remove(CODES_OUT) }/~Get's store, the codes
unread file: another home's SSH keys are written over~app/core/ssh.blood~s/^    if app\.device\.Disk\.checked_read(LIST)\.is_none() || .*$//~Get's store, the codes
unread file: the SSH keys' names are said to be gone~app/core/ssh.blood~s/app\.device\.Disk\.checked_read(ROOT) is \.Some(\.None)/app.device.Disk.read(ROOT).is_none()/~Get's store, the codes
unread file: the devices asked about are written over~app/core/devices.blood~s/if app\.stored\.sure_read(KEPT)? is/if app.device.Disk.read(KEPT) is/~Get's store, the codes
unread file: no vault here~app/core/device_keys.blood~s/^    let \.Some(roster) = .*$/    let roster = app.device.Disk.read(app.beside.ROSTER)/~whether a vault is here
unread folder: the slots count as none~app/core/stored.blood~s/checked_names("slots") ?? { fail unread() }/names("slots")/~slots that cannot be listed
unread folder: the changed slot is written alone~app/core/stored.blood~s/checked_names("slots") ?? { return false }/names("slots")/~slots that cannot be listed
unread folder: a device with no vault~app/core/stored.blood~s/let \.Some(all) = app\.device\.Disk\.checked_names("slots") else { return false }/let all = app.device.Disk.names("slots")/~slots that cannot be listed
unread folder: Delete vault says nothing of it~app/core/stored.blood~s/^    if !listed { fail unread() }$//~Delete vault from the decoy
empty notes: the name over them stands in them too~app/screens/fields.blood~s/^    let said = if leading { prompt } else { hint }$/    let said = prompt/~empty notes say their name once
Delete vault: what waits and the files are not looked at again~app/core/stored.blood~s/, (app\.inbox\.FOLDER\.clone(), waiting), ("blobs", blobs)\]/]/~Delete vault from the decoy
unread folder: a folder of the disk that cannot be listed is empty~app/core/device.blood~s/if !(kind is std\.sys\.IoKind\.NotFound) || !stands(root) { return \.None }/if !stands(root) { return .None }/~a folder of a real disk
unread folder: a folder that is not there cannot be listed~app/core/device.blood~s/if !(kind is std\.sys\.IoKind\.NotFound) || !stands(root) { return \.None }/if true { return .None }/~a folder of a real disk
copy: kept though what is said of it was not written~app/core/inbox.blood~s/if !app\.device\.Disk\.write("$at\.meta", std\.bytes\.of_str("{$meta}")) || /let _ = app.device.Disk.write("$at.meta", std.bytes.of_str("{$meta}")); if /~a copy is kept with what
copy: it is not taken back~app/core/inbox.blood~s/if app\.device\.Disk\.checked_remove("$at\.bin")\.is_some() { app\.device\.Disk\.remove("$at\.meta") }/app.device.Disk.remove("$at.meta")/~a copy is kept with what
copy: its note goes though the save stays~app/core/inbox.blood~s/if app\.device\.Disk\.checked_remove("$at\.bin")\.is_some() {/if app.device.Disk.checked_remove("$at.bin").is_some() || true {/~a copy is kept with what
copy: an unlock takes the note of one that comes~app/core/inbox.blood~s/ \&\& (end != "\.meta" || is_members(.*) == \.Some(false))//~a copy is kept with what
backup: written over the last one without what was not read~app/core/backup.blood~s/^    if r\.unread > 0 { .*$//~the backup that is written over
backup: a file that is not there holds it up~app/core/backup.blood~s/\.Some(\.None) => ()/.Some(.None) => { r.unread += 1 }/~the backup that is written over
the vault's file unread: said to be again at the first start~app/core/stored.blood~s/let _ = app\.device\.Disk\.write(UNREAD_BEFORE, \[\]); \.Once/let _ = app.device.Disk.write(UNREAD_BEFORE, []); .Again/~the main vault's file at the starts
the vault's file unread: it is not noted~app/core/stored.blood~s/let _ = app\.device\.Disk\.write(UNREAD_BEFORE, \[\]); \.Once/.Once/~the main vault's file at the starts
the vault's file unread: a start that reads it forgets nothing~app/core/stored.blood~s/{ if !(before is \.Some(\.None)) { app\.device\.Disk\.remove(UNREAD_BEFORE) }; return \.No }/{ return .No }/~the main vault's file at the starts
the vault's file unread: this run's own note counts~app/core/stored.blood~s/if noted { \.Once } else { \.Again }/.Again/~the main vault's file at the starts
main file: a damaged one is not put back~app/core/beside.blood~s/^    if reads(now) { return }$/    return/~reads as no vault is put back
main file: one that reads is written over~app/core/beside.blood~s/^    if reads(now) { return }$//~reads and is not what it was
main file: a copy that nothing speaks for is put back~app/core/beside.blood~s/if sum_of(c) != sum || !reads(c) { return }/if !reads(c) { return }/~reads as no vault is put back
main file: put back over what another program did~app/core/beside.blood~s/{ if is_still(now) { let _ = app.places.put/{ if true { let _ = app.places.put/~another program deletes the vault
main file: a sum of what is gone~app/core/beside.blood~s/if sum.is_empty() \&\& is_still(now) {/if sum.is_empty() {/~another program deletes the vault
main file: the copy of a deleted vault stays~app/core/beside.blood~s/^    if there.is_none() { if .*/    if there.is_none() { return }/~another program deletes the vault
main file: the app's start does not look~app/work.blood~s/^    app.beside.mend_main()$//~reads as no vault is put back
main file: a save for one that is not what it was~app/core/inbox.blood~s/^    if base == "main" \&\& app.beside.in_doubt(main)? .*//~reads and is not what it was
main file: the unlock takes its own vault for another~app/core/stored.blood~s/ \&\& !app.beside.was_main(blob)$//~reads and is not what it was
main file: another vault's sum stays for ever~app/core/beside.blood~s/^        if !sum.is_empty() { m.set(VAULT_SUM.*$/        if !sum.is_empty() { if had is .Ok(.Some(o)) { if o.raw(VAULT_SUM) is .Some(v) { m.set(VAULT_SUM, v) } } }/~reads and is not what it was
main file: the copy stays for another vault~app/core/beside.blood~s/for f in \[COPY, /for f in [/~the copy goes with the vault
main file: no sum, and the file is taken as it is~app/core/beside.blood~s/^    if sum.is_empty() \&\& another(copy, now) { return }$//~is taken for neither
main file: no sum, and it is saved for~app/core/beside.blood~s/{ .Some(c) => another(c, vault), .None => true }/{ _ => false }/~is taken for neither
main file: the unlock says nothing of the file~app/core/beside.blood~s/^        if !sum.is_empty() { m.set(VAULT_SUM.*$/        let _ = sum/~is taken for neither
main file: the copy is made at each start~app/core/beside.blood~s/if copy != .Some(now.clone()) \&\& /if /~has a copy from the first start on
the vault's file unread: no way out at the second start~app/own_keys.blood~s/\&\& s\.main_unread == \.Again \&\&/\&\& false \&\&/~the vault's file cannot be read
the vault's file unread: the page at the first start~app/own_keys.blood~s/s\.main_unread == \.Again \&\&/s.main_unread != .No \&\&/~the vault's file cannot be read
backup: a file that could not be read is laid on the folder~app/screens/backup.blood~s/s\.sharing\.auto_unread = read\.unread > 0/s.sharing.auto_unread = false/~the page: a backup, a restore of it, a file that is none, an
the vault's file unread: the page shuts another vault off~app/own_keys.blood~s/ \&\& s\.vaults\.other == 0 \&\& !s\.route\.other//~the vault's file cannot be read
vanished folder: its files count as not there~app/core/device.blood~s/kind is std\.sys\.IoKind\.NotFound \&\& stands(root) {/kind is std.sys.IoKind.NotFound {/~what the app's folder lies on
vanished folder: its lists are empty~app/core/device.blood~s/ || !stands(root) { return \.None }/ { return .None }/~what the app's folder lies on
vanished folder: a file is said to have been gone~app/core/device.blood~s/code == std\.os\.ENOENT \&\& stands(root) {/code == std.os.ENOENT {/~what the app's folder lies on
vanished folder: a new one is made for a file~app/core/device.blood~s/^        if !stands(root) { return false }$//~what the app's folder lies on
vanished folder: a new one is made for a slot~app/core/device.blood~s/\.Some(stands(root) \&\& moved_in(/.Some(moved_in(/~what the app's folder lies on
vanished folder: a new one is made for a lock~app/core/device.blood~s/^        if !stands(root) { f(); return }$//~what the app's folder lies on
vanished folder: a new one is made for the slots' lock~app/core/device.blood~s/if root\.is_empty() || !stands(root) { return }/if root.is_empty() { return }/~what the app's folder lies on
vanished folder: a new device counts as one~app/core/device.blood~s/^    is_folder(over)$/    false/~what the app's folder lies on
vanished folder: one whose parent cannot be told has gone away~app/core/device.blood~s/let .Some(over) = folder_over(\(.*\)) else { return true }/let .Some(over) = folder_over(\1) else { return false }/~a folder whose parent cannot be told
vanished folder: Windows' own mark parts nothing~app/core/device.blood~s/ || (windows \&\& b == '.*') }$/ }/~a folder whose parent cannot be told
vanished folder: the top of a drive loses its mark~app/core/device.blood~s/ || (windows \&\& path.byte(end - 1) == ':')//~a folder whose parent cannot be told
the vault's file unread: a start a moment later counts~app/core/stored.blood~s/ >= UNREAD_APART$/ >= 0/~a start says again only
the vault's file unread: a clock set back never lets it~app/core/stored.blood~s/(if now > first { now - first } else { first - now })/(if now > first { now - first } else { 0 })/~a start says again only
the vault's file unread: the page for an app made anew by itself~app/own_keys.blood~s/ \&\& s\.main_apart//~the vault's file cannot be read
aside: what went is not put back~app/core/places.blood~s/^    for i in 0\.\.went\.len() { .*$//~the old files go aside
aside: it goes on after one that did not go~app/core/places.blood~s/if !all || absent("${r\.0}\/$n") { continue }/if absent("${r.0}\/$n") { continue }; all = true/~the old files go aside
aside: an empty folder stays~app/core/places.blood~s/^    for r in from { if !r\.0\.is_empty() { let _ = try std\.sys\.Fs\.remove(.*$//~the old files go aside
unread file: a save says that there is no vault~app/core/inbox.blood~s/app\.stored\.sure_read("$base\/vault\.bin")? else/app.device.Disk.read("$base\/vault.bin") else/~a save made while locked says
unread file: a vault that cannot be read is none~app/core/stored.blood~s/let f = app\.device\.Disk\.checked_read(MAIN)?; \.Some(f\.is_some())/.Some(app.device.Disk.read(MAIN).is_some())/~the main vault's file at the starts
unread file: a start asks twice~app/work.blood~s/^    s\.has_main = there == \.Some(true)$/    s.has_main = app.stored.has_main()/~a start at which the vault's file is read badly
unread file: a start takes the SSH files away~app/screens/d_ssh.blood~s/ \&\& app\.stored\.no_main() {/ {/~a start at which the vault's file is read badly
unread file: a save takes another way than its own vault~app/screens/with_me.blood~s/!s\.has_main \&\& !s\.unread \&\&/!s.has_main \&\&/~a start at which the vault's file is read badly
unread file: a member says that it is new~app/core/joined.blood~s/let was = app\.member\.ship_surely()?$/let was = app.member.ship()/~a start at which the vault's file is read badly
refused: a package is made of it~app/core/share.blood~s/^    if s\.refused { fail app\.stored\.unwritten() }$//~what the disk refused is given to nobody
refused: a share does not save first~app/core/share.blood~s/\.Saved => if s\.refused {/.Saved => if false {/~what the disk refused is given to nobody
refused: it is not noted~app/saves.blood~s/^    s\.refused = fault\.is_some()$//~what the disk refused is given to nobody
many logins: a part has no end~app/core/session.blood~s/ - from >= o\.opens_for { return false }/ - from >= 86400000000000 { return false }/~opened in parts
many logins: the reading comes after the first part~app/core/session.blood~s/ - from >= o\.opens_for { return false }/ - from >= o.opens_for { return true }/~opened in parts
many logins: a Lock between two parts is not heeded~app/work.blood~s/^    if !s\.open\.there() { s\.end_found(); s\.leave_unlock(); return }$/    if !s.open.there() { return }/~while a large vault opens
many logins: a page with a new key is not locked after~app/work.blood~s/s\.locks_after = s\.is_running("open"); return/return/~a new key's page
many logins: the list shows before that Lock~app/work.blood~s/^fn App\.cover_due(mut s: App) { if s\.lock_due()/fn App.cover_due(mut s: App) { if false/~a new key's page
many logins: a second Lock takes the page away~app/work.blood~s/^            if !(s\.locks_after \&\& s\.open\.there() \&\& s\.after_page()) {$/            if true {/~a new key's page
many logins: the check is kept after a part that failed~app/jobs.blood~s/^        if opening \&\& answer is \.Refused/        if false \&\& answer is .Refused/~while a large vault opens
many logins: a Cancel between two parts is not heeded~app/jobs.blood~s/^        \.Opening { open, came, now, then } => { let _ = s\.start(\.Run,/        .Opening { open, came, now, then } => { let _ = s.start(.App,/~while a large vault opens
L
if [ $# -gt 2 ]; then grep -- "$3" "$to/list" > "$to/some"; mv "$to/some" "$to/list"; fi
rm -f "$to"/part?; touch "$to/part0" "$to/part1" "$to/part2"
n=0
while IFS= read -r line; do printf '%s\n' "$line" >> "$to/part$((n % 3))"; n=$((n + 1)); done < "$to/list"
one() {
    k=$1; ws=$to/ws$k; rm -rf "$ws"; mkdir -p "$ws"
    for part in "$from"/*; do case $part in */ports) ;; *) cp -R "$part" "$ws/";; esac; done
    while IFS='~' read -r what file how test; do
        cp "$ws/$file" "$to/keep$k"
        sed "$how" "$to/keep$k" > "$ws/$file"
        if cmp -s "$to/keep$k" "$ws/$file"; then echo "NOT BROKEN  $what"; continue; fi
        # A test of the slow ones, `slow:` before its name: built for speed, a minute each.
        case $test in slow:*) out=$(cd "$ws" && blood test app -k "${test#slow:}" --tag slow --release --timeout 300000 2>&1);;
            *) out=$(cd "$ws" && blood test app -k "$test" --skip-tag slow 2>&1);; esac
        # None of that name: nothing was tried.
        echo "$out" | grep -q 'picked=0' && { echo "NO TEST  $what"; cp "$to/keep$k" "$ws/$file"; continue; }
        if echo "$out" | grep -qE 'refused=[1-9]'; then echo "DOES NOT BUILD  $what"; echo "$out" | grep rejected | head -2
        elif echo "$out" | grep -qE 'failed=[1-9]'; then echo "caught  $what"
        else echo "MISSED  $what"; fi
        cp "$to/keep$k" "$ws/$file"
    done < "$to/part$k"
}
rm -f "$to"/out*
one 0 > "$to/out0" & one 1 > "$to/out1" & one 2 > "$to/out2" & wait
cat "$to"/out?
rm -f "$to"/part? "$to"/keep? 
! grep -vq '^caught' "$to"/out?
