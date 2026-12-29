#!/bin/sh
# Exercise the production layer geometry with no UIKit or camera access.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
d=$(mktemp -d "${1:-$PWD}/scan-clip.XXXXXXXX")
trap 'rm -rf "$d"' EXIT
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
mkdir "$d/clip"
cd "$d/clip"
echo 'Package { name: "clip", src: ".", caps: [] }' > package.blood
{
    echo 'namespace clip'
    sed -n '/^\/\/\/ Window coordinates/,/^fn scan_rect(/{ /^fn scan_rect(/!p; }' "$here/../scan_layer_ios.blood"
} >window.blood
cp "$here/scan_clip_tests.blood" .
blood test
blood test --release
