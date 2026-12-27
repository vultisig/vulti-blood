#!/bin/sh
# watch/speed.sh with three things one can say, for the hill climb of reports/handoff/ios/watch-2.md. Same Speed.swift,
# same order of runs (the two programs by turns, three times), same table (speed-table.py).
#
#   OUT=<folder> [OPT=-Osize] [WRAPPER=<a vulti_ffi.swift for Blood>] [LIB=<a libvulti_blood.a>] watch/speed-local.sh <checkout> <UDID>
#
# OUT: where the programs and the runs' output go (speed.sh writes into the repository's target/).
# OPT: Swift's optimisation for BOTH programs (-O as speed.sh). WRAPPER: the Blood wrapper tried. Runs at nice 15.
set -eu
here=$(cd "$(dirname "$0")" && pwd); app=$(cd "$1" && pwd); device=$2
o=${OUT:?say OUT}; mkdir -p "$o"; sdk=$(xcrun --sdk watchsimulator --show-sdk-path)
one() {   # one <name> <vulti_ffi.swift> <library>
    nice -n 15 xcrun swiftc "${OPT:--O}" -wmo -swift-version 5 -parse-as-library -target "arm64-apple-watchos${FLOOR:-10.4}-simulator" -sdk "$sdk" \
        -module-name Speed -I "$(dirname "$3")/Headers" "$here/Speed.swift" "$2" "$3" -Xlinker -dead_strip -o "$o/$1" 2>&1 | grep -v 'incompatible-sysroot' || true
    codesign -s - -f "$o/$1" 2>/dev/null; echo "$1: $(stat -f %z "$o/$1") bytes"
}
find1() { find "$1" -path '*watchos*simulator*' -name '*.a' | head -1; }
one rust "$app/bindings/swift/vulti_ffi.swift" "$(find1 "$app/bindings/ios/VultiFFI.xcframework")"
blood=$(find1 "$app/bindings/blood/VultiBloodWatch.xcframework")
[ -z "${LIB:-}" ] || { mkdir -p "$o/lib"; cp "$LIB" "$o/lib/libvulti_blood.a"; cp -R "$(dirname "$blood")/Headers" "$o/lib/"; blood=$o/lib/libvulti_blood.a; }
one blood "${WRAPPER:-$app/bindings/blood/vulti_ffi.swift}" "$blood"
for i in 1 2 3; do for c in rust blood; do nice -n 15 xcrun simctl spawn "$device" "$o/$c" > "$o/$c$i.txt"; grep -q '^done$' "$o/$c$i.txt" || { echo "speed: $c, run $i:"; cat "$o/$c$i.txt"; exit 1; }; done; done
python3 "$here/speed-table.py" "$o" rust blood
