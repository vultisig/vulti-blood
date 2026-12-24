#!/bin/sh
# The ported modules, from the commit VB_REV (default HEAD), side by side in
# modules/ as scripts/build-apple.sh does it: without tests, and without the
# seams, which are for C. Each keeps its own namespace.
set -eu
cd "$(dirname "$0")"
root=$(git rev-parse --show-toplevel)
rev=$(git rev-parse "${VB_REV:-HEAD}")
rm -rf modules
for m in list_model item totp health genpass login_page; do
    mkdir -p "modules/$m"
    for f in $(git -C "$root" ls-tree --name-only "$rev" "blood/$m/" | grep '\.blood$' | grep -v -e '_tests\.blood$' -e '/package\.blood$' -e '/seam\.blood$'); do
        git -C "$root" show "$rev:$f" > "modules/$m/$(basename "$f")"
    done
done
echo "$rev" > modules/revision
