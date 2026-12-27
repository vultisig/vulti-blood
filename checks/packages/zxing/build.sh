#!/bin/sh
# build.sh APP ZXING.jar OUT: the port as a C library, and the app's own
# Pdf417.kt and QrCodes.kt (from the clone APP, unchanged) over ZXing's jar.
set -eu; rm -f "$3/libzxing.so"
here=$(cd "$(dirname "$0")" && pwd); app=$1; jar=$2; mkdir -p "$3"; out=$(cd "$3" && pwd)
(cd "$here/../../../blood/pkg_zxing" && blood build . --emit cdylib --release -o "$out/libzxing.so") &
kotlinc -nowarn -cp "$jar" "$here"/kotlin/*.kt "$app/android/vault/src/main/java/com/vulti/app/Pdf417.kt" "$app/desktop/src/main/kotlin/com/vulti/desktop/core/QrCodes.kt" -include-runtime -d "$out/zx.jar"
cp "$jar" "$out/original.jar"
wait
