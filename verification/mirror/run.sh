#!/bin/sh
set -eu
here=$(cd "$(dirname "$0")" && pwd)
src=${BLOOD_SRC:-"$HOME/Dev/Vulti/blood-fork"}
root=${VULTI_ROOT:-"$here/../.."}
case "$(blood --version)" in "blood 0.0.22 (#609f4152,"*|"blood 0.0.22 (#22a8a91f,"*) ;; *) exit 2;; esac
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
