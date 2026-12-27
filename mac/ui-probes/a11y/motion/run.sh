#!/bin/sh
# What a screen reader is told while pages, sheets and rows move: puts the tests beside the toolkit's in a copy, and runs them.
#   run.sh <vultisig/blood at vulti/ui-motion> [mend]      `mend` puts mend.patch in first
set -eu
here=$(cd "$(dirname "$0")" && pwd); src=$(cd "${1:?the toolkit}" && pwd); t=$(mktemp -d); trap 'rm -rf "$t"' EXIT; mkdir "$t/src" "$t/cache"
(cd "$src" && git archive HEAD) | tar -x -C "$t/src"
cp "$here/a11y_motion_tests.blood" "$t/src/pkg/ui/"
cd "$t/src"
[ "${2:-}" != mend ] || patch -p1 < "$here/mend.patch"
export BLOOD_CACHE_DIR="$t/cache"
blood test pkg/ui/a11y_motion_tests.blood
