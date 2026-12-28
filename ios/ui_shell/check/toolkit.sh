#!/bin/sh
# Pass a clean iOS toolkit checkout and an empty scratch directory.
set -eu
here=$(cd "$(dirname "$0")/.." && pwd)
tree=${1:?iOS toolkit checkout}
out=${2:?scratch folder}
mkdir "$out"
unset UI_TREE
if UI_REV=e83a66ea0eaf7f01b1d46e62380453bf30aa2dd6 sh "$here/workspace.sh" "$out/wrong" >"$out/rejection" 2>&1; then
    echo "accepted the desktop host" >&2
    exit 1
fi
grep -F "lacks BloodView.m" "$out/rejection"
test ! -e "$out/wrong"
BLOOD_SRC=$tree UI_REV=HEAD sh "$here/workspace.sh" "$out/pinned"
UI_TREE=$tree sh "$here/workspace.sh" "$out/tree"
cmp "$out/pinned/workspace.blood" "$out/tree/workspace.blood"
for name in color gpu motion ui; do
    if [ -d "$out/pinned/pkg/$name" ]; then
        diff -qr "$out/pinned/pkg/$name" "$out/tree/pkg/$name"
    fi
done
