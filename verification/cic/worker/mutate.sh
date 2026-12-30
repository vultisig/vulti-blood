#!/bin/sh
# Change only a temporary copy of the code read by the production stager.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
build=$(cd "$1" && pwd)
root=$(cd "$2" && pwd)
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
mkdir -p "$out/blood/ui_app/core"
cp "$root/blood/ui_app/jobs.blood" "$out/blood/ui_app/"
sed -e 's/gone || s.asked != s.back ||/gone ||/' \
    -e 's/if after { return count + 1 }/if after { return count }/' \
    -e 's/!stuck || ending/!stuck \&\& ending/' \
    -e 's/s.away = false/s.away = was/' \
    "$root/blood/ui_app/core/patient.blood" > "$out/blood/ui_app/core/patient.blood"
if sh "$here/run.sh" "$build" "$out" >"$out/log" 2>&1; then
    echo 'Unexpected verification success for invalid worker updates' >&2
    exit 1
fi
for fn in claim account dispatch complete; do
    grep -F "OPEN vproof.$fn " "$out/log"
done
grep -F "SPEC_LOCK root=$(awk 'NR==2 {print $2}' "$here/evidence/worker.spec.lock") " "$out/log"
