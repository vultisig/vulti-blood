#!/bin/sh
# Exercise platform setup labels and icons without starting a vault.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
app="$here/../../blood/ui_app"
d=$(mktemp -d "${1:-${TMPDIR:-/tmp}}/setup-labels.XXXXXXXX")
trap 'rm -rf "$d"' EXIT
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
echo 'Package { name: "app", src: ".", caps: [] }' >"$d/package.blood"
cp "$app/core/os.blood" "$app/tests/setup_words_tests.blood" "$d/"
sed -n '/^namespace /p; /^fn setups(/,/^}/p' "$app/screens/way_in.blood" >"$d/setup.blood"
cd "$d"
blood test
blood test --release
