#!/bin/sh
# Whether the Blood app can still use the library: the app calls these functions as Blood, not as C.
#
#   mac/blood-ffi/app-check.sh [the commit to compare with, origin/main]
#
# The app's own direct.py is put over the library as it is here and as it was there; the result is type-checked; and each
# call whose arguments or services (`needs`) are not what they were is named, with the places in blood/ui_app that make
# it. Fails when there is one: its callers are to be changed in the same push. No part of the app is built: that is
# blood/ui_app/workspace.sh and test.sh, which need a clone of the fork's sources.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(git -C "$here" rev-parse --show-toplevel); old=${1:-origin/main}
t=$root/target/mac-app-check; rm -rf "${t:?}"; mkdir -p "$t/was/mac" "$t/is/lib"
says() { cat "$1"/*.blood | grep -oE '^pub fn vb_mac_[a-z0-9_]+\([^)]*\) -> i32( needs \{[^}]*\})?' | sort; }
git -C "$root" archive "$old" mac/blood-ffi blood/ui_app/direct.py | tar -xf - -C "$t/was"
cp "$t/was"/mac/blood-ffi/*.blood "$t/was/mac/"
python3 "$t/was/blood/ui_app/direct.py" "$t/was/mac" > /dev/null
"$here/build.sh" -o "$t/is/lib" > "$t/is/log" 2>&1 || { tail -20 "$t/is/log"; exit 1; }
app=$t/is/lib/src/vulti_mac
python3 "$root/blood/ui_app/direct.py" "$app/mac"
(cd "$app" && BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 blood check)
says "$t/was/mac" > "$t/was.txt"; says "$app/mac" > "$t/is.txt"
if diff "$t/was.txt" "$t/is.txt" > "$t/diff"; then echo "app-check: $(wc -l < "$t/is.txt" | tr -d ' ') calls, as they were"; exit 0; fi
cat "$t/diff"; bad=0
for f in $(grep '^<' "$t/diff" | grep -oE 'vb_mac_[a-z0-9_]+' | sort -u); do
    if grep -rn --include=*.blood "$f(" "$root/blood/ui_app"; then bad=1; else echo "$f: the app does not call it"; fi
done
[ $bad = 0 ] || { echo "app-check: these callers in the app must change in the same push" >&2; exit 1; }
