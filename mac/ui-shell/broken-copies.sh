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
k=0
file=ui_shell/keychain.blood
# Three at a time, each in a folder of its own.
one() {
    k=$((k + 1)); try "$w/$k" "$file" "$1" "$2" > "$w/$k.said" &
    [ $((k % 3)) != 0 ] || wait
}
try() {
    mkdir "$1"; cp -r "$w/pkg" "$all/ui_shell" "$all/ui_keys" "$1/"; echo 'Workspace { members: ["pkg/objc", "ui_shell", "ui_keys"] }' > "$1/workspace.blood"
    sed "$4" "$all/$2" > "$1/$2"
    if cmp -s "$1/$2" "$all/$2"; then echo "$3: nothing was changed"; return; fi
    r=$(cd "$1" && blood test "${2%%/*}" 2>&1 | tail -1)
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
one "a stranger let in at the door" 's/if d.check.allows(raw) {/if d.check.allows(raw) || true {/'
one "a dead app's socket left there" 's/^    let _ = try std.sys.Fs.remove(path)$//'
one "a socket that others may use" 's/0o600/0o666/'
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
