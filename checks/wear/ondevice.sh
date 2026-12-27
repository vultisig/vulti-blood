#!/bin/sh
# ondevice.sh COPY ABI/libNAME=LIBRARY.so ...    the app that runs the released engine's tests on Android (ondevice/), with the given libraries.
# COPY: the checkout reach.sh made. Prints the APK's path.
set -eu
here=$(cd "$(dirname "$0")" && pwd); app=$(cd "$1" && pwd)/android; shift; m=$app/ondevice
rm -rf "${m:?}"; mkdir -p "$m/libs"; cp -r "$here"/ondevice/* "$m/"
for x in "$@"; do d=${x%%=*}; mkdir -p "$m/libs/${d%/*}"; cp "${x#*=}" "$m/libs/$d.so"; done
grep -q ondevice "$app/settings.gradle.kts" || echo 'include(":ondevice")' >> "$app/settings.gradle.kts"
(cd "$app" && ./gradlew --offline --console=plain :ondevice:assembleDebug > "$m/log" 2>&1) || { grep -E '^e:|went wrong' -A3 "$m/log" | head -20; exit 1; }
ls "$m"/build/outputs/apk/debug/*.apk
