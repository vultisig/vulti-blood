#!/bin/sh
# watch/drop-in.sh's text steps on Linux, whole and in their order, with stand-ins for Xcode's tools and the library: each script stops where the checkout
# is not as it expects, also where another of them has just changed it. It says nothing of what Xcode makes of the project.
#   checks/watch/drop-in.sh <checkout of vultisig/vulti, v26.9: read alone> <libvulti_blood.a of mac/blood-ffi/build.sh, for any system>
# The library is there for its functions' names, which checks/notices/parts.py holds the notices to.
set -eu
LIB=$(cd "$(dirname "$2")" && pwd)/$(basename "$2"); export LIB
here=$(cd "$(dirname "$0")/../.." && pwd); w=$(mktemp -d); trap 'rm -rf "${w:?}"' EXIT; mkdir "$w/vulti" "$w/tree" "$w/bin" "$w/want"
git -C "$1" archive HEAD > "$w/a.tar"; tar -xf "$w/a.tar" -C "$w/vulti"
(cd "$here" && tar -cf - watch mac/swift ios/ui_shell/Assets.xcassets blood/ui_app/screens blood/ui_app/core/own_name.blood release checks/notices LICENSE NOTICE THIRD-PARTY-NOTICES.md) | tar -xf - -C "$w/tree"
stand_in() { printf '#!/bin/sh\nwhile [ $# -gt 0 ]; do [ "$1" = %s ] && %s; shift; done\n' "$2" "$3" > "$1"; chmod +x "$1"; }
mkdir "$w/tree/mac/blood-ffi"; stand_in "$w/tree/mac/blood-ffi/build.sh" -o 'mkdir -p "$2" && cp "$LIB" "$2/libvulti_blood.a"'
stand_in "$w/bin/xcodebuild" -output 'mkdir -p "$2"'; stand_in "$w/bin/lipo" -output ': > "$2"'
PATH=$w/bin:$PATH sh "$w/tree/watch/drop-in.sh" "$w/vulti" watchos-arm64_32 > "$w/said" 2>&1 || { cat "$w/said"; echo "drop-in: STOPPED"; exit 1; }
b=$w/vulti/bindings/blood; p=$w/vulti/apple/Vulti.xcodeproj/project.pbxproj
. "$here/release/version"
grep -q "MARKETING_VERSION = $VERSION;" "$p" && grep -q "CURRENT_PROJECT_VERSION = $BUILD;" "$p" || { echo "drop-in: another version than release/version's"; exit 1; }
python3 "$here/checks/notices/parts.py" put watch "$w/want" > /dev/null; for n in LICENSE NOTICE THIRD-PARTY-NOTICES.md; do cmp -s "$b/words/$n" "$w/want/$n" || { echo "drop-in: no $n beside the watch's words"; exit 1; }; done
[ "$(grep -c 'Written by watch/kept-facts.py' "$b/vulti_ffi.swift")" = 3 ] || { echo "drop-in: the wrapper is not as kept-facts.py makes it"; exit 1; }
twice=$(grep -oE '^		[0-9A-F]{24} /\*.*\*/ = \{' "$p" | cut -c3-26 | sort | uniq -d); [ -z "$twice" ] || { echo "drop-in: an id is there twice: $twice"; exit 1; }
echo "drop-in: every text step passes; $(tail -1 "$w/said" | cut -c1-40)"
