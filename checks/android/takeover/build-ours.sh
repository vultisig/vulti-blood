#!/bin/bash
# build-ours.sh FOLDER KEYSTORE OUT.apk [TREE]     TREE's (a checkout of a commit; this one's if none is named) Android app for an x86-64 emulator, as it would take the released app's place: its id, its store. A TEST BUILD:
# REHEARSE_UPDATE=1 is for those alone, and apk.sh's refusal for every other stays. Signed with the throwaway key that the 26.9 of build-269.sh has.
# FOLDER/env.sh is tools.sh's; the Blood compiler, its std and BLOOD_SRC are the caller's (checks/ci/tools.sh makes them). The words are 26.9's (build-269.sh's checkout).
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "${4:-$here/../../..}" && pwd); d=$(cd "$1" && pwd); ks=$(realpath "$2"); out=$(realpath -m "$3"); . "$d/env.sh"
unset BLOOD_CC UI_TREE EMULATOR TEST_KEYS TEST_BROWSER VB_KIND; export BLOOD_RELEASE_CC=libllvm BLOOD_LIBLLVM=${BLOOD_LIBLLVM:-/usr/lib/x86_64-linux-gnu/libLLVM.so.20.1}
export REPLACES_RELEASED=yes REHEARSE_UPDATE=1 VULTI_ANDROID_ID=org.vulti.app VULTI_BUNDLE_ID=org.vulti.app VULTI_HOST_NAME=org.vulti.app.host VULTI_APP_NAME=Vulti ABI=x86_64 GIVEN_OUT=1 WORDS=${WORDS:-$d/v269/i18n/words}
w=$(dirname "$out")/ours-work; case $w/ in */tools/*) echo "build-ours: no folder named tools above, please: gather.py leaves such out" >&2; exit 2 ;; esac; rm -rf "$w"; mkdir -p "$w"
sh "$root/android/ui_shell/workspace.sh" "$w/ws" > "$w/workspace.log" 2>&1 || { tail -20 "$w/workspace.log"; exit 1; }
(cd "$w/ws" && blood build app --release --emit cdylib --target android-x64 -o "$w/libapp.so") > "$w/blood.log" 2>&1 || { tail -30 "$w/blood.log"; exit 1; }
sh "$root/android/ui_shell/apk.sh" "$w/libapp.so" "$w/app.apk" > "$w/apk.log" 2>&1 || { tail -20 "$w/apk.log"; exit 1; }
bt=$(ls -d "$ANDROID_HOME"/build-tools/*); "$bt/apksigner" sign --ks "$ks" --ks-pass pass:test-only --out "$out" "$w/app.apk"; rm -f "$out.idsig"; rm -rf "$w"
"$bt/aapt2" dump badging "$out" | grep -E '^package|native-code|debuggable' || :; "$bt/apksigner" verify --print-certs "$out" | grep -m1 SHA-256; sha256sum "$out"
