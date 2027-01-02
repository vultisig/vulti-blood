#!/bin/sh
# release/build.sh PLATFORM OUT      ONE release build of a platform, from a clean checkout, and the check that nothing of a test is in it.
#   PLATFORM   linux-amd64 | linux-arm64 | windows-x64 | windows-arm64 | mac | android | extensions | wasm | wear | agent-linux-x64 | agent-linux-arm64          (the others as they are added: release/README.md)
#   OUT        a new folder outside the checkout: the packages, SHA256SUMS, and work/ (which is not for keeping)
# The names come from the environment and have no default (release/README.md). Nothing is signed for distribution, notarized or uploaded here:
# those are the owner's steps, reports/production/release-steps.md.
# VB_REHEARSAL=1: with a compiler that is not release/pins', to try the scripts; the packages are then named so and are for nobody.
set -eu
here=$(cd "$(dirname "$0")" && pwd); vb_root=$here/..; VB_KIND=release; export VB_KIND
. "$here/lib.sh"
platform=${1:?the platform}; out=${2:?the folder to make}
# (A Mac's realpath has no -m.)
real() { python3 -I -c 'import os, sys; print(os.path.realpath(sys.argv[1]))' "$1"; }
case $(real "$out")/ in "$(real "$vb_root")"/*) vb_die "OUT is inside the checkout" ;; esac
[ ! -e "$out" ] || [ -z "$(ls -A "$out")" ] || vb_die "$out is not empty"
vb_clean; named=
# The notices name what is in the tree and what the apps are made from; every package carries them (release/check.py looks).
sh "$vb_root/checks/notices/check.sh" > /dev/null || vb_die "checks/notices/check.sh fails: the notices are not true to the tree"
vb_llvm; vb_toolkit
case $platform in
    linux-amd64|linux-arm64) vb_compiler; named=${VB_REHEARSAL:+REHEARSAL-}; sh "$here/linux.sh" "${platform#linux-}" "$out"; kind=linux ;;
    windows-x64|windows-arm64) vb_compiler; named=${VB_REHEARSAL:+REHEARSAL-}; sh "$here/windows.sh" "${platform#windows-}" "$out"; kind=windows ;;
    mac) vb_compiler; named=${VB_REHEARSAL:+REHEARSAL-}; sh "$here/mac.sh" "$out"; kind=mac ;;
    android) vb_compiler; named=${VB_REHEARSAL:+REHEARSAL-}; sh "$here/android.sh" "$out"; kind=android
        . "$here/tools.sh"; vb_android ;;   # the check reads the manifests back with the pinned aapt2 and bundletool
    extensions)
        mkdir -p "$out/work/src"
        git -C "$vb_root" archive HEAD:blood/ext browser | tar -xf - -C "$out/work/src"
        VB_NAME=$(vb_name NAME) VB_HOST=$(vb_name HOST) \
            VB_GECKO=$(sed -n 's/^pub const FIREFOX_ID: str = "\(.*\)"$/\1/p' "$vb_root/blood/ui_app/core/extension.blood") VB_EXT_VERSION=$VB_VERSION SOURCE_DATE_EPOCH=$(vb_epoch) \
            python3 -I "$here/extensions.py" "$out/work/src/browser" "$out"; kind=ext ;;
    agent-linux-x64|agent-linux-arm64) vb_compiler; named=${VB_REHEARSAL:+REHEARSAL-}; sh "$here/agent.sh" "${platform#agent-linux-}" "$out"; kind=agent ;;
    wear) unset VB_PACKAGED; vb_compiler; named=${VB_REHEARSAL:+REHEARSAL-}; notfor=0; sh "$here/wear.sh" "$out" || notfor=$?; [ "$notfor" = 0 ] || [ "$notfor" = 3 ] || exit "$notfor"; kind=wear
        . "$here/tools.sh"; vb_android ;;   # as for android: the check reads the bundle's manifest back with the pinned bundletool
    wasm) unset VB_PACKAGED; vb_compiler; named=${VB_REHEARSAL:+REHEARSAL-}; sh "$here/wasm.sh" "$out"; kind=web ;;
    *) vb_die "no release build for $platform yet" ;;
esac
out=$(cd "$out" && pwd)
if [ -n "$named" ]; then for f in "$out"/*; do [ -f "$f" ] && mv "$f" "$(dirname "$f")/REHEARSAL-$(basename "$f")"; done; fi
vb_built_with "$out/work/c-compilers" > "$out/BUILT-WITH"
# An .app is a folder, with blanks in its name: each of its files.
(cd "$out" && { find . -maxdepth 1 -type f ! -name SHA256SUMS; find . -path './*.app/*' -type f ! -path './work/*'; } | LC_ALL=C sort | while IFS= read -r f; do sha256sum "$f"; done > SHA256SUMS)
echo "release: $platform at $(git -C "$vb_root" rev-parse HEAD), $VB_VERSION"; cat "$out/SHA256SUMS"
# The gate: nothing of a test in what was built.
set --; for f in "$out"/*; do case $f in */SHA256SUMS|*/BUILT-WITH|*/work) ;; *.app|*/sign) set -- "$@" "$f" ;; *) [ ! -f "$f" ] || set -- "$@" "$f" ;; esac; done
found=0; python3 "$here/check.py" "$kind" "$@" "$out/BUILT-WITH" || found=$?
[ "${notfor:-0}" = 0 ] || found=1
[ "$found" = 0 ] || { echo "release: NOT A RELEASE: the check found what a release may not hold" >&2; exit 1; }
