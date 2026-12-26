#!/bin/sh
# A workspace of the prototype, upstream's `ui` and the ported modules, side by side.
#   BLOOD_SRC=<clone of github.com/anomalyco/blood at v0.0.23> modules.sh <folder>
# The modules come from the commit VB_REV (default HEAD), without tests and without
# the seams, which are for C. Each keeps its own namespace. The prototype itself is
# taken as it is here. Nothing is downloaded.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
: "${BLOOD_SRC:?a clone of upstream at v0.0.23}"
to=${1:?the folder to make}
root=$(git -C "$here" rev-parse --show-toplevel)
rev=$(git -C "$root" rev-parse "${VB_REV:-HEAD}")
rm -rf "$to/pkg" "$to/proto"
mkdir -p "$to/pkg" "$to/proto/modules" "$to/proto/mac"
git -C "$BLOOD_SRC" archive v0.0.23 pkg/abi pkg/ui pkg/verify | tar -xf - -C "$to"
cp "$here"/*.blood "$to/proto/"
cp "$here"/mac/*.m "$here"/mac/*.h "$to/proto/mac/"
for m in list_model item totp health genpass login_page; do
    mkdir -p "$to/proto/modules/$m"
    for f in $(git -C "$root" ls-tree --name-only "$rev" "blood/$m/" | grep '\.blood$' | grep -v -e '_tests\.blood$' -e '/package\.blood$' -e '/seam\.blood$'); do
        git -C "$root" show "$rev:$f" > "$to/proto/modules/$m/$(basename "$f")"
    done
done
echo "$rev" > "$to/proto/modules/revision"
echo 'Workspace { members: ["pkg/abi", "pkg/verify", "pkg/ui", "pkg/ui/app", "pkg/ui/authority", "pkg/ui/doc", "pkg/ui/handoff", "pkg/ui/render_plan", "pkg/ui/tokens", "proto"] }' > "$to/workspace.blood"
