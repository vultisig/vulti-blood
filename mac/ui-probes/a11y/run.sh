#!/bin/sh
# The scripted part of reports/handoff/mac/ui/a11y.md: run.sh <checkout of vultisig/blood at vulti/ui-a11y> <new folder>
# On a Mac, with `blood` 0.0.23 in the PATH and Accessibility allowed for the terminal. Opens one
# window with made-up data and closes it. Input methods are not touched (see the document).
set -eu
here=$(cd "$(dirname "$0")" && pwd); ws=$("$here/ws.sh" "$1" "$2/ws"); out=$(cd "$2" && pwd)
# The toolkit needs two functions of this branch's own std, so the released compiler's store is not used.
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 BLOOD_STD_STORE=0 BLOOD_CACHE_DIR="${BLOOD_CACHE_DIR:-$out/cache}"
cd "$ws"; blood build a11y_desk.main --release -o "$out/desk"
swiftc -O -j1 "$here/ax.swift" -o "$out/ax"
"$out/desk" & pid=$!
trap 'kill $pid 2>/dev/null || true' EXIT
sleep 3; kill -0 $pid
"$out/ax" $pid tree > "$out/tree.txt"
if diff "$here/desk/expected.txt" "$out/tree.txt"; then echo "yes: the tree is what Linux said"; else echo "NO : the tree differs, above"; fi
"$out/ax" $pid check || true
"$out/ax" $pid keys || true
footprint $pid 2>/dev/null | head -3
