#!/bin/sh
# shared.sh ASSEMBLED_ANDROID      Android's checks that take code from the shared screens (blood/ui_app) or run over the whole assembled app, so that a
# change of a shared screen that breaks one of them is seen by whoever makes it. The gate runs it (blood/ui_app/others.sh).
# They are found by what they read, not by a list: a new one is run without a word here. Not among them: `workspace`, which assembles the app again, and
# `test`, which wants Android's own tools. One that wants Java is NOT RUN where there is none, and is named.
set -eu
here=$(cd "$(dirname "$0")" && pwd); ws=$(cd "${1:?assembled Android workspace}" && pwd)
said=$(mktemp); trap 'rm -f "$said"' EXIT
java=; java -version > "$said" 2>&1 && java=1
ran=0; bad=; left=
for f in "$here"/*.sh; do
    n=$(basename "$f" .sh)
    case $n in shared|broken|linux-app|workspace|test) continue ;; esac
    grep -qE 'app/(screens|core|groups|main)|blood/ui_app|linux-app\.sh' "$f" || continue
    if [ -z "$java" ] && grep -q '^ *java \|; java \|javac' "$f"; then left="$left $n"; continue; fi
    # A script that takes no workspace takes a folder to work in, or nothing.
    if grep -q '\${1:?' "$f"; then sh "$f" "$ws" > "$said" 2>&1 < /dev/null || r=$?; else sh "$f" > "$said" 2>&1 < /dev/null || r=$?; fi
    ran=$((ran + 1))
    [ -z "${r:-}" ] || { echo "shared: $n is red" >&2; grep -v ' native$' "$said" | tail -20 >&2; bad="$bad $n"; r=; }
done
[ $ran -ge 20 ] || { echo "shared: only $ran checks were found: it looks for the wrong thing" >&2; exit 1; }
[ -z "$left" ] || echo "shared: NOT RUN, for there is no Java here:$left"
[ -z "$bad" ] || { echo "shared: red:$bad ($ran run)" >&2; exit 1; }
echo "shared: $ran of Android's checks over the shared screens are green"
