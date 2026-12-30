#!/bin/sh
# release/build.sh PLATFORM OUT      ONE release build of a platform, from a clean checkout, and the check that nothing of a test is in it.
#   PLATFORM   linux-amd64 | linux-arm64 | windows-x64 | windows-arm64 | android | mac | extensions | wasm | wear          (the others as they are added: release/README.md)
#   OUT        a new folder outside the checkout: the packages, SHA256SUMS, and work/ (which is not for keeping)
# The names come from the environment and have no default (release/README.md). Nothing is signed for distribution, notarized or uploaded here:
# those are the owner's steps, reports/production/release-steps.md.
# VB_REHEARSAL=1: with a compiler that is not release/pins', to try the scripts; the packages are then named so and are for nobody.
set -eu
here=$(cd "$(dirname "$0")" && pwd); vb_root=$here/..; VB_KIND=release; export VB_KIND
. "$here/lib.sh"
platform=${1:?the platform}; out=${2:?the folder to make}
# (python3: a Mac's realpath has no -m.)
real() { python3 -I -c 'import os, sys; print(os.path.realpath(sys.argv[1]))' "$1"; }
case $(real "$out")/ in "$(real "$vb_root")"/*) vb_die "OUT is inside the checkout" ;; esac
[ ! -e "$out" ] || [ -z "$(ls -A "$out")" ] || vb_die "$out is not empty"
vb_clean; named=
# The notices name what is in the tree and what the apps are made from; every package carries them (release/check.py looks).
sh "$vb_root/checks/notices/check.sh" > /dev/null || vb_die "checks/notices/check.sh fails: the notices are not true to the tree"
vb_llvm
case $platform in
    linux-amd64|linux-arm64) vb_compiler; named=${VB_REHEARSAL:+REHEARSAL-}; sh "$here/linux.sh" "${platform#linux-}" "$out"; kind=linux ;;
    windows-x64|windows-arm64) vb_compiler; named=${VB_REHEARSAL:+REHEARSAL-}; sh "$here/windows.sh" "${platform#windows-}" "$out"; kind=windows ;;
    android) vb_compiler; named=${VB_REHEARSAL:+REHEARSAL-}; sh "$here/android.sh" "$out"; kind=android
        . "$here/tools.sh"; vb_android ;;   # the check reads the manifests back with the pinned aapt2 and bundletool
    mac) [ "$(uname -s)" = Darwin ] || vb_die "the Mac app is built on a Mac"; vb_compiler; named=${VB_REHEARSAL:+REHEARSAL-}; sh "$here/mac.sh" "$out"; kind=mac ;;
    extensions)
        . "$here/tools.sh"; src=$(vb_repo VULTI "$VB_PIN_VULTI_SRC"); mkdir -p "$out/work/src"
        git -C "$src" archive "$VB_PIN_VULTI_SRC" extension | tar -xf - -C "$out/work/src"
        VB_NAME=$(vb_id VULTI_APP_NAME "" "the name people see") VB_HOST=$(vb_id VULTI_HOST_NAME "" "the browsers' native messaging host") \
            VB_GECKO=$(sed -n 's/^pub const FIREFOX_ID: str = "\(.*\)"$/\1/p' "$vb_root/blood/ui_app/core/extension.blood") VB_EXT_VERSION=$VB_VERSION.$VB_BUILD SOURCE_DATE_EPOCH=$(vb_epoch) \
            python3 -I "$here/extensions.py" "$out/work/src/extension" "$out"; kind=ext ;;
    wear) vb_compiler; named=${VB_REHEARSAL:+REHEARSAL-}; notfor=0; sh "$here/wear.sh" "$out" || notfor=$?; [ "$notfor" = 0 ] || [ "$notfor" = 3 ] || exit "$notfor"; kind=wear ;;
    wasm) vb_compiler; named=${VB_REHEARSAL:+REHEARSAL-}; sh "$here/wasm.sh" "$out"; kind=web ;;
    *) vb_die "no release build for $platform yet" ;;
esac
out=$(cd "$out" && pwd)
if [ -n "$named" ]; then for f in "$out"/*; do [ -f "$f" ] && mv "$f" "$(dirname "$f")/REHEARSAL-$(basename "$f")"; done; fi
vb_built_with > "$out/BUILT-WITH"
(cd "$out" && find . -maxdepth 1 -type f ! -name SHA256SUMS | LC_ALL=C sort | xargs sha256sum > SHA256SUMS)
echo "release: $platform at $(git -C "$vb_root" rev-parse HEAD), version $VB_VERSION build $VB_BUILD"; cat "$out/SHA256SUMS"
# The gate: nothing of a test in what was built.
set --; for f in "$out"/*; do case $f in */SHA256SUMS) continue ;; *.app) ;; *) [ -f "$f" ] || continue ;; esac; set -- "$@" "$f"; done     # an .app is a folder, and its name has blanks
found=0; python3 "$here/check.py" "$kind" "$@" || found=$?
[ "${notfor:-0}" = 0 ] || found=1
[ "$found" = 0 ] || { echo "release: NOT A RELEASE: the check found what a release may not hold" >&2; exit 1; }
