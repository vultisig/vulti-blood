#!/bin/sh
set -eu
here=$(cd "$(dirname "$0")" && pwd)
. "$here/../env.sh"
vt_src
src=$BLOOD_SRC
root=${VULTI_ROOT:-"$here/../.."}
vt_core
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
git -C "$src" archive 0d07ddcf89721ce27cff19f8a346029fc0f28937 pkg/verify >"$work/verify.tar"
tar -xf "$work/verify.tar" -C "$work"
for pkg in actlog behind sync; do
    mkdir "$work/$pkg"
    cp "$root/blood/$pkg/"*.blood "$work/$pkg/"
done
mkdir "$work/mirror"
cp "$here/"*.blood "$work/mirror/"
python3 "$here/stage.py" "$root" "$work/mirror"
cd "$work"
echo 'Workspace { members: ["pkg/verify","actlog","behind","sync","mirror"] }' >workspace.blood
blood check mirror
blood test mirror --timeout 480
