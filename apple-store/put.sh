#!/bin/sh
# put.sh FOLDER ...            the privacy manifest and the notices of what the apps are made from (NOTICE, THIRD-PARTY-NOTICES.md) into each FOLDER:
# put.sh --notices FOLDER ...  the notices alone, for the watch app, whose manifest is the released one (watch/project.py)
# An iPhone bundle's own folder, or a Mac bundle's Contents/Resources. Before the bundle is signed: they are under its seal.
# Who calls it, and that nobody left it out: carried.sh. ios/lab/project.yml and publish.sh name the files themselves.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/.." && pwd); manifest=$here/PrivacyInfo.xcprivacy
[ "${1:-}" != --notices ] || { manifest=; shift; }
[ $# -gt 0 ] || { echo "put: no folder" >&2; exit 2; }
for to in "$@"; do
    [ -d "$to" ] || { echo "put: no folder $to" >&2; exit 1; }
    for f in ${manifest:+"$manifest"} "$root/NOTICE" "$root/THIRD-PARTY-NOTICES.md"; do cp "$f" "$to/"; chmod 644 "$to/$(basename "$f")"; done
done
