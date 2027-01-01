#!/bin/sh
# shown.sh [DIR]     the rule by which the iPhone's sheets count as up, refused or gone (shown.blood), and that no other file of the phone's asks UIKit for it.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
d=$(mktemp -d "${1:-${TMPDIR:-/tmp}}/phone-shown.XXXXXXXX")
trap 'rm -rf "$d"' EXIT
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
mkdir "$d/shown"
cp "$here/../shown.blood" "$here/shown_tests.blood" "$d/shown/"
echo 'Package { name: "ui_shell", src: ".", caps: [] }' > "$d/shown/package.blood"
# `parent` itself only where it is handed to the rule, and nothing is put up past main.m's `vulti_ios_show`.
n=$(grep -n 'PhotoKit.parent(' "$here"/../*.blood | grep -v '\.look(' || true)
n=$n$(grep -n '"presentViewController' "$here"/../*.blood || true)
[ -z "$n" ] || { echo "shown: these ask for a sheet's parent past the rule:"; echo "$n"; exit 1; }
cd "$d/shown"
blood test
