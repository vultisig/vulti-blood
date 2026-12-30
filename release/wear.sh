#!/bin/sh
# release/wear.sh OUT      the Wear OS app, unsigned, as .apk and .aab: wear/release.sh (the Wear session's) fed from release/version, release/pins and the
# environment. Called by release/build.sh wear. Needs the pinned blood with BLOOD_SRC and BLOOD_STD_STORE, ANDROID_HOME, ANDROID_NDK_HOME, Java 17.
# arm64-v8a alone until there is a 32-bit Blood target.
set -eu
here=$(cd "$(dirname "$0")" && pwd); vb_root=$here/..; . "$here/lib.sh"; . "$here/tools.sh"
mkdir -p "${1:?the folder for the packages}"; out=$(cd "$1" && pwd); w=$out/work; rm -rf "$w"; mkdir -p "$w"
[ -f "$vb_root/wear/release.sh" ] || vb_die "wear/release.sh is not in this checkout yet (branch vulti-wip/wear-production)"
id=$(vb_id VULTI_ANDROID_ID "" "the application id: the Blood phone app's"); label=$(vb_id VULTI_APP_NAME "" "the name people see")
src=$(vb_repo VULTI "$VB_PIN_VULTI_SRC")
git -C "$src" worktree add -q --detach "$w/app" "$VB_PIN_VULTI_SRC"; git -C "$src" worktree add -q --detach "$w/pin" "$VB_PIN_VULTI_BINDINGS"
trap 'git -C "$src" worktree remove --force "$w/app" 2> /dev/null; git -C "$src" worktree remove --force "$w/pin" 2> /dev/null' EXIT
sh "$vb_root/mac/blood-ffi/build.sh" --with android/core --target android-arm64 -o "$w/core" > "$w/core.log" 2>&1 || { tail -20 "$w/core.log" >&2; exit 1; }
code=0; sh "$vb_root/wear/release.sh" --app "$w/app" --pin "$w/pin" --core "arm64-v8a=$w/core" --id "$id" --label "$label" --version "$VB_VERSION" --code "$VB_BUILD" -o "$w/out" || code=$?
# 3: built and looked at, but it says NOT FOR PEOPLE. The packages are kept to be looked at; the command still ends red.
case $code in 0|3) cp "$w/out/watch-unsigned.apk" "$out/"; cp "$w/out/watch-unsigned.aab" "$out/"; cp "$w/out/mapping.txt" "$out/watch-mapping.txt" ;; *) exit "$code" ;; esac
[ "$code" = 0 ] || { echo "release: the Wear app is built but NOT FOR PEOPLE (wear/release.sh said why)" >&2; exit 3; }
