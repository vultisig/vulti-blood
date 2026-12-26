#!/bin/sh
# The generated files of this package, from mac/blood-ffi/mac.toml.
#   generate.sh [--check]
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../.." && pwd)
new=$(mktemp -d)
"$root/bindgen/vbgen" swift "$root/mac/blood-ffi/mac.toml" -o "$new" --link static --rt-prefix vulti_blood --condition VULTI_BLOOD > /dev/null
for f in VbMac.swift VBRuntime.swift CVbMac/vb_mac.h CVbMac/module.modulemap; do
    case $f in *.swift) to=$here/Sources/VultiBlood/$f ;; *) to=$here/Sources/$f ;; esac
    if [ "${1:-}" = --check ]; then cmp "$new/$f" "$to"; else cp "$new/$f" "$to"; fi
done
