#!/bin/sh
# release/build.sh PLATFORM OUT      ONE release build of a platform, from a clean checkout, and the check that nothing of a test is in it.
#   PLATFORM   linux-amd64 | linux-arm64 | windows-x64 | windows-arm64 | extensions          (the others as they are added: release/README.md)
#   OUT        a new folder outside the checkout: the packages, SHA256SUMS, and work/ (which is not for keeping)
# The names come from the environment and have no default (release/README.md). Nothing is signed for distribution, notarized or uploaded here:
# those are the owner's steps, reports/production/release-steps.md.
# VB_REHEARSAL=1: with a compiler that is not release/pins', to try the scripts; the packages are then named so and are for nobody.
set -eu
here=$(cd "$(dirname "$0")" && pwd); vb_root=$here/..; VB_KIND=release; export VB_KIND
. "$here/lib.sh"
platform=${1:?the platform}; out=${2:?the folder to make}
case $(realpath -m "$out")/ in "$(realpath "$vb_root")"/*) vb_die "OUT is inside the checkout" ;; esac
[ ! -e "$out" ] || [ -z "$(ls -A "$out")" ] || vb_die "$out is not empty"
vb_clean; named=
case $platform in
    linux-amd64|linux-arm64) vb_compiler; named=${VB_REHEARSAL:+REHEARSAL-}; sh "$here/linux.sh" "${platform#linux-}" "$out"; kind=linux ;;
    windows-x64|windows-arm64) vb_compiler; named=${VB_REHEARSAL:+REHEARSAL-}; sh "$here/windows.sh" "${platform#windows-}" "$out"; kind=windows ;;
    extensions)
        . "$here/tools.sh"; src=$(vb_repo VULTI "$VB_PIN_VULTI_SRC"); mkdir -p "$out/work/src"
        git -C "$src" archive "$VB_PIN_VULTI_SRC" extension | tar -xf - -C "$out/work/src"
        VB_NAME=$(vb_id VULTI_APP_NAME "" "the name people see") VB_HOST=$(vb_id VULTI_HOST_NAME "" "the browsers' native messaging host") \
            VB_GECKO=$(vb_id VULTI_FIREFOX_ID "" "the Firefox add-on's id") VB_EXT_VERSION=$VB_VERSION.$VB_BUILD SOURCE_DATE_EPOCH=$(vb_epoch) \
            python3 -I "$here/extensions.py" "$out/work/src/extension" "$out"; kind=ext ;;
    *) vb_die "no release build for $platform yet" ;;
esac
out=$(cd "$out" && pwd)
if [ -n "$named" ]; then for f in "$out"/*; do [ -f "$f" ] && mv "$f" "$(dirname "$f")/REHEARSAL-$(basename "$f")"; done; fi
(cd "$out" && find . -maxdepth 1 -type f ! -name SHA256SUMS | LC_ALL=C sort | xargs sha256sum > SHA256SUMS)
echo "release: $platform at $(git -C "$vb_root" rev-parse HEAD), version $VB_VERSION build $VB_BUILD"; cat "$out/SHA256SUMS"
# The gate: nothing of a test in what was built.
found=0; python3 "$here/check.py" "$kind" $(find "$out" -maxdepth 1 -type f ! -name SHA256SUMS) || found=$?
[ "$found" = 0 ] || { echo "release: NOT A RELEASE: the check found what a release may not hold" >&2; exit 1; }
