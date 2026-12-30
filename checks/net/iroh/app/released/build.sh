#!/bin/sh
# build.sh TAG_FOLDER JNA_JAR OUT: the released app's core and engine (TAG_FOLDER: vultisig/vulti at a release's tag) and Peer.kt, in OUT.
# Needs cargo and kotlinc. Its libvulti_net is ../released.sh's.
set -eu
here=$(cd "$(dirname "$0")" && pwd); mkdir -p "$3"; out=$(cd "$3" && pwd); cd "$1"
CARGO_TARGET_DIR=$out/target cargo build --release --locked -p vulti-ffi
kotlinc bindings/kotlin/uniffi/vulti_ffi/vulti_ffi.kt android/vault/src/main/java/com/vulti/engine/*.kt android/engine-test/*.kt "$here/Peer.kt" -cp "$2" -include-runtime -d "$out/peer.jar"
