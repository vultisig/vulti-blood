#!/bin/sh
# db.sh <name> <the workspace's folder>      prints the folder that a script gives Blood as BLOOD_DB for that workspace, and makes it.
# Blood keeps what it has compiled of a workspace in a store that goes by the workspace's root FOLDER (its file id and birth time, upstream's
# compiler/drive_core/paths.blood): a workspace removed and made again, with the same bytes, is compiled from nothing. On 4 cores the app took 220 s so,
# and 20 s with a BLOOD_DB that stays; the program is the same, byte for byte (reports/speed-of-work). With BLOOD_DB the store is where we say, whatever
# folder the workspace is in, and what it answers goes by the content of each source: so the gate's workspaces are still made anew every time.
#   A STORE BELONGS TO ONE WORKSPACE PATH. Given to a workspace at another path, Blood 0.0.23 warns ("belongs to workspace ...") and then builds
#   the sources of THAT path: in five seconds it handed back the old program for a changed source (reports/speed-of-work, the planted faults).
#   So the path is part of the store's name here, and no script names a store by itself. At its own path, in a root made anew, a changed source,
#   a changed toolkit and a deleted file each give what an empty cache gives, byte for byte.
#   The name is for people: what the workspace is (push-app, push-mac, fill-stand, next, walks, slow-app ...). Under the compiler's own hash: another compiler, another store. In the machine's scratch (VB_DB, by default
#   ~/.cache/vulti-blood-db), never in a checkout. A store nothing has used for VB_DB_DAYS (7) days goes, and one over VB_DB_GB (8) begins again. VB_DB=off: no store is named, as before.
# NEVER for building the compiler we pin: that wants an empty cache and store.
set -eu
name=${1:?the name}; ws=${2:?the workspace}
[ "${VB_DB:-}" != off ] || exit 0
root=${VB_DB:-$HOME/.cache/vulti-blood-db}
# A Mac has shasum and no sha256sum. With neither, or a sum that is not one, no store is named: a name without the path in it is the fault above.
if command -v sha256sum > /dev/null; then sha() { sha256sum; }; elif command -v shasum > /dev/null; then sha() { shasum -a 256; }; else exit 0; fi
sum=$(sha < "$(command -v blood)" | cut -c1-16)
# The path as Blood sees it: the folder is there when a build is.
mkdir -p "$ws"; at=$(cd "$ws" && pwd -P | sha | cut -c1-12)
case "$sum$at" in *[!0-9a-f]*) exit 0 ;; esac; [ ${#sum} = 16 ] && [ ${#at} = 12 ] || exit 0
name=$name-$at
# A store grows with every state of the sources it has seen (the app's: 3 GB after two runs, 4.3 GB after seven): over VB_DB_GB (8) it begins again.
if [ -d "$root/$sum/$name" ] && [ "$(du -sm "$root/$sum/$name" | cut -f1)" -gt $((${VB_DB_GB:-8} * 1024)) ]; then rm -rf "$root/$sum/$name"; fi
mkdir -p "$root/$sum/$name"; touch "$root/$sum/$name"
# Blood 0.0.27 refuses a store that group or others may write ("it must be a directory you own and not writable by group or others"); where
# new folders are made so (umask 002, as on GitHub's machines) the gate stopped at its first build (2026-12-31).
chmod go-w "$root/$sum/$name" "$root/$sum" 2> /dev/null || :
find "$root" -mindepth 2 -maxdepth 2 -type d -mtime +"${VB_DB_DAYS:-7}" -exec rm -rf {} + 2> /dev/null || :
find "$root" -mindepth 1 -maxdepth 1 -type d -empty -delete 2> /dev/null || :
echo "$root/$sum/$name"
