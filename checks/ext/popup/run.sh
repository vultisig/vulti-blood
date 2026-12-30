#!/bin/sh
# run.sh UI V269 BUILT EXTENSION NEW      The trial of reports/ext/blood-plan.md: the popup's first page out of Blood, shown by the browser's own controls, or drawn by the toolkit. Sizes, and how
# long until it can be used, beside the JavaScript one. UI: a workspace of blood/ui_app/workspace.sh (its toolkit is used); BUILT: what ../chrome/build.sh made; EXTENSION: own.py's. On a quiet machine.
# FIREFOX=PROGRAM and EDGE=PROGRAM: those browsers too.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$here/../../..; ui=$(cd "$1" && pwd); v=$2 b=$3 x=$4; mkdir "$5"; o=$(cd "$5" && pwd)
mkdir -p "$o/a" "$o/b/pkg"; cp -R "$here/first" "$root/blood/sjson" "$o/a/"; cp -R "$here/canvas" "$root/blood/sjson" "$o/b/"; for p in ui abi objc verify; do cp -R "$ui/pkg/$p" "$o/b/pkg/"; done
echo 'Workspace { members: ["sjson", "first"] }' > "$o/a/workspace.blood"
echo 'Workspace { members: ["pkg/abi", "pkg/verify", "pkg/ui", "pkg/ui/app", "pkg/ui/authority", "pkg/ui/doc", "pkg/ui/handoff", "pkg/ui/render_plan", "pkg/ui/tokens", "pkg/objc", "sjson", "canvas"] }' > "$o/b/workspace.blood"
(cd "$o/a" && blood build first --target wasm32-unknown-unknown --emit cdylib --release --opt z -o "$o/first.wasm")
(cd "$o/b" && blood build canvas --target wasm32-unknown-unknown --emit cdylib --release --opt z -o "$o/canvas.wasm")
for f in first canvas; do echo "$f.wasm: $(wc -c < "$o/$f.wasm") bytes, $(gzip -9c "$o/$f.wasm" | wc -c) compressed"; done
python3 "$here/variants.py" "$x" "$o/first.wasm" "$o/canvas.wasm" "$o/variants"
for kind in js wasm canvas; do
    echo "== Chromium, $kind"; python3 "$here/../chrome/run.py" "$v" "$b" --extension "$o/variants/$kind" --measure | grep MEASURE
    [ -z "${FIREFOX:-}" ] || { echo "== Firefox, $kind"; python3 "$here/../chrome/run.py" "$v" "$b" --extension "$o/variants/$kind" --firefox "$FIREFOX" --measure | grep MEASURE; }
    [ -z "${EDGE:-}" ] || { echo "== Edge, $kind"; VULTI_BROWSER=$EDGE python3 "$here/../chrome/run.py" "$v" "$b" --extension "$o/variants/$kind" --measure | grep MEASURE; }
done
