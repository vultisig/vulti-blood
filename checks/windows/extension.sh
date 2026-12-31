#!/bin/sh
# The browser extension as windows/pkg/extension.sh lays it for the installer, without a browser or NSIS: it is this app's own, nothing is put over what is
# there, and own.py's check, by which extension.sh stands or falls, finds each of these damaged copies. The source is blood/ext/browser whatever is said.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$here/../..; stage=$root/windows/pkg/extension.sh own=$root/mac/ui-shell/extension/own.py
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
sh "$stage" "$root/blood/ext/browser" "$tmp/output assets"
for f in manifest.json background.js content.js popup.html; do test -s "$tmp/output assets/$f"; done
if sh "$stage" "$root/blood/ext/browser" "$tmp/output assets" 2> "$tmp/log"; then echo "laid over what was there" >&2; exit 1; fi
broken() { # WHAT, then a command run in the copy
    rm -rf "$tmp/app"; mkdir "$tmp/app"; cp -R "$tmp/output assets" "$tmp/app/BrowserExtension"; w=$1; shift
    python3 "$own" check "$tmp/app" > /dev/null || { echo "the good copy is refused" >&2; exit 1; }
    (cd "$tmp/app/BrowserExtension" && sh -c "$1"); if python3 "$own" check "$tmp/app" > "$tmp/log" 2>&1; then echo "accepted $w" >&2; exit 1; fi
}
broken "the released app's host in another file" 'echo com.vulti.host > nested.txt'
broken "another host" 'sed -i.was "s/^const NATIVE_HOST = .*/const NATIVE_HOST = \"another\";/" background.js && rm background.js.was'
broken "another key" 'sed -i.was "s/\"key\": \"MII/\"key\": \"MIX/" manifest.json && rm manifest.json.was'
broken "no manifest" 'rm manifest.json'
echo "Windows extension staging checks passed"
