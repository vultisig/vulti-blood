#!/bin/sh
# ON A MAC, after watch/drop-in.sh and the checkout's scripts/build-ios.sh: the watch's calls timed on both cores.
#
#   watch/speed.sh <checkout> [UDID of a booted watch simulator]
#
# Builds watch/Speed.swift twice for the watch simulator, against the Rust's library and against Blood's, runs the
# two by turns (three times each) in the simulator, and prints each call's median beside the other's.
# On a real watch: compile Speed.swift into the app with -D WATCH_SPEED_IN_APP and call watchSpeed() from a test build.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/.." && pwd); app=$(cd "$1" && pwd); device=${2:-booted}
o=$root/target/watch/speed; mkdir -p "$o"; sdk=$(xcrun --sdk watchsimulator --show-sdk-path)
one() {   # one <name> <vulti_ffi.swift> <xcframework>
    lib=$(find "$3" -path '*watchos*simulator*' -name '*.a' | head -1); [ -f "$lib" ] || { echo "speed: no simulator library in $3" >&2; exit 1; }
    xcrun swiftc -O -wmo -swift-version 5 -parse-as-library -target "arm64-apple-watchos${FLOOR:-10.4}-simulator" -sdk "$sdk" \
        -module-name Speed -I "$(dirname "$lib")/Headers" "$here/Speed.swift" "$2" "$lib" -Xlinker -dead_strip -o "$o/$1"
    codesign -s - -f "$o/$1" 2>/dev/null; echo "$1: $(stat -f %z "$o/$1") bytes"
}
# The Rust's Swift is the checkout's own: drop-in.sh leaves it as it is.
one rust "$app/bindings/swift/vulti_ffi.swift" "$app/bindings/ios/VultiFFI.xcframework"
one blood "$app/bindings/blood/vulti_ffi.swift" "$app/bindings/blood/VultiBloodWatch.xcframework"
for i in 1 2 3; do for c in rust blood; do xcrun simctl spawn "$device" "$o/$c" > "$o/$c$i.txt"; grep -q '^done$' "$o/$c$i.txt" || { echo "speed: $c, run $i:"; cat "$o/$c$i.txt"; exit 1; }; done; done
python3 "$here/speed-table.py" "$o" rust blood
