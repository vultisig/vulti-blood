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
# A phone has the app installed under its own id. A TEST build gets trial names (release/names.py), which this check refuses below: a trial on a
# phone needs an app id and profile of its own. The installed app's names come only on purpose: a release build, or VB_OVER_INSTALLED=yes on the
# owner's word, and then this says what the build will do.
if [ "${VB_KIND:-test}" != release ]; then
    if [ "${VB_OVER_INSTALLED:-}" = yes ]; then
        echo "THIS TEST BUILD HAS THE INSTALLED APP'S NAMES (VB_OVER_INSTALLED=yes): INSTALLED ON A PHONE IT GOES OVER THAT APP'S VAULT AND KEYS" >&2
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
require_line "$own" 'pub const PHONE_ID: str = "org.vulti.blood"' 'bundle ID'
require_line "$own" 'pub const PHONE_GROUP: str = "group.org.vulti.blood.shared"' 'app group'
require_line "$own" 'pub const PHONE_SHARED: str = "org.vulti.blood.shared"' 'shared service'
require_line "$entry" 'ui_shell.keychain.Store { service: "org.vulti.blood" }' 'device key service'
# Without the group nothing can tell a new phone from one whose folder has gone: no start without it, and the first start looks there.
require_line "$entry" 'if line.len() != 6 || !line[5].starts_with("/") { return 0 }' 'app group at the start'
require_line "$entry" 'app.places.first_start(folder, if line.len() == 6 && line[5].starts_with("/") { line[5] } else { "" })' 'first start'
require_line "$entry" 'ui_shell.keychain.Store { service: "org.vulti.blood.shared", group: "243DQ8379V.org.vulti.blood.shared" }' 'shared key service'
require_line "$entry" 'fn lookups_store() -> Option<ui_shell.keychain.Store> { .Some(phone_shared()) }' 'count of lookups'
require_line "$here/main.m" 'static NSString *const Name = @"Vulti Blood";' 'folder'
require_line "$here/main.m" 'NSString *home = [NSString stringWithFormat:@"%@/Library/Application Support/%@", NSHomeDirectory(), Name];' 'storage path'
require_line "$here/../../mac/ui-shell/keys/TestGroup.h" 'NSString *identifier = @"org.vulti.blood", *service = @"org.vulti.blood";' 'migration service'
require_line "$own" 'pub const NAME: str = "Vulti Blood"' 'app name'
require_line "$own" 'pub const ID: str = "org.vulti.blood"' 'app identifier'
require_line "$own" 'pub const SAFARI: str = "org.vulti.blood.safari"' 'Safari identifier'
require_line "$own" 'pub const SHARED: str = "org.vulti.blood.shared"' 'shared identifier'
