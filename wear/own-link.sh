#!/bin/sh
# own-link.sh FILE...     VB_TRIAL=try alone: a pair that stands beside another Vulti on the same phone and watch (org.vulti.blood.try) finds its own other half and not the other's.
# The link and the ask go by two fixed service UUIDs, the same for every application id (...9e41, ...9e42); in the copies named here they become ...9e51 and ...9e52. For the phone's
# Wrist.java and the watch's BluetoothLink.kt and Wake.kt, each in a build's own copy; called by android/ui_shell/apk.sh and wear/release.sh, by both or the two halves don't meet.
set -eu
[ "${VB_TRIAL:-}" = try ] || { echo "own-link: for VB_TRIAL=try alone" >&2; exit 2; }
of=6f0b6c0e-3d0a-4f39-9a55-7c1f6a2f9e
for m in 41:51 42:52; do
    [ "$(cat "$@" | grep -c "\"$of${m%:*}\"")" = 1 ] || { echo "own-link: $of${m%:*} is not there once" >&2; exit 1; }
    for f; do sed "s/\"$of${m%:*}\"/\"$of${m#*:}\"/" "$f" > "$f.own"; cat "$f.own" > "$f"; rm "$f.own"; done
done
