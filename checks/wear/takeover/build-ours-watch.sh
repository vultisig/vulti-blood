#!/bin/bash
# build-ours-watch.sh FOLDER KEYSTORE OUT.apk     this checkout's Wear app for an x86-64 emulator as it would take the released one's place: org.vulti.app, a higher number, the same
# throwaway key. FOLDER has tools.sh's env.sh; the Blood compiler is the caller's. Debuggable, and it says NOT FOR PEOPLE.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../../.." && pwd); d=$(cd "$1" && pwd); ks=$(realpath "$2"); out=$(realpath -m "$3"); . "$d/env.sh"; . "$root/release/version"
unset BLOOD_CC; export BLOOD_RELEASE_CC=libllvm BLOOD_LIBLLVM=${BLOOD_LIBLLVM:-/usr/lib/x86_64-linux-gnu/libLLVM.so.20.1}
w=$(mktemp -d "$d/ours-watch.XXXX")
for c in fd40ba83ed9e228facafff53b1f6b2c90b1c0f21:app:refs/tags/v26.9 3f6bfc16e1a3f8523e2858d2e237a0acfd4f8ab8:pin:3f6bfc16e1a3f8523e2858d2e237a0acfd4f8ab8; do IFS=: read -r h n r <<< "$c"
    git init -q "$w/$n"; git -C "$w/$n" fetch -q --depth 1 https://github.com/vultisig/vulti "$r"; git -C "$w/$n" checkout -q "$h"; done
sh "$root/mac/blood-ffi/build.sh" --with android/core --target android-x64 -o "$w/core" > "$w/core.log" 2>&1 || { tail -20 "$w/core.log"; exit 1; }; echo "an emulator's" > "$w/core/built-with"
for i in $(seq 12); do rc=0; o=$w/o$i; WEAR_FOR_EMULATOR=yes REPLACES_RELEASED=yes sh "$root/wear/release.sh" --app "$w/app" --pin "$w/pin" --core "x86_64=$w/core" --id org.vulti.app --label Vulti --version "$VERSION" --code "$BUILD" -o "$o" > "$w/log" 2>&1 || rc=$?
    [ $rc != 3 ] || break; grep -qE '429|Too Many|Could not (find|resolve|GET|HEAD|download)' "$w/log" "$o/work/gradle.log" || break; sleep 45; done
[ $rc = 3 ] || { tail -20 "$w/log"; exit 1; }
bt=$(ls -d "$ANDROID_HOME"/build-tools/*); "$bt/apksigner" sign --v4-signing-enabled false --ks "$ks" --ks-pass pass:test-only --out "$out" "$o/watch-unsigned.apk"; "$bt/aapt2" dump badging "$out" | grep -E '^package|native-code'; sha256sum "$out"
