#!/bin/sh
# release/wear.sh OUT      the Wear OS app, unsigned, as .apk and .aab: wear/release.sh (the Wear session's) fed from release/version, release/pins and the
# environment. Called by release/build.sh wear. Needs the pinned blood with BLOOD_SRC and BLOOD_STD_STORE (checks/ci/tools.sh), git, python3, unzip, JDK 17.
# arm64-v8a alone until there is a 32-bit Blood target.
set -eu
here=$(cd "$(dirname "$0")" && pwd); vb_root=$here/..; . "$here/lib.sh"; . "$here/tools.sh"
# 27.8 alone: the Wear app keeps the crash text, as constant time on the code without it has not been run for its two processors. 27.9 takes this line out (and KEEPS of check.py).
unset VB_PACKAGED
mkdir -p "${1:?the folder for the packages}"; out=$(cd "$1" && pwd); w=$out/work; rm -rf "$w"; mkdir -p "$w"
# The SDK's platform and build tools and the NDK are release/pins', fetched and checked by release/tools.sh; the environment's are not used, as in release/android.sh.
case $(javac -version 2>&1 | tail -n 1) in "javac $VB_PIN_JDK."*) ;; *) vb_die "javac is not JDK $VB_PIN_JDK (release/pins): $(javac -version 2>&1 | tail -n 1)" ;; esac
vb_android
# The C compiler, the linker and the strip for Android are the NDK's own, by their bytes, and no others (release/pins).
unset BLOOD_CC
N=$ANDROID_NDK_HOME; B=$N/toolchains/llvm/prebuilt/linux-x86_64/bin
grep -q "^Pkg.Revision = ${VB_PIN_ANDROID_NDK_VERSION:?release/pins names no NDK}\$" "$N/source.properties" || vb_die "$N is not NDK $VB_PIN_ANDROID_NDK_VERSION (release/pins)"
held() {    # ROLE PIN PATH SHA256 NAME...: the NDK's NAMEs all lead to the pinned file, which has the pinned bytes
    vb_held "$N/$3" "$4" "$2"; role=$1 file=$N/$3 pin=$2; shift 4
    for n; do [ "$(readlink -f "$B/$n")" = "$(readlink -f "$file")" ] || vb_die "the NDK's $n does not lead to $file (release/pins: $pin)"; done
    vb_made_by "$w" "$role" "$file"
}
held cc ANDROID_NDK_CLANG "${VB_PIN_ANDROID_NDK_CLANG:?release/pins names no clang of the NDK}" "${VB_PIN_ANDROID_NDK_CLANG_SHA256:-}" clang
held ld ANDROID_NDK_LLD "${VB_PIN_ANDROID_NDK_LLD:?release/pins names no linker of the NDK}" "${VB_PIN_ANDROID_NDK_LLD_SHA256:-}" ld.lld
held strip ANDROID_NDK_STRIP "${VB_PIN_ANDROID_NDK_STRIP:?release/pins names no strip of the NDK}" "${VB_PIN_ANDROID_NDK_STRIP_SHA256:-}" llvm-strip
[ -f "$vb_root/wear/release.sh" ] || vb_die "wear/release.sh is not in this checkout yet (branch vulti-wip/wear-production)"
id=$(vb_id VULTI_ANDROID_ID "" "the application id: the Blood phone app's"); label=$(vb_id VULTI_APP_NAME "" "the name people see")
src=$(vb_repo VULTI "$VB_PIN_VULTI_SRC")
git -C "$src" worktree add -q --detach "$w/app" "$VB_PIN_VULTI_SRC"; git -C "$src" worktree add -q --detach "$w/pin" "$VB_PIN_VULTI_BINDINGS"
trap 'git -C "$src" worktree remove --force "$w/app" 2> /dev/null; git -C "$src" worktree remove --force "$w/pin" 2> /dev/null' EXIT
sh "$vb_root/mac/blood-ffi/build.sh" --with android/core --target android-arm64 -o "$w/core" > "$w/core.log" 2>&1 || { tail -20 "$w/core.log" >&2; exit 1; }
# What made it, for built.txt (wear/release.sh asks for it).
sum() { sha256sum < "$1" | cut -c1-64; }
{ echo "$(blood --version), sha256 $(sum "$(readlink -f "$(command -v blood)")")"
  echo "back end ${BLOOD_RELEASE_CC:-not named} ${BLOOD_LIBLLVM:-}${BLOOD_LIBLLVM:+, sha256 $(sum "$BLOOD_LIBLLVM")}"
  echo "NDK $VB_PIN_ANDROID_NDK_VERSION"; cat "$w/c-compilers"
  echo "source $(git -C "$vb_root" rev-parse HEAD), library sha256 $(sum "$w/core/libvulti_blood.a")"; } > "$w/core/built-with"
# What its pages say of themselves. A test build or a rehearsal: that it is one. A release: that it is an experiment, until the owner says VULTI_REVIEWED=yes
# after a cryptographer's sign-off (lib.sh, vb_reviewed). Nothing else in the environment takes the warning away.
WEAR_SAYS=test; if vb_release && [ -z "${VB_REHEARSAL:-}" ]; then WEAR_SAYS=experiment; if vb_reviewed; then WEAR_SAYS=nothing; fi; fi; export WEAR_SAYS
code=0; sh "$vb_root/wear/release.sh" --app "$w/app" --pin "$w/pin" --core "arm64-v8a=$w/core" --id "$id" --label "$label" --version "$VB_VERSION" --code "$VB_BUILD" -o "$w/out" || code=$?
# 3: built and looked at, but it says NOT FOR PEOPLE. The packages are kept to be looked at; the command still ends red.
case $code in 0|3) cp "$w/out/watch-unsigned.apk" "$out/"; cp "$w/out/watch-unsigned.aab" "$out/"; cp "$w/out/mapping.txt" "$out/watch-mapping.txt" ;; *) exit "$code" ;; esac
python3 "$vb_root/wear/said.py" "$WEAR_SAYS" "$out/watch-unsigned.apk" "$out/watch-unsigned.aab" || vb_die "the Wear app does not say what it is (wear/said.py)"
[ "$code" = 0 ] || { echo "release: the Wear app is built but NOT FOR PEOPLE (wear/release.sh said why)" >&2; exit 3; }
