#!/bin/sh
# Exercise the revision guard before workspace.sh replaces any files.
set -eu
root=$(cd "$(dirname "$0")/../.." && pwd)
: "${BLOOD_SRC:?a local copy of the fork}"
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
unset UI_TREE
for host in linux windows; do
    if UI_REV=e83a66ea0eaf7f01b1d46e62380453bf30aa2dd6 bash "$root/$host/ui_shell/workspace.sh" "$out/ws" >"$out/log" 2>&1; then
        echo "accepted a toolkit without $host services" >&2
        exit 1
    fi
    grep -F "lacks $host services" "$out/log"
    test ! -e "$out/ws"
done
