#!/bin/sh
# jar.sh engine <checkout of vultisig/vulti> <out.jar>            that version's engine and its engine-test, all as they are
# jar.sh desk <checkout> <engine.jar> <out.jar>                  that version's desktop store, as it is
# jar.sh driver <engine.jar> <classes of Side and Net> <out.jar>  Driver.kt over it
set -eu
here=$(cd "$(dirname "$0")" && pwd) jna=${JNA:-/opt/vt/jna-5.17.0.jar}; export JAVA_OPTS=-Xmx3g
case $1 in
engine) v=$2
    # The app at 3f6bfc16 is built with the core's own rules (src/rust/on), as it ships.
    on=$(ls "$v"/android/vault/src/rust/on/*.kt 2>/dev/null || true)
    kotlinc "$v"/bindings/kotlin/uniffi/vulti_ffi/vulti_ffi.kt "$v"/android/vault/src/main/java/com/vulti/engine/*.kt "$v"/android/engine-test/*.kt $on -cp "$jna" -nowarn -d "$3" ;;
desk) k=$2/desktop/src/main/kotlin/com/vulti/desktop/core; kotlinc "$k/DesktopStore.kt" "$k/Fs.kt" -cp "$jna:$3" -nowarn -d "$4" ;;
driver) two=; ! unzip -l "$2" | grep -q ' MemoryHomes.class' || two=$here/Two.kt
    kotlinc "$here/Driver.kt" $two -cp "$jna:$2:$3" -nowarn -d "$4" ;;
esac
