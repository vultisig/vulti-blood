#!/bin/sh
# ON A MAC: the Blood core under the released WATCH app, in a throwaway checkout of
# vultisig/vulti at 3f6bfc16. The iPhone app and every other target of that checkout keep
# what they had (the Rust core, if it was built there).
#
#   WATCH_OUT=<scratch folder> watch/drop-in-local.sh <checkout> <target> [<target> ...]
#       targets: watchos-sim-arm64, watchos-arm64 (arm64_32 is not in the compiler yet)
#
# What it makes and changes:
#   $WATCH_OUT/<target>/libvulti_blood.a   by mac/blood-ffi/build.sh, unchanged: all 331 functions
#   <checkout>/bindings/blood/VultiBloodWatch.xcframework   one slice a target, with
#       mac/swift/Sources/CVbMac/vb_mac.h as the module vulti_ffiFFI
#   <checkout>/bindings/blood/vulti_ffi.swift               mac/swift/DropIn's, unchanged
#   the watch target of the project, its names: watch/project-local.py (read its head)
# Needs: Blood first in PATH (the fork's 0.0.23), BLOOD_STD_STORE, Python 3.11, Xcode.
# It writes nothing into this repository when WATCH_OUT is set (else target/watch).
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/.." && pwd)
to=$(cd "$1" && pwd); shift
[ $# -gt 0 ] || { echo "drop-in: which targets?" >&2; exit 2; }
grep -q VultiFFI.xcframework "$to/apple/project.yml" || { echo "drop-in: $to is no checkout of vulti as released" >&2; exit 1; }
out=${WATCH_OUT:-$root/target/watch}; mkdir -p "$out"; out=$(cd "$out" && pwd)
python3 "$here/calls.py" "$to"
rm -rf "${out:?}/headers"; mkdir "$out/headers"
cp "$root/mac/swift/Sources/CVbMac/vb_mac.h" "$out/headers/"
printf 'module vulti_ffiFFI {\n    header "vb_mac.h"\n    export *\n}\n' > "$out/headers/module.modulemap"
libs=
for t in "$@"; do
    case $t in watchos-sim-arm64|watchos-arm64) ;; *) echo "drop-in: $t is no watch target this script knows" >&2; exit 2 ;; esac
    nice -n 15 "$root/mac/blood-ffi/build.sh" --target "$t" -o "$out/$t"
    # The header the app compiles against has the library's functions, and four of the runtime after them.
    odd=$(diff "$out/$t/vb_mac.h" "$out/headers/vb_mac.h" | grep '^[<>]' | grep -vE '^> ($|/\* blood build --rt-prefix vulti_blood \*/$|[a-z0-9_ ]+ \*?vulti_blood_[a-z_]+\(void\);$)' || true)
    [ -z "$odd" ] || { echo "drop-in: mac/swift/Sources/CVbMac/vb_mac.h is not this library's header:" >&2; echo "$odd" >&2; exit 1; }
    python3 "$here/calls.py" "$to" --lib "$out/$t/libvulti_blood.a"
    libs="$libs -library $out/$t/libvulti_blood.a -headers $out/headers"
done
rm -rf "${to:?}/bindings/blood"; mkdir -p "$to/bindings/blood"
xcodebuild -create-xcframework $libs -output "$to/bindings/blood/VultiBloodWatch.xcframework"
cp "$root/mac/swift/DropIn/vulti_ffi.swift" "$to/bindings/blood/vulti_ffi.swift"
python3 "$here/project-local.py" "$to"
echo "drop-in: done. To build (simulator, no signature):"
echo "  cd '$to/apple' && nice -n 15 xcodebuild -project Vulti.xcodeproj -target VultiWatch -configuration Release -sdk watchsimulator SYMROOT=<scratch> OBJROOT=<scratch> ARCHS=arm64 VULTI_RUST=YES CODE_SIGN_IDENTITY=- LD_GENERATE_MAP_FILE=YES build"
