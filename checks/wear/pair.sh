#!/bin/sh
# pair.sh APP LIBRARY.so WORK [ABI]     the APK of pair/src/Phone.kt: a phone for a watch over Bluetooth, with the released app's engine and link.
# APP: a checkout of the released app (v26.9). LIBRARY.so: its libvulti_ffi.so for the ABI, arm64-v8a unless it is given (x86_64 for an
# emulator: translated ARM code is too slow for the released engine's 15 seconds). Prints the APK's path.
set -eu
here=$(cd "$(dirname "$0")" && pwd); app=$(cd "$1" && pwd); mkdir -p "$3"; w=$(cd "$3" && pwd)
[ -d "$w/app" ] || git clone -q --no-hardlinks "$app" "$w/app"; m=$w/app/android/pair
rm -rf "${m:?}"; abi=${4:-arm64-v8a}; mkdir -p "$m/libs/$abi"; cp -r "$here"/pair/* "$m/"; cp "$2" "$m/libs/$abi/libvulti_ffi.so"
grep -q '":pair"' "$w/app/android/settings.gradle.kts" || echo 'include(":pair")' >> "$w/app/android/settings.gradle.kts"
# SLOW=yes, for a watch in an emulator without KVM: how long the PHONE waits is made longer, in this copy alone: 15 s for the watch's first word, 3 s
# for its answer to an unlock or a code, a minute for its key, half a minute until it has saved its share. The watch app keeps the released limits, the nearby check's 2.2 s among them.
if [ "${SLOW:-}" = yes ]; then python3 - "$w/app/android/vault/src/main/java/com/vulti/engine/CosignPhone.kt" <<'P'
import sys
s = open(sys.argv[1]).read()
for was, now in (("c.setReadTimeout(15_000)", "c.setReadTimeout(180_000)"), ("const val WAIT_MS = 3_000L", "const val WAIT_MS = 60_000L"), ("o.answered.poll(8, TimeUnit.SECONDS)", "o.answered.poll(120, TimeUnit.SECONDS)"),
                 ('"cosign_hello", 60_000)', '"cosign_hello", 600_000)'), ('"cosign_saved", 30_000)', '"cosign_saved", 600_000)')):
    if now not in s: assert s.count(was) == 1, was; s = s.replace(was, now)
open(sys.argv[1], "w").write(s)
P
fi
(cd "$w/app/android" && ./gradlew --console=plain :pair:assembleDebug > "$m/log" 2>&1) || { grep -E '^e:|went wrong' -A3 "$m/log" | head -20; exit 1; }
ls "$m"/build/outputs/apk/debug/*.apk
