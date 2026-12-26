#!/bin/sh
# A workspace of the app, upstream's `ui` and the Blood core, side by side.
#   BLOOD_SRC=<clone of github.com/anomalyco/blood at v0.0.23> workspace.sh <folder> [patch ...]
# <folder>/app is one package: the core as mac/blood-ffi/build.sh puts it together
# (gather.py), its functions (mac/blood-ffi/*.blood, called here as Blood, with no C
# between), and this folder's screens. The core comes from the commit VB_REV (default
# HEAD); this folder and i18n's words as they are here. A patch, applied to <folder>/app
# with -p1, is for the broken copies of the tests alone. Nothing is downloaded.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
: "${BLOOD_SRC:?a clone of upstream at v0.0.23}"
to=${1:?the folder to make}; shift
root=$(git -C "$here" rev-parse --show-toplevel)
rev=$(git -C "$root" rev-parse "${VB_REV:-HEAD}")
mkdir -p "$to"; to=$(cd "$to" && pwd)
rm -rf "$to/pkg" "$to/app" "$to/ports"
mkdir -p "$to/ports" "$to/app/mac"
git -C "$BLOOD_SRC" archive v0.0.23 pkg/abi pkg/ui pkg/verify pkg/image | tar -xf - -C "$to"
# The same ports as mac/blood-ffi/build.sh.
modules="genpass totp usage health psl sites item idscan list_model password_import login_page
    shares seal unlock cosign emergency sshroot code_import csv picture_key vault sync actlog behind quick pairing passkey share device"
files="blob/blob blob/cryp xchacha/xchacha vaults/vaults vaults/text vaults/tables vaults/cryp vaults/base32"
git -C "$root" archive "$rev" $(for m in $modules; do echo "blood/$m"; done; for f in $files; do echo "blood/$f.blood"; done) | tar -xf - -C "$to/ports"
find "$to/ports" \( -name '*_tests.blood' -o -name package.blood -o -name 'seam*.blood' -o -name '*_seam.blood' \) -exec rm {} +
python3 "$root/mac/blood-ffi/gather.py" "$to/ports/blood" "$to/app"
cp "$root"/mac/blood-ffi/*.blood "$to/app/mac/"
python3 "$here/direct.py" "$to/app/mac"
(cd "$here" && find . -name '*.blood' | tar -cf - -T -) | tar -xf - -C "$to/app"
for p in "$@"; do patch -s -d "$to/app" -p1 < "$p"; done
echo 'Workspace { members: ["pkg/abi", "pkg/verify", "pkg/image", "pkg/ui", "pkg/ui/app", "pkg/ui/authority", "pkg/ui/doc", "pkg/ui/handoff", "pkg/ui/render_plan", "pkg/ui/tokens", "app"] }' > "$to/workspace.blood"
