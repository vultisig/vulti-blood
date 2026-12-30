#!/bin/sh
# pair.sh APP LIBRARY.so WORK [ABI]     the APK of pair/src/Phone.kt: a phone for a watch over Bluetooth, with the released app's engine and link.
# APP: a checkout of the released app (v26.9). LIBRARY.so: its libvulti_ffi.so for the ABI, arm64-v8a unless it is given (x86_64 for an
# emulator: translated ARM code is too slow for the released engine's 15 seconds). Prints the APK's path.
set -eu
here=$(cd "$(dirname "$0")" && pwd); app=$(cd "$1" && pwd); mkdir -p "$3"; w=$(cd "$3" && pwd)
[ -d "$w/app" ] || git clone -q --no-hardlinks "$app" "$w/app"; m=$w/app/android/pair
rm -rf "${m:?}"; abi=${4:-arm64-v8a}; mkdir -p "$m/libs/$abi"; cp -r "$here"/pair/* "$m/"; cp "$2" "$m/libs/$abi/libvulti_ffi.so"
grep -q '":pair"' "$w/app/android/settings.gradle.kts" || echo 'include(":pair")' >> "$w/app/android/settings.gradle.kts"
(cd "$w/app/android" && ./gradlew --console=plain :pair:assembleDebug > "$m/log" 2>&1) || { grep -E '^e:|went wrong' -A3 "$m/log" | head -20; exit 1; }
ls "$m"/build/outputs/apk/debug/*.apk
