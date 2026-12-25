#!/bin/sh
# Copies the JSON reader blood/sjson/sjson.blood into the packages that use it,
# each copy in a namespace of its package (as every shared file here: a path
# dependency would need a workspace, and build-apple.sh puts the packages'
# files into one). Edit the source, then run this. share and device have theirs
# from sync-cryp.sh; quick, passkey, actlog, sync and shares from the
# sync-copies.sh of their harnesses.
#
#   scripts/sync-sjson.sh           write the copies
#   scripts/sync-sjson.sh --check   say which differ, and fail (harness-sjson's
#                                   tests/copies.rs runs it)
set -eu
cd "$(dirname "$0")/.."
modules="merge health item csv totp code_import"
bad=0
# The agent's package lies deeper; its namespace is agent.sjson.
for m in $modules helpers/agent; do
    copy=blood/$m/sjson.blood
    sed -e "s/^namespace sjson\$/namespace ${m##*/}.sjson/" \
        -e "s|^// THE SOURCE is blood/sjson/sjson.blood\. The other packages have copies in a\$|// A COPY of blood/sjson/sjson.blood. The packages have copies in a|" \
        blood/sjson/sjson.blood > "$copy.new"
    if [ "${1:-}" = --check ]; then
        cmp -s "$copy.new" "$copy" || { echo "sync-sjson: $copy is not a copy of the source" >&2; bad=1; }
        rm "$copy.new"
    else
        mv "$copy.new" "$copy"
    fi
done
exit $bad
