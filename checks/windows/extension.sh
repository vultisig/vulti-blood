#!/bin/sh
# Unsigned synthetic extension staging, without an installed browser or NSIS.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
stage=$here/../../windows/pkg/extension.sh
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
src="$tmp/input assets"
mkdir "$src"
# Of the version that blood/ext/browser has: own.py takes another one's files from there.
v=$(sed -n 's/^ *"version": "\(.*\)",$/\1/p' "$here/../../blood/ext/browser/manifest.json")
printf '{"manifest_version":3,"name":"Test","version":"%s"}\n' "$v" >"$src/manifest.json"
printf '%s\n' 'const NATIVE_HOST = "com.vulti.host";' >"$src/background.js"
sh "$stage" "$src" "$tmp/output assets"
test -s "$tmp/output assets/manifest.json"
test -s "$tmp/output assets/background.js"
reject() {
    if sh "$stage" "$src" "$tmp/rejected" 2>"$tmp/log"; then echo "accepted $1" >&2; exit 1; fi
    grep -q '^extension:' "$tmp/log"
    test ! -e "$tmp/rejected"
}
printf '%s\n' 'com.vulti.host' >"$src/nested.txt"
reject "stale host in another file"
printf '%s\n' 'example' >"$src/nested.txt"
printf '%s\n' 'const NATIVE_HOST = "another";' >>"$src/background.js"
reject "multiple host assignments"
echo "Windows extension staging checks passed"
