#!/bin/sh
# What the app is called on a Mac, for the kind of build this is: release/names.py is the one function that says it (the release names are the
# constants of blood/ui_app/core/own_name.blood; a test build gets the trial names derived from them).
#   mac/ui-shell/own-name.sh NAME|ID|SHARED|KEYS|SERVICE|SAFARI|HOST|TEAM
set -eu
here=$(cd "$(dirname "$0")" && pwd)
case "${1:-}" in NAME|ID|SHARED|KEYS|SERVICE|SAFARI|HOST|TEAM) ;; *) echo "own-name: NAME, ID, SHARED, KEYS, SERVICE, SAFARI, HOST or TEAM" >&2; exit 1 ;; esac
python3 "$here/../../release/names.py" --say "$1"
