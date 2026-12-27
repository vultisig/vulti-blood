#!/bin/sh
# ondevice.sh COPY ABI/libNAME=LIBRARY.so ...    the app that runs the released engine's tests on Android (ondevice/), with the given libraries.
# COPY: the checkout reach.sh made. Prints the APK's path.
set -eu
here=$(cd "$(dirname "$0")" && pwd); app=$(cd "$1" && pwd)/android; shift; m=$app/ondevice
rm -rf "${m:?}"; mkdir -p "$m/libs"; cp -r "$here"/ondevice/* "$m/"
for x in "$@"; do d=${x%%=*}; mkdir -p "$m/libs/${d%/*}"; cp "${x#*=}" "$m/libs/$d.so"; done
# An emulator without KVM is far slower than a watch: how long the tests wait for something is made 20 times longer, in this copy. The engine's own limits stay.
python3 - "$app/engine-test/Harness.kt" <<'P'
import sys
f = sys.argv[1]; s = open(f).read()
for was, now in (("poll(30, TimeUnit.SECONDS)", "poll(600, TimeUnit.SECONDS)"), ("fun eventually(timeoutMs: Long = 10_000", "fun eventually(timeoutMs: Long = 200_000")):
    if now not in s: assert s.count(was) == 1, was; s = s.replace(was, now)
open(f, "w").write(s)
P
grep -q ondevice "$app/settings.gradle.kts" || echo 'include(":ondevice")' >> "$app/settings.gradle.kts"
(cd "$app" && ./gradlew --offline --console=plain :ondevice:assembleDebug > "$m/log" 2>&1) || { grep -E '^e:|went wrong' -A3 "$m/log" | head -20; exit 1; }
ls "$m"/build/outputs/apk/debug/*.apk
