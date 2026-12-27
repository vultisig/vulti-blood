#!/bin/sh
# What the app of the screens is called on a Mac, from the one place that says it: blood/ui_app/core/own_name.blood.
#   mac/ui-shell/own-name.sh NAME|ID|SHARED|HOST
set -eu
f=$(cd "$(dirname "$0")" && pwd)/../../blood/ui_app/core/own_name.blood
case "${1:-}" in NAME|ID|SHARED|HOST) ;; *) echo "own-name: NAME, ID, SHARED or HOST" >&2; exit 1 ;; esac
v=$(sed -n "s/^pub const $1: str = \"\([A-Za-z0-9. ]*\)\"\$/\1/p" "$f")
[ -n "$v" ] || { echo "own-name: $f does not say $1" >&2; exit 1; }
echo "$v"
