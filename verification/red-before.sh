#!/bin/sh
# The tests of the two mends in cd545c3b, run on the source from before it and on this one:
# red before, green now. Needs the history up to cd545c3b (not a shallow clone) and `blood` on PATH.
#   verification/red-before.sh
set -eu
here=$(cd "$(dirname "$0")" && pwd)
. "$here/env.sh"
vt_core
root=$(cd "$here/.." && pwd)
mend=cd545c3bd263a3bec53af2f5b44d7a98352ec5ff
git -C "$root" cat-file -e "$mend^{commit}" 2>/dev/null || { echo "No commit $mend here: fetch the history first" >&2; exit 2; }
old=$(mktemp -d)
trap 'rm -rf "$old"' EXIT
git -C "$root" archive "$mend^" blood/ui_app/core blood/pairing | tar -xf - -C "$old"

# Storage: a slot that cannot be read, an unlink that fails, a main file that cannot be read.
if sh "$here/cic/storage/test.sh" "$old" >"$old/storage.log" 2>&1; then
    echo "The storage tests pass on the source from before the mend" >&2; exit 1
fi
for name in \
    'newer epochs survive both a successful read and an unavailable read' \
    'deletion reports unlink and settlement errors even after partial progress' \
    'deletion rejects an unavailable writer lock or unreadable main metadata'; do
    grep -qF "rerun: blood test 'app.stored.$name'" "$old/storage.log" || { cat "$old/storage.log"; echo "Not red before: $name" >&2; exit 1; }
done
grep -qx 'listed=0 picked=6 executed=6 passed=3 failed=3 skipped=0 refused=0' "$old/storage.log" || { cat "$old/storage.log"; exit 1; }
echo "storage: 3 of 6 red before the mend"
sh "$here/cic/storage/test.sh" "$root" | tail -1

# Pairing: the order of the guard and the AEAD call, read from the source.
if python3 -B "$here/cic/history/order.py" "$old" 2>"$old/order.log"; then
    echo "The order check passes on the source from before the mend" >&2; exit 1
fi
echo "pairing: red before the mend ($(cat "$old/order.log"))"
python3 -B "$here/cic/history/order.py" "$root"
