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
# The switches of a test build. Without the word the program knows none of them: build.sh and build-linux.sh look at that.
[ "${VB_AGENT_TRIAL:-}" != 1 ] || cp "$top/harness-agent-net/trial.blood" "$to/blood/helpers/agent_net/trial.blood"
echo 'Workspace { members: ["blood/xchacha", "blood/mlkem", "blood/net/*", "blood/net/iroh/*", "blood/helpers/agent", "blood/helpers/agent_net", "pkg/cbor"] }' > "$to/workspace.blood"
