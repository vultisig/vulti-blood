#!/bin/sh
# Lines of the lists of broken copies that break nothing any more, for the code under them has changed: such a line proves nothing.
# Nothing is built; a second for all of them. Each list has "name~file~sed~test" a line, in a file or in a script's own text.
#   stale.sh <folder made by workspace.sh> [list or script ...]     without one: every list here
set -eu
ws=$(cd "$1" && pwd); shift; here=$(cd "$(dirname "$0")" && pwd)
[ $# -gt 0 ] || set -- "$here/broken.sh" "$here/sharing-broken.sh" "$here/tests/items_broken.txt"
bad=0; all=0
for list in "$@"; do
    grep -E '^[^#~]+~app/[^~]+~[^~]+~.+' "$list" > "$ws/.stale" || true
    while IFS='~' read -r what file how _test; do
        all=$((all + 1))
        if [ ! -f "$ws/$file" ]; then echo "NO FILE  $what  ($file)"; bad=$((bad + 1))
        elif sed "$how" "$ws/$file" | cmp -s - "$ws/$file"; then echo "STALE  $what  ($(basename "$list"), $file)"; bad=$((bad + 1)); fi
    done < "$ws/.stale"
done
rm -f "$ws/.stale"; echo "$all lines, $bad that break nothing"
[ "$bad" = 0 ]
