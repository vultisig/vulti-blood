#!/bin/sh
# ON A MAC: the watch app of a checkout of vultisig/vulti (v26.9, the bar by decision 67, or 3f6bfc16; for this alone) with the Blood core in the
# place of the Rust one. Its SwiftUI and its engine stay as they are; the iPhone app beside it keeps the Rust core.
#
#   watch/drop-in.sh <checkout> [target ...]
#
# Targets: watchos-sim-arm64 (the default), watchos-arm64, watchos-arm64_32 (the fork's, once it is there).
# The wrapper is the Mac app's: mac/swift/DropIn/vulti_ffi.swift over mac/blood-ffi. Nothing of it is written twice; the copy loses the word `public`, and keeps a share's id, epoch and vault key.
# Nothing is signed or installed here. FLOOR: the lowest watchOS (10.4; the released app has 10.0, Blood's simulator target 10.4).
# Needs Python 3.11, Xcode and Blood: the first one in PATH (the fork: `. fork/env.sh` first), VB_BLOOD=<its version>.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/.." && pwd); swift=$root/mac/swift
to=$(cd "$1" && pwd); shift; [ $# -gt 0 ] || set -- watchos-sim-arm64
grep -q VultiWatch "$to/apple/project.yml" || { echo "drop-in: $to is no checkout of vulti" >&2; exit 1; }
out=$root/target/watch; device= libraries=
rm -rf "${out:?}/headers"; mkdir -p "$out/headers"
cp "$swift/Sources/CVbMac/vb_mac.h" "$out/headers/"
printf 'module vulti_ffiFFI {\n    header "vb_mac.h"\n    export *\n}\n' > "$out/headers/module.modulemap"
for t in "$@"; do
    "$root/mac/blood-ffi/build.sh" --target "$t" -o "$out/$t"
    case $t in
        *sim*) libraries="$libraries -library $out/$t/libvulti_blood.a -headers $out/headers" ;;
        *) device="$device $out/$t/libvulti_blood.a" ;;
    esac
done
if [ -n "$device" ]; then   # An xcframework takes one library for the real watches: arm64 and arm64_32 in one file.
    mkdir -p "$out/device"
    # shellcheck disable=SC2086
    lipo -create $device -output "$out/device/libvulti_blood.a"; lipo -info "$out/device/libvulti_blood.a"
    libraries="$libraries -library $out/device/libvulti_blood.a -headers $out/headers"
fi
python3 "$here/project.py" "$to" --floor "${FLOOR:-10.4}"
python3 "$here/notice/put.py" "$to"   # the phone's ask as a notice while the watch app is closed
python3 "$here/face/put.py" "$to"     # its first page asks for notices and the complication until it has them
for t in "$@"; do python3 "$root/checks/notices/parts.py" linked watch "$out/$t/libvulti_blood.a"; done
rm -rf "${to:?}/bindings/blood"; mkdir -p "$to/bindings/blood"
cp "$swift/DropIn/vulti_ffi.swift" "$to/bindings/blood/"
python3 "$here/kept-facts.py" "$to/bindings/blood/vulti_ffi.swift"   # a share's id, epoch and vault key are asked for once
# Without its `public`, or the linker keeps all 331 functions: 3.1 MB in the place of 9.9 (reports/handoff/ios/watch-2.md).
python3 "$here/internal-wrapper-local.py" "$to/bindings/blood/vulti_ffi.swift"
# The word lists with only the text the watch can show (the owner, 27 December; reports/handoff/ios/watch-4.md).
python3 "$here/words-watch-local.py" "$to" --apply
# Whose work is in it: beside the words, a folder that goes into the app as it is, whichever project builds it (checks/notices/parts.txt).
python3 "$root/checks/notices/parts.py" put watch "$to/bindings/blood/words"
# shellcheck disable=SC2086
xcodebuild -create-xcframework $libraries -output "$to/bindings/blood/VultiBloodWatch.xcframework"
echo "drop-in: done. The Rust core for the iPhone app: scripts/build-ios.sh in the checkout."
