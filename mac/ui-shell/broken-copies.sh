#!/bin/sh
# Copies of blood/ui_shell with one thing broken in each (the keychain's rules, the caller check): the tests must fail on every one.
#   BLOOD_SRC=<clone of github.com/anomalyco/blood at v0.0.23> mac/ui-shell/broken-copies.sh
set -eu
here=$(cd "$(dirname "$0")" && pwd); pkg=$(cd "$here/../../blood/ui_shell" && pwd)
: "${BLOOD_SRC:?a clone of upstream at v0.0.23}"
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
w=$(mktemp -d); trap 'rm -rf "$w"' EXIT
git -C "$BLOOD_SRC" archive v0.0.23 pkg/objc | tar -xf - -C "$w"
k=0
file=keychain.blood
# Three at a time, each in a folder of its own.
one() {
    k=$((k + 1)); try "$w/$k" "$file" "$1" "$2" > "$w/$k.said" &
    [ $((k % 3)) != 0 ] || wait
}
try() {
    mkdir "$1"; cp -r "$w/pkg" "$pkg" "$1/"; echo 'Workspace { members: ["pkg/objc", "ui_shell"] }' > "$1/workspace.blood"
    sed "$4" "$pkg/$2" > "$1/ui_shell/$2"
    if cmp -s "$1/ui_shell/$2" "$pkg/$2"; then echo "$3: nothing was changed"; return; fi
    r=$(cd "$1" && blood test ui_shell 2>&1 | tail -1)
    case "$r" in *" refused=0"*) ;; *) echo "$3: does not compile"; return ;; esac
    case "$r" in *" failed=0 "*) echo "$3: NOT CAUGHT" ;; *) echo "$3: caught" ;; esac
}
one "no second place" 's/if last != NO_ENTITLEMENT { break }/break/'
one "second place after any refusal" 's/if last != NO_ENTITLEMENT { break }//'
one "a locked keychain read as empty" 's/let other = .*/let other = true/'
one "a co-signer's refused read as empty" 's/ && !s.passcode)/)/'
one "a co-signer's item in the login keychain" 's/{ data_protection || !s.passcode }/{ true }/'
one "set does not delete" 's/^        s.delete(account)$//'
one "a co-signer's item without the passcode rule" 's/if s.passcode { .Passcode } else { .Unlocked }/.Unlocked/'
one "the login keychain not told" 's/if dp { Kept.Kept } else { Kept.LoginKeychain }/Kept.Kept/'
one "the access group dropped" 's/group: s.group.clone()/group: ""/'
file=peer.blood
one "the caller's place not looked at" 's/^    Code.same(path, c.executable)$/    path.len() > 0/'
one "an unsigned caller let in" 's/let .Some(path) = Code.valid_at(token, requirement) else { return false }/let path = Code.valid_at(token, requirement) ?? "\/A\/Vulti Blood.app\/Contents\/MacOS\/vulti-mcp"/'
one "the identifier not asked for" 's/ and identifier \\"${c.identifier}\\"//'
one "the team not asked for" 's/ and certificate leaf\[subject.OU\] = \\"$team\\"//'
one "another anchor" 's/anchor apple generic and identifier/anchor trusted and identifier/'
one "another word of the token" 's/t.words\[5\]/t.words[4]/'
one "launchd taken for a browser" 's/parent <= 1/parent < 1/'
one "a browser's team left out" 's/"KL8N8XSYF4"/"XXXXXXXXXX"/'
one "any one signer for a browser" 's/ or "/ and "/'
wait
for i in $(seq "$k"); do cat "$w/$i.said"; done
[ "$(cat "$w"/*.said | grep -c ': caught$')" = "$k" ]
