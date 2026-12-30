#!/bin/sh
# What the app of the screens is called on a Mac, from the one place that says it: blood/ui_app/core/own_name.blood in a test build; in a release build
# (VB_KIND=release, release/lib.sh) the environment, as release/names.py writes it into the workspace's copy of that file.
#   mac/ui-shell/own-name.sh NAME|ID|SHARED|SAFARI|HOST|TEAM
set -eu
here=$(cd "$(dirname "$0")" && pwd); f=$here/../../blood/ui_app/core/own_name.blood
case "${1:-}" in NAME|ID|SHARED|SAFARI|HOST|TEAM) ;; *) echo "own-name: NAME, ID, SHARED, SAFARI, HOST or TEAM" >&2; exit 1 ;; esac
vb_root=$here/../..; . "$vb_root/release/lib.sh"
if vb_release; then
    case $1 in
        NAME) v=$(vb_id VULTI_APP_NAME "" "the name people see") ;;
        ID) v=$(vb_id VULTI_BUNDLE_ID "" "the app's identifier") ;;
        SHARED) v=$(vb_id VULTI_BUNDLE_ID "" "the app's identifier").shared ;;
        SAFARI) v=$(vb_id VULTI_BUNDLE_ID "" "the app's identifier").safari ;;
        HOST) v=$(vb_id VULTI_HOST_NAME "" "the browsers' native messaging host") ;;
        TEAM) v=$(vb_id VULTI_TEAM "" "the Apple team") ;;
    esac
else
    if [ "$1" = TEAM ]; then v=243DQ8379V; else v=$(sed -n "s/^pub const $1: str = \"\([A-Za-z0-9. ]*\)\"\$/\1/p" "$f"); fi     # the lab's team
fi
[ -n "$v" ] || { echo "own-name: $f does not say $1" >&2; exit 1; }
echo "$v"
