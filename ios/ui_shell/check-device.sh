#!/bin/sh
# Run against the assembled workspace right before the device compile.
# UIKit passes a sixth value with the app group on a physical phone.
set -eu
entry="$1/app/entry_keys.blood"
if ! grep -Fq 'let group = app.places.select_home(line[0], line[5]) ?? return 0' "$entry" ||
   ! grep -Fq 'app.device_keys.Real(k.keys, k.drawn, phone_store(), phone_shared())' "$entry" ||
   grep -Fq 'move soft(folder)' "$entry" "$1/app/main.blood"; then
    echo 'Physical iPhone entry missing. Reassemble with VB_ENCLAVE=1.' >&2
    exit 1
fi

# A signed update can keep the same entitlements but silently select an
# empty vault or a different item within the same Keychain access group: that happened on the owner's phone on 30 December, when a build of main
# with the trial's folder and key names was installed over build 26.45 (4420). A device build is under the app's own id, so it must carry exactly
# the names that app's data and keys are found by. They are blood/ui_app/core/own_name.blood's (the one place), and what is checked here is that
# the assembled app has them and that the two native callers, which cannot read that file, say the same.
own="$1/app/core/own_name.blood"
test -s "$own" || { echo "Missing device identity" >&2; exit 1; }
here=$(cd "$(dirname "$0")" && pwd)
require_line() {
    grep -Fq "$2" "$1" || { echo "Incompatible Vulti Blood $3: $1 lacks: $2" >&2; exit 1; }
}
# The entry names no store itself.
require_line "$entry" 'ui_shell.keychain.Store { service: app.own_name.PHONE_KEYS.clone() }' 'device key service'
require_line "$entry" 'ui_shell.keychain.Store { service: app.own_name.PHONE_SHARED.clone(), group: "${app.own_name.TEAM}.${app.own_name.PHONE_SHARED}" }' 'shared key service'
if [ "${REPLACES_RELEASED:-}" != yes ]; then
    # What build 4420 uses, spelled out once more on purpose: a change of own_name.blood that would lose a phone's vault stops here.
    require_line "$own" 'pub const NAME: str = "Vulti Blood"' 'name'
    require_line "$own" 'pub const PHONE_ID: str = "org.vulti.blood"' 'bundle ID'
    require_line "$own" 'pub const PHONE_GROUP: str = "group.org.vulti.blood.shared"' 'app group'
    require_line "$own" 'pub const PHONE_SHARED: str = "org.vulti.blood.shared"' 'shared service'
    require_line "$own" 'pub const PHONE_KEYS: str = "org.vulti.blood"' 'device key service'
    require_line "$here/main.m" 'static NSString *const Name = @"Vulti Blood";' 'folder'
    require_line "$here/main.m" 'NSString *home = [NSString stringWithFormat:@"%@/Library/Application Support/%@", NSHomeDirectory(), Name];' 'storage path'
    require_line "$here/../../mac/ui-shell/keys/TestGroup.h" 'NSString *identifier = @"org.vulti.blood", *service = @"org.vulti.blood";' 'migration service'
fi
