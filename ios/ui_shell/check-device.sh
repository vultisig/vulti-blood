#!/bin/sh
# Run against the assembled workspace right before the device compile.
# UIKit passes a sixth value with the app group on a physical phone.
set -eu
entry="$1/app/main.blood"
if ! grep -Fq 'let group = app.places.select_home(line[0], line[5]) ?? return 0' "$entry" ||
   ! grep -Fq 'app.device_keys.Real(k.keys, k.drawn, phone_store(), phone_shared())' "$entry" ||
   grep -Fq 'move soft(folder)' "$entry"; then
    echo 'Physical iPhone entry missing. Reassemble with VB_ENCLAVE=1.' >&2
    exit 1
fi

# A signed update can keep the same entitlements but silently select an
# empty vault or a different item within the same Keychain access group.
# Check the assembled Blood app together with the two native callers.
# A phone has the app installed under its own id. A TEST build gets trial names (release/names.py), which this check refuses: a trial on a phone needs an
# app id and profiles of its own. The installed app's names come only on purpose: a release build, or VB_OVER_INSTALLED=yes on the owner's word, and then
# this says what the build will do. The one trial that has an id of its own is the rehearsal of the update from the released app, VB_TRIAL=upgrade.
if [ "${VB_KIND:-test}" != release ]; then
    if [ "${VB_OVER_INSTALLED:-}" = yes ]; then
        echo "THIS TEST BUILD HAS THE INSTALLED APP'S NAMES (VB_OVER_INSTALLED=yes): INSTALLED ON A PHONE IT GOES OVER THAT APP'S VAULT AND KEYS" >&2
    elif [ "${VB_TRIAL:-}" = upgrade ]; then
        echo "This is the rehearsal of the update from the released app (VB_TRIAL=upgrade): it has no installed app's names." >&2
    else
        echo "A device build has the installed app's names only on purpose: VB_KIND=release, or VB_OVER_INSTALLED=yes on the owner's word. A test build is for the simulator." >&2
        exit 1
    fi
fi
own="$1/app/core/own_name.blood"
test -s "$own" || { echo "Missing device identity" >&2; exit 1; }
here=$(cd "$(dirname "$0")" && pwd)
require_line() {
    grep -Fq "$2" "$1" || { echo "Incompatible Vulti Blood $3" >&2; exit 1; }
}
# What each name has to be: the record of the installed app (release/installed) for a build that goes over it, and not what the tree says today; for any other
# build, release/names.py.
if [ "${REPLACES_RELEASED:-}" != yes ] && { [ "${VB_KIND:-test}" = release ] || [ "${VB_OVER_INSTALLED:-}" = yes ]; }; then
    must() { sed -n "s/^$1=//p" "$here/../../release/installed"; }
else must() { python3 "$here/../../release/names.py" --say "$1"; }; fi
team=$(python3 "$here/../../release/names.py" --say TEAM)
for k in PHONE_ID PHONE_GROUP PHONE_SHARED PHONE_KEYS NAME ID SAFARI SHARED; do
    v=$(must $k); [ -n "$v" ] || { echo "No $k to hold the build against" >&2; exit 1; }
    require_line "$own" "pub const $k: str = \"$v\"" "$k"
done
require_line "$own" "pub const TEAM: str = \"$team\"" 'team'
require_line "$entry" "ui_shell.keychain.Store { service: \"$(must PHONE_KEYS)\" }" 'device key service'
require_line "$entry" "ui_shell.keychain.Store { service: \"$(must PHONE_SHARED)\", group: \"$team.$(must PHONE_SHARED)\" }" 'shared key service'
# Without the group nothing can tell a new phone from one whose folder has gone: no start without it, and the first start looks there.
require_line "$entry" 'if line.len() != 6 || !line[5].starts_with("/") { return 0 }' 'app group at the start'
require_line "$entry" 'app.places.first_start(folder, if line.len() == 6 && line[5].starts_with("/") { line[5] } else { "" })' 'first start'
require_line "$entry" 'fn lookups_store() -> Option<ui_shell.keychain.Store> { .Some(phone_shared()) }' 'count of lookups'
require_line "$here/main.m" 'NSString *name = NSBundle.mainBundle.infoDictionary[@"VultiFolder"];' 'folder'
require_line "$here/main.m" 'NSString *home = [NSString stringWithFormat:@"%@/Library/Application Support/%@", NSHomeDirectory(), name];' 'storage path'
# The keys of the earlier experiments are carried over in the installed app alone; every other one takes the group that its Info.plist names, and copies nothing.
require_line "$here/../../mac/ui-shell/keys/TestGroup.h" 'NSString *identifier = @"org.vulti.blood", *service = @"org.vulti.blood";' 'migration service'
require_line "$here/../../mac/ui-shell/keys/TestGroup.h" 'if (![NSBundle.mainBundle.bundleIdentifier isEqual:identifier]) return VBNamedGroup(home);' 'group'
