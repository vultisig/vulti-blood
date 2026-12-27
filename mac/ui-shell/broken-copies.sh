#!/bin/sh
# Copies of blood/ui_shell and blood/ui_keys with one thing broken in each (the keychain's rules, the caller check, which key
# is used and when one is made): the tests must fail on every one.
#   BLOOD_SRC=<clone of github.com/anomalyco/blood at v0.0.23> mac/ui-shell/broken-copies.sh
set -eu
here=$(cd "$(dirname "$0")" && pwd); all=$(cd "$here/../../blood" && pwd)
: "${BLOOD_SRC:?a clone of upstream at v0.0.23}"
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
w=$(mktemp -d); trap 'rm -rf "$w"' EXIT
git -C "$BLOOD_SRC" archive v0.0.23 pkg/objc | tar -xf - -C "$w"
# On a Mac the tests of ui_keys link the Swift library.
lib=
if [ "$(uname -s)" = Darwin ]; then
    lib=$w/libvulti_keys.a
    xcrun swiftc -swift-version 5 -O -parse-as-library -target arm64-apple-macos15.0 -module-name VultiKeys \
        -emit-library -static "$here/keys/DeviceKeys.swift" -o "$lib"
fi
k=0; jobs=$(getconf _NPROCESSORS_ONLN)
file=ui_shell/keychain.blood
# As many at a time as there are processors, each in a folder of its own.
one() {
    k=$((k + 1)); try "$w/$k" "$file" "$1" "$2" > "$w/$k.said" &
    [ $((k % jobs)) != 0 ] || wait
}
try() {
    mkdir "$1"; cp -r "$w/pkg" "$all/ui_shell" "$all/ui_keys" "$1/"; echo 'Workspace { members: ["pkg/objc", "ui_shell", "ui_keys"] }' > "$1/workspace.blood"
    if [ -n "$lib" ]; then mkdir -p "$1/ui_keys/vendor/lib"; cp "$lib" "$1/ui_keys/vendor/lib/"; fi
    sed "$4" "$all/$2" > "$1/$2"
    if cmp -s "$1/$2" "$all/$2"; then echo "$3: nothing was changed"; return; fi
    # Blood keeps 90 MB for each folder it has seen; here that goes with the copy.
    r=$(cd "$1" && BLOOD_CACHE_DIR="$1.cache" blood test "${2%%/*}" 2>&1 | tail -1)
    rm -rf "$1" "$1.cache"
    case "$r" in *" refused=0"*) ;; *) echo "$3: does not compile"; return ;; esac
    case "$r" in *" failed=0 "*) echo "$3: NOT CAUGHT" ;; *) echo "$3: caught" ;; esac
}
one "no second place" 's/if last != NO_ENTITLEMENT { break }/break/'
one "second place after any refusal" 's/if last != NO_ENTITLEMENT { break }//'
one "a locked keychain read as empty" 's/let other = .*/let other = true/'
one "a co-signer's refused read as empty" 's/ && !s.passcode)/)/'
one "a co-signer's item in the login keychain" 's/{ data_protection || !s.passcode }/{ true }/'
one "set does not delete" 's/^    let gone = s.delete(account)$/    let gone = Gone.Gone/'
one "a co-signer's item without the passcode rule" 's/if s.passcode { .Passcode } else { .Unlocked }/.Unlocked/'
one "the login keychain not told" 's/if dp { Kept.Kept } else { Kept.LoginKeychain }/Kept.Kept/'
one "the access group dropped" 's/group: s.group.clone()/group: ""/'
one "a refused delete told as done" 's/^        if !none \&\& refused is .None { refused = .Some(status) }$/        any = true/'
one "a refused delete told as missing" 's/^        if !none \&\& refused is .None { refused = .Some(status) }$//'
one "not allowed taken for not there" 's/let none = status == NOT_FOUND ||/let none = status == NOT_FOUND || status == NOT_OURS ||/'
one "a delete refused in one place forgotten" 's/match refused { .Some(status) => .Refused { status }, .None => if any/match refused { .Some(status) if !any => .Refused { status }, _ => if any/'
one "a replacement silent about the old value" 's/_ => .OldLeft { status } }$/_ => kept }/'
one "a replacement refused for the wrong reason" 's/match kept { .Refused { .. } => .Refused { status }/match kept { .Refused { .. } => kept/'
one "a co-signer's delete taken for done" 's/ || (status == NO_ENTITLEMENT \&\& !s.passcode)$/ || status == NO_ENTITLEMENT/'
one "no words for a refused delete" 's/^        .Refused { status } => .Some("Keychain delete failed.*/        .Refused { .. } => .None/'
file=ui_shell/peer.blood
one "the caller's place not looked at" 's/^    Code.same(path, c.executable)$/    path.len() > 0/'
one "an unsigned caller let in" 's/let .Some(path) = Code.valid_at(token, requirement) else { return false }/let path = Code.valid_at(token, requirement) ?? "\/A\/Vulti Blood.app\/Contents\/MacOS\/vulti-mcp"/'
one "the identifier not asked for" 's/ and identifier \\"${c.identifier}\\"//'
one "the team not asked for" 's/ and certificate leaf\[subject.OU\] = \\"$team\\"//'
one "another anchor" 's/anchor apple generic and identifier/anchor trusted and identifier/'
one "another word of the token" 's/t.words\[5\]/t.words[4]/'
one "launchd taken for a browser" 's/parent <= 1/parent < 1/'
one "a browser's team left out" 's/"KL8N8XSYF4"/"XXXXXXXXXX"/'
one "any one signer for a browser" 's/ or "/ and "/'
file=ui_shell/door.blood
one "a dead run's socket left there" 's/^    let _ = try std.sys.Fs.remove(path)$//'
one "a living run's lock not asked" 's/if (try std.sys.Fs.lock(fd, .ExclusiveNonBlocking)) is .Ok(_) {/if true {/'
one "the lock let go at once" 's/^            let file = which(path)$/            let file = which(path); let _ = try std.sys.Fs.lock(lock, .Unlock)/'
one "another app's socket taken" 's/^    if std.text.from_utf8_lossy(said) != there {.*$//'
one "its own socket not written down" 's/std.bytes.of_str(file))?/std.bytes.of_str(""))?/'
one "another's socket taken away at the end" 's/if !file.is_empty() \&\& which(path) == file {/if true {/'
one "the lock for every account" 's/.ReadWriteCreateNoFollow, 0o600)/.ReadWriteCreateNoFollow, 0o644)/'
one "a stranger let in at the door" 's/if d.check.allows(raw) {/if d.check.allows(raw) || true {/'
one "a socket that others may use" 's/0o600/0o666/'
file=ui_shell/account_door.blood
one "another account's program let in" 's/if who == Account.mine() {/if who != 0 {/'
one "root let in" 's/if who == Account.mine() {/if who == Account.mine() || who == 0 {/'
one "nobody known let in" 's/if Account.of(fd) is .Some(who) {/let who = Account.of(fd) ?? Account.mine(); if true {/'
one "the caller without its name" 's/ui_shell.asker.program(fd.borrow().raw_fd())/""/'
file=ui_shell/panel.blood
one "a file of any size read" 's/if size > most {/if false {/;s/if bytes.len() > most {/if false {/'
one "a cancelled panel taken for a failure" 's/^    if all.is_empty() { return .Cancelled }$/    if all.is_empty() { return .Failed }/'
one "a failed write told as saved" 's/ else { (.Failed, path.clone()) }$/ else { (.Saved, path.clone()) }/'
one "any file taken for a password file" 's/^        .Csv => \[.*/        .Csv => []/'
file=ui_shell/kept.blood
one "a way out of the kept folder" 's/ \&\& !name.contains("\/")//'
one "the folder itself as a name" 's/ \&\& name != "."//'
file=ui_shell/reminder.blood
one "a save told at once" 's/const AGE: i64 = 12 \* 3600/const AGE: i64 = 0/'
one "a reminder in the past" 's/std.num.max(oldest + AGE, now)/oldest + AGE/'
one "ten o clock in Greenwich" 's/due + Notices.offset(due)/due/'
one "ten o clock missed by a second" 's/> HOUR \* 3600/>= HOUR * 3600/'
one "a leap year forgotten" 's/doe \/ 1460/0/'
one "old reminders left" 's/^            Notices.take_back(names, false)$//'
one "what is shown stays when nothing waits" 's/.None => Notices.take_back(names, true)/.None => Notices.take_back(names, false)/'
file=ui_shell/picture.blood
one "the place of a photo kept" 's/marker >= 0xE1/marker >= 0xE2/'
one "comments kept" 's/ || marker == 0xFE)/)/'
one "colours lost" 's/if colours || /if /'
one "a cut JPEG taken" 's/if len < 2 || i + 2 + len > b.len() {/if len < 2 {/'
one "text in a PNG kept" 's/for kind in \["IHDR",/for kind in ["tEXt", "IHDR",/'
one "what follows a PNG kept" 's/if last { break }//'
one "a photo over the limit" 's/if clean.len() <= most {/if true {/'
one "a photo larger than any" 's/std.num.min(longest, MOST_PIXELS)/longest/'
one "a page by its short side" 's/if w > h { w } else { h }/if w > h { h } else { w }/'
one "a page without a size" 's/if !(w > 0.0 \&\& h > 0.0) { return .None }//'
file=ui_shell/open.blood
one "a file opened as a site" 's/if is_web(url) {/if true {/'
one "two addresses in one" 's/if c <= 32 || /if /'
one "a browser that is not there" 's/Elsewhere.has(b.id) \&\& Elsewhere.open/Elsewhere.open/'
one "a page in another browser" 's/Elsewhere.open(b.page, .Some(b.id.clone()))/Elsewhere.open(b.page, .None)/'
file=ui_shell/listed.blood
one "one login's name for a site of two" 's/if names.len() == 1 { names/if names.len() >= 1 { names/'
one "a login that is gone still offered" 's/ \&\& names.contains(p.label)//'
one "two suggestions taken for a choice" 's/if n == 1 {/if n >= 1 {/'
one "a site that had none gets one" 's/had.is_empty() || //'
one "the old suggestion stays" 's/^    let _ = List.remove(had)$//'
file=ui_shell/words.blood
one "a time to come" 's/counted(std.num.min(at, now), now)/counted(at, now)/'
one "today in Greenwich" 's/at + Words.offset(at)/at/'
one "a Mac without a name" 's/Words.computer() ?? "Mac"/Words.computer() ?? ""/'
file=ui_shell/asker.blood
one "lines of its own in a program's name" 's/if c >= 32 \&\& c != 127 {/if true {/'
one "the same name twice" 's/if by == own { own } else {/if false { own } else {/'
one "launchd named as the one that asks" 's/if parent <= 1 { return own }//;s/let .Some((by, _)) = Processes.about(parent) else { return own }/let (by, _) = Processes.about(parent) ?? ("launchd", 0)/'
one "a word beside the name" 's/64u64..96u64/60u64..96u64/'
file=ui_shell/show.blood
one "the menu upside down" 's/if from_top { s }/if !from_top { s }/'
file=ui_shell/bell.blood
one "a bell that rings on for ever" 's/^            .Ok(n) => if n <= 0 { return }$/            .Ok(_) => return/'
one "a bell that says something" 's/\[1u8\]/[2u8]/'
one "a bell that nobody hears" 's/let _ = try std.os.Libc.write(b.rings, \[1u8\])/()/'
file=ui_shell/lock_on.blood
one "the Mac let go before the app has locked" 's/^    h.given = held$/    if held != 0 { Power.allow(held) }/'
one "the Mac never let go" 's/if h.given != 0 { Power.allow(h.given); h.given = 0 }/h.given = 0/'
one "the Mac held after the end" 's/^    while h.next() is .Some(_) {}$//'
one "said twice" 's/Power.allow(h.given); h.given = 0 }/Power.allow(h.given) }/;s/^    h.given = held$/    if held != 0 { h.given = held }/'
one "another account does not lock" 's/{ e != .Front }/{ e != .Front \&\& e != .OtherAccount }/'
file=ui_shell/exchange.blood
one "a token of another length is spent" 's/if token.len() == TOKEN { move Rows.bought(token) } else { .None }/move Rows.bought(token)/'
file=ui_shell/fetch.blood
one "a page asked without https" 's/^    if !is_public(url) { return .None }$//'
one "a password in an address" 's/^        if b\[i\] == 64 { return false }$//'
one "http taken for https" 's/ || !(b\[4\] == 115 || b\[4\] == 83)//;s/let https = std.bytes.of_str("https:\/\/")/let https = std.bytes.of_str("http:\/\/")/'
one "more of the hash than five digits" 's/if b.len() != 5 {/if b.len() < 5 {/'
one "a prefix that is none" 's/^    for c in b { if !((c >= 48.*$//'
one "the breach check without its padding" 's/("Add-Padding", "true"), //'
one "the breach check sent on elsewhere" 's/most: RANGE, redirects: false/most: RANGE, redirects: true/'
one "another status taken" 's/status == 200 \&\& /status >= 200 \&\& /'
one "a reply that says it is too long" 's/ || length.to_u64() <= most)/ || true)/'
one "a reply that is too long and did not say so" 's/ || l.body.len() + more.len() > l.most//'
one "a stand-in without the limit" 's/if body.len() <= most {/if true {/'
file=ui_shell/jobs.blood
one "a file that stayed told as gone" 's/^        .Trash { path } => .*/        .Trash { path } => { let _ = ui_shell.kept.Files.trash(path); Answer.Yes }/'
one "a write that failed told as done" 's/^            yes(ui_shell.kept.Files.write(bookmark, name, bytes))$/            let _ = ui_shell.kept.Files.write(bookmark, name, bytes); Answer.Yes/'
one "a file that was not shown told as seen" 's/if Person.look(path, gone) { .Yes } else { .Failed }/{ let _ = Person.look(path, gone); Answer.Yes }/'
one "a share menu that was closed told as shared" 's/.Dismissed => .Cancelled, .Failed => .Failed }$/.Dismissed => .Yes, .Failed => .Failed }/'
one "a share menu that was not shown told as closed" 's/.Dismissed => .Cancelled, .Failed => .Failed }$/.Dismissed => .Cancelled, .Failed => .Cancelled }/'
one "a camera started unasked" 's/if !Person.camera_allowed() { .No } else/if false { .No } else/'
one "a camera left running" 's/{ Person.camera_stop(camera); .Yes }/.Yes/'
one "Safari's silence taken for off" 's/.None => .Unknown }$/.None => .No }/'
file=ui_shell/words.blood
one "a time ago cut off" 's/largest(Calendar.between(Calendar.last_second(l.0, now), at)) ?? l/l/'
one "half an hour not rounded" 's/if s % 3600 \/ 60 >= half { 1 }/if false { 1 }/'
one "a leading nought" 's/if !twice {/if true {/'
one "a nought taken from the chosen time" 's/^    if of_24(pattern) != of_24(own) { return pattern.clone() }$//'
one "quoted text narrowed" 's/let twice = !quoted \&\& /let twice = /'
file=ui_shell/shared.blood
one "a link read as a file" 's/std.sys.Fs.open(at, .ReadNonBlockNoFollow)?$/std.sys.Fs.open(at, .ReadNonBlock)?/'
one "a pipe waited on" 's/let fd = std.sys.Fs.open(at, .ReadNonBlockNoFollow)?$/let fd = std.sys.Fs.open(at, .Read)?/'
one "a linked folder walked through" 's/^        if !is_folder(at) { return .None }$//'
one "a file's owner made up" 's/owner: std.sys.stat_uid(st), bytes/owner: 0, bytes/'
one "the owner of a file too long told" 's/ || m.len > most { return .None }/ { return .None }/'
one "a path that leads out" 's/if p.is_empty() || p == "." || p == ".." { return .None }/if p.is_empty() || p == "." { return .None }/'
one "a file for one account alone" 's/\(borrow().raw_fd(), \)0o644)?/\10o600)?/'
one "a folder for one account alone" 's/\(borrow().raw_fd(), \)0o777)?/\10o755)?/'
one "written through what lies there" 's/std.sys.Fs.rename(next, "$folder\/$name")/std.sys.Fs.write("$folder\/$name", bytes.to_vec())/'
one "the whole gecos for a name" 's/let f = full\[0..full.find(",") ?? full.len()\]/let f = full[0..full.len()]/'
file=ui_keys/keys.blood
one "a locked Enclave item taken for none" 's/^    if enclave.status() is .Some(status) { return .Unavailable { status } }$//'
one "a locked seed taken for none" 's/^    if pq.status() is .Some(status) { return .Unavailable { status } }$//'
one "a new seed on a device with a vault" 's/if seed is .None \&\& !vault_here/if seed is .None/'
one "a new key on a device with a vault" 's/^    if vault_here {$/    if false {/'
one "a seed of any length" 's/if b.len() == SEED_LEN { .Some(copied/if true { .Some(copied/'
one "a key that was not kept is used" 's/if !(s.add(in_software, k.stored.view_of()) is .Refused { .. })/let _ = s.add(in_software, k.stored.view_of()); if true/'
one "a quick key made beside a locked keychain" 's/if !create || locked/if !create/'
one "a quick key made unasked" 's/if !create || locked/if locked/'
one "the SSH places mixed up" 's/1 => .Some(.SecureEnclave), 2 => .Some(.Software)/2 => .Some(.SecureEnclave), 1 => .Some(.Software)/'
one "another SSH account" 's/for i in 0..16 { b.push_hex/for i in 0..15 { b.push_hex/'
one "the quick key signs" 's/if k.kind == .Quick { return false }//'
file=ui_keys/move.blood
one "the old key gone although the new one is not there" 's/^    if put != .Done { return put }$/    if put != .Done { let _ = old.delete(account); return put }/'
one "the old key left behind" 's/^    match old.delete(account) .*/    .Done/'
one "an old key that stays not told" 's/.Refused { status } => .OldLeft { status } }$/.Refused { .. } => .Done }/'
one "a copy left on the way not told" 's/^            .Refused { status } => Move.Stays { left: .Some(status) }$/            .Refused { .. } => Move.Stays { left: .None }/'
one "a key at the new place written over" 's/^    if move there is .Some(b) { b.zeroize(); return .Done }$/    if move there is .Some(b) { b.zeroize() }/'
one "the login keychain taken for the shared group" 's/^            .Gone | .Missing => Move.Stays { left: .None }$/            .Gone | .Missing => Move.Done/'
one "the new key not read back" 's/^    let same = .*/    let same = true/'
one "a file written over" 's/ \&\& !(std.sys.Fs.exists(to) ?? true)//'
one "the inbox left behind" 's/"vault.bin", "inbox"/"vault.bin", "other2"/'
wait
for i in $(seq "$k"); do cat "$w/$i.said"; done
[ "$(cat "$w"/*.said | grep -c ': caught$')" = "$k" ]
