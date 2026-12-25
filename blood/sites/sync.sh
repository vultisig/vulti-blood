#!/bin/sh
# Copies into this package what others have the source of: the rules that find a
# host's site (blood/quick/sites.blood), and `str::to_lowercase` (blood/quick's
# text.blood and casing.blood, copies themselves of blood/item's).
#   blood/sites/sync.sh           write the copies
#   blood/sites/sync.sh --check   say which differ, and fail
set -eu
cd "$(dirname "$0")"
bad=0
put() { # source, its namespace, copy, its namespace
    grep -q "^namespace $2\$" "$1" || { echo "sync: $1 has no 'namespace $2'" >&2; exit 1; }
    { echo "// A COPY of $1, made by blood/sites/sync.sh: do not edit."; sed "/^\/\/ A COPY of /d; s/^namespace $2\$/namespace $4/" "$1"; } > "$3.new"
    if [ "${check:-}" = --check ]; then
        cmp -s "$3.new" "$3" || { echo "sync: $3 is not a copy of the source" >&2; bad=1; }
        rm "$3.new"
    else
        mv "$3.new" "$3"
    fi
}
check=${1:-}
put ../quick/sites.blood quick.sites rules.blood sites.rules
put ../quick/text.blood quick.text text.blood sites.text
put ../quick/casing.blood quick.text casing.blood sites.text
exit $bad
