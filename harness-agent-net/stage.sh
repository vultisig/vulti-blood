#!/bin/sh
# stage.sh OUT: the agent, its tools and the app's network in one workspace, for packages that depend on one another have to be in one. BLOOD_SRC: a clone of
# vultisig/blood with the toolkit of release/pins, for its `cbor` (../blood/ui_app/workspace.sh takes the same).
set -eu
top=$(cd "$(dirname "$0")/.." && pwd); : "${BLOOD_SRC:?a clone of vultisig/blood}"
mkdir -p "$1"; to=$(cd "$1" && pwd); rm -rf "$to/blood" "$to/pkg"; mkdir -p "$to/blood/net/iroh" "$to/blood/helpers"
for p in xchacha mlkem helpers/agent helpers/agent_net net/tls net/secure net/relaymap net/tcaddr net/nacl net/disco net/derp net/wireguard net/tcp6 net/tailcat net/libtailcat net/ways \
    net/nearby net/bonjour net/here net/road net/iroh/relay net/iroh/link net/iroh/node net/iroh/stream net/iroh/quic net/iroh/app; do cp -R "$top/blood/$p" "$to/blood/$p"; rm -rf "$to/blood/$p/.blood"; done
# As the app's workspace: no tests of its QUIC, and none of their calls for C.
find "$to/blood/net/iroh" -name '*_tests.blood' -exec rm {} +
sed -i.was '/test_caps/d; /test_deps/d' "$to/blood/net/iroh/quic/package.blood"
find "$to/blood/net" "$to/blood/xchacha" "$to/blood/mlkem" -name '*.blood' -exec sed -i.was '/^@export(/d' {} +
git -C "$BLOOD_SRC" archive "$(sed -n 's/^BLOOD_UI=//p' "$top/release/pins" | head -1)" pkg/cbor | tar -xf - -C "$to"
sed -i.was 's/name: "cbor", source: .Blood/name: "cbor"/' "$to/blood/net/tcaddr/package.blood"; rm -f "$to/blood/net/tcaddr/package.lock"
find "$to/blood" -name '*.was' -exec rm {} +
# The core in Blood, in the agent's own package, as the app has it in its (../blood/ui_app/workspace.sh): the same ports, and the core's functions called as Blood.
at=$to/blood/helpers/agent_net; ports=$to/ports; mkdir -p "$ports" "$at/mac"
for m in genpass totp usage health psl sites item idscan list_model password_import login_page shares seal unlock cosign emergency sshroot code_import csv picture_key vault sync actlog behind quick pairing passkey share device \
    blob/blob.blood blob/cryp.blood xchacha/xchacha.blood vaults/vaults.blood vaults/text.blood vaults/tables.blood vaults/cryp.blood vaults/base32.blood; do mkdir -p "$ports/blood/$(dirname "$m")"; cp -R "$top/blood/$m" "$ports/blood/$m"; done
find "$ports" \( -name '*_tests.blood' -o -name package.blood -o -name 'seam*.blood' -o -name '*_seam.blood' \) -exec rm {} +
python3 "$top/mac/blood-ffi/gather.py" "$ports/blood" "$at" --app > /dev/null
cp "$top"/mac/blood-ffi/*.blood "$at/mac/"; sed -i.was -e 's/\([^a-z_.]\)item\.text\./\1vault.text./g' "$at"/mac/*.blood
python3 "$top/blood/ui_app/direct.py" "$at/mac" > /dev/null; cp "$top/blood/ui_app/core/call.blood" "$at/call.blood"; rm -rf "$ports" "$at/xchacha"   # the network has that one, as a package
find "$to/blood" -name '*.was' -exec rm {} +
# The tools' test harness (seam/helpers_agent.h) stays out: it names a core that no program here has.
rm "$to"/blood/helpers/agent/seam.blood "$to"/blood/helpers/agent/desk_seam.blood
# No core dump of its memory, which has passwords in it: as of the app's helpers (linux/ui_shell/helpers.sh).
cp "$top/linux/ui_shell/no_dumps_linux.c" "$at/"
# A release build does not hear the runtime's switches either, as no program of ours does (release/switches.py).
if [ "${VB_KIND:-test}" = release ]; then cat "$top/blood/ui_app/in_release/no_switches.c" >> "$at/no_dumps_linux.c"; fi
if [ -n "${VB_AGENT_VERSION:-}" ]; then
    case $VB_AGENT_VERSION in *[!0-9.]*) echo "stage: the version is $VB_AGENT_VERSION" >&2; exit 1 ;; esac
    sed -i.was "s/^const VERSION: str = \"9\.8\.7\"\$/const VERSION: str = \"$VB_AGENT_VERSION\"/" "$at/main.blood"; rm -f "$at/main.blood.was"
    grep -qxF "const VERSION: str = \"$VB_AGENT_VERSION\"" "$at/main.blood" || { echo "stage: main.blood's version is not as expected" >&2; exit 1; }
fi
# The switches of a test build. Without the word the program knows none of them: build.sh looks at that.
[ "${VB_AGENT_TRIAL:-}" != 1 ] || cp "$top/harness-agent-net/trial.blood" "$to/blood/helpers/agent_net/trial.blood"
echo 'Workspace { members: ["blood/xchacha", "blood/mlkem", "blood/net/*", "blood/net/iroh/*", "blood/helpers/agent", "blood/helpers/agent_net", "pkg/cbor"] }' > "$to/workspace.blood"
