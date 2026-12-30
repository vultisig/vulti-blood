#!/bin/sh
set -eu
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "${1:-"$here/../../.."}" && pwd)
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
python3 "$here/stage.py" "$root" "$scratch"
cd "$here"
lean +leanprover/lean4:v4.21.0 Bulk.lean >"$scratch/out" 2>&1 || { cat "$scratch/out"; exit 1; }
cat "$scratch/out"
if grep -Eq 'sorryAx|error:' "$scratch/out"; then exit 1; fi
grep -q "'allLanes' depends on axioms" "$scratch/out"
grep -q "'packing' depends on axioms" "$scratch/out"
