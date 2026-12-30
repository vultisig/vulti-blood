#!/bin/sh
# For blood/ui_app/push.sh: the walks still build, and get through four short walks that are always the same: one device, one with faults, two, and two people.
# From 28 to 30 December 2026 they did not build on main, and nothing said so: a new sheet had no name in walker/dev.blood. A new sheet, disk or message of the
# app's is given its line there by whoever adds it. That is no search for faults: walks.py is.
#   gate.sh <a folder of its own; it is made anew>
set -eu
here=$(cd "$(dirname "$0")" && pwd); to=${1:?the folder}
rm -rf "$to"; mkdir -p "$to"
"$here/build.sh" "$to/ws" "$to/walker" --debug > "$to/said" 2>&1 || { tail -n 30 "$to/said"; echo "walks: they do not build (checks/walks/walker)"; exit 1; }
for w in "1 2 60 1" "3 1 60 1 harsh" "4 1 60 2" "5 1 40 4"; do
    "$to/walker" many $w > "$to/said" 2>&1 || { grep -a "BEGIN\|trap" "$to/said" | cut -c1-300; echo "walks: walker many $w"; exit 1; }
done
echo "walks: they build, and four short ones are well"
