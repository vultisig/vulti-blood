#!/bin/sh
# reach.sh VULTI WORK: which of the core's calls the released watch app can reach, by R8's own account.
# VULTI: a checkout of the app at 3f6bfc16, or at REV (v26.9: fd40ba83), WITH both libraries built (scripts/build-android.sh), read only; WORK: a folder for a copy.
# The one change in the copy: the rule that keeps all of the bindings' Kotlin gives way to one that keeps only the names JNA needs.
# Held against wear/calls.txt: a call that is there and not in the list, or the other way round, ends with 1.
set -eu
here=$(cd "$(dirname "$0")" && pwd); v=$(cd "$1" && pwd); mkdir -p "$2"; w=$(cd "$2" && pwd); app=$w/reach
[ -d "$app" ] || git clone -q "$v" "$app"
git -C "$app" checkout -q "${REV:-3f6bfc16e1a3f8523e2858d2e237a0acfd4f8ab8}"
mkdir -p "$app/bindings/android"; [ -d "$app/bindings/android/jniLibs" ] || cp -r "$v/bindings/android/jniLibs" "$app/bindings/android/"
python3 - "$app/android/watch/proguard-rules.pro" <<'P'
import sys
f = sys.argv[1]; s = open(f).read(); was = "-keep class uniffi.vulti_ffi.** { *; }\n"
if was in s: open(f, "w").write(s.replace(was, "-keepclasseswithmembernames class uniffi.vulti_ffi.** { native <methods>; }\n"))
P
(cd "$app/android" && ./gradlew --offline --console=plain :watch:packageRelease > "$w/reach.log" 2>&1) || { tail -20 "$w/reach.log"; exit 1; }
apk=$app/android/watch/build/outputs/apk/release/watch-release-unsigned.apk
python3 "$here/reach.py" "$apk" "$(ls "$ANDROID_HOME"/build-tools/*/dexdump | tail -1)" > "$w/reached"
echo "reach: $(wc -l < "$w/reached") calls"
diff "$here/../../wear/calls.txt" "$w/reached" && echo "as wear/calls.txt"
