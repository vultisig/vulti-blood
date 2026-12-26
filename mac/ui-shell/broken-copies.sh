#!/bin/sh
# Copies of blood/ui_shell/keychain.blood with one thing broken in each: the tests must fail on every one.
#   BLOOD_SRC=<clone of github.com/anomalyco/blood at v0.0.23> mac/ui-shell/broken-copies.sh
set -eu
here=$(cd "$(dirname "$0")" && pwd); pkg=$(cd "$here/../../blood/ui_shell" && pwd)
: "${BLOOD_SRC:?a clone of upstream at v0.0.23}"
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
w=$(mktemp -d); trap 'rm -rf "$w"' EXIT
git -C "$BLOOD_SRC" archive v0.0.23 pkg/objc | tar -xf - -C "$w"
echo 'Workspace { members: ["pkg/objc", "ui_shell"] }' > "$w/workspace.blood"
bad=0
one() {
    rm -rf "$w/ui_shell"; cp -r "$pkg" "$w/ui_shell"
    sed "$2" "$pkg/keychain.blood" > "$w/ui_shell/keychain.blood"
    if cmp -s "$w/ui_shell/keychain.blood" "$pkg/keychain.blood"; then echo "$1: nothing was changed"; bad=1; return; fi
    r=$(cd "$w" && blood test ui_shell 2>&1 | tail -1)
    case "$r" in *" refused=0"*) ;; *) echo "$1: does not compile"; bad=1; return ;; esac
    case "$r" in *" failed=0 "*) echo "$1: NOT CAUGHT"; bad=1 ;; *) echo "$1: caught" ;; esac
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
exit $bad
