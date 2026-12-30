#!/bin/sh
# build.sh TAG_FOLDER JARS OUT: the released app's core and engine (TAG_FOLDER: vultisig/vulti at a release's tag) and Peer.kt, in OUT, with the released
# desktop app's own Bonjour (desktop/.../Mdns.kt over JmDNS) for `near`. JARS, with colons: jna 5.17.0, jmdns 3.6.5, slf4j-api 2.0.7.
# Needs cargo and kotlinc. Its libvulti_net is ../released.sh's.
set -eu
here=$(cd "$(dirname "$0")" && pwd); mkdir -p "$3"; out=$(cd "$3" && pwd); cd "$1"
CARGO_TARGET_DIR=$out/target cargo build --release --locked -p vulti-ffi
# Its test's device looks at a network in memory; with VB_NEAR it has the one that the desktop app has.
mkdir -p "$out/test"; cp android/engine-test/*.kt "$out/test/"
sed -i -e 's/net\.finder,/(if (NEAR) com.vulti.desktop.core.JmdnsHubFinder() else net.finder),/' -e 's/net\.advertiser(),/(if (NEAR) com.vulti.desktop.core.JmdnsAdvertiser() else net.advertiser()),/' \
    -e 's/net\.syncAdvertiser(),/(if (NEAR) com.vulti.desktop.core.JmdnsSyncAdvertiser() else net.syncAdvertiser()),/' -e 's/net\.syncBrowser(name),/(if (NEAR) com.vulti.desktop.core.JmdnsSyncBrowser() else net.syncBrowser(name)),/' "$out/test/Harness.kt"
echo 'val NEAR = System.getenv("VB_NEAR") != null' >> "$out/test/Harness.kt"
[ "$(grep -c 'if (NEAR)' "$out/test/Harness.kt")" = 2 ]
kotlinc bindings/kotlin/uniffi/vulti_ffi/vulti_ffi.kt android/vault/src/main/java/com/vulti/engine/*.kt "$out/test"/*.kt desktop/src/main/kotlin/com/vulti/desktop/core/Mdns.kt "$here/Peer.kt" -cp "$2" -include-runtime -d "$out/peer.jar"
