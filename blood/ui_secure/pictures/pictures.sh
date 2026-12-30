#!/bin/sh
# pictures.sh [plain]   what pkg/image leaves in freed memory, and on a stack of its own, of a picture that is marked secret: nothing. `plain`: without the mark, which leaves some.
# BLOOD_SRC: a clone of vultisig/blood whose pkg/image has the marked functions; BLOOD_STD_STORE: that clone's own std, sealed by
# `blood build --std-store FOLDER` in it, for std.mem.wiping.
set -eu
here=$(cd "$(dirname "$0")" && pwd); : "${BLOOD_SRC:?a clone of vultisig/blood}"
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
: "${BLOOD_STD_STORE:?its std}"
cp -R "$BLOOD_SRC/pkg/image" "$here/probe" "$work/"
echo 'Workspace { members: ["image", "probe"] }' > "$work/workspace.blood"
cd "$work"; blood build --release probe.main -o "$work/pictures" >&2
"$work/pictures" "$@"
