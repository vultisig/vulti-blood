#!/bin/sh
# The tree a screen reader gets in the first frame of a change is the one that stands at its end: puts the test beside the toolkit's in a copy, and runs it.
#   run.sh <vultisig/blood at vulti/ui-motion c7b92f6f or later>
set -eu
here=$(cd "$(dirname "$0")" && pwd); src=$(cd "${1:?the toolkit}" && pwd); t=$(mktemp -d); trap 'rm -rf "$t"' EXIT; mkdir "$t/src" "$t/cache"
(cd "$src" && git archive HEAD) | tar -x -C "$t/src"
cp "$here/a11y_rest_tests.blood" "$t/src/pkg/ui/"
cd "$t/src"
export BLOOD_CACHE_DIR="$t/cache"
blood test pkg/ui/a11y_rest_tests.blood --show-output
