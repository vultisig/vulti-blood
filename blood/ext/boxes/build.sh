#!/bin/sh
# build.sh EXTENSION TO      boxes.wasm out of these rules, and EXTENSION (what mac/ui-shell/extension/own.py made) with it as TO. For a trial: what ships is blood/ext/browser as it is.
set -eu
here=$(cd "$(dirname "$0")" && pwd); w=$(mktemp -d)
cp -R "$here/../../sjson" "$here" "$w/"; echo 'Workspace { members: ["sjson", "boxes"] }' > "$w/workspace.blood"
(cd "$w" && blood test boxes && blood build boxes --target wasm32-unknown-unknown --emit cdylib --release --opt z --lto full -o boxes.wasm)
python3 "$here/apply.py" "$1" "$w/boxes.wasm" "$2"; rm -r "${w:?}"
