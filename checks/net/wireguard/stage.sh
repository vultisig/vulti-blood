#!/bin/sh
# Blood wants packages that depend on one another in one workspace, and this
# checkout has none at its root. So: a copy of the packages, laid out as
# here, under a workspace of their own.  stage.sh OUT [WIREGUARD FOLDER]
set -eu
top=$(cd "$(dirname "$0")/../../.." && pwd)
src=${2:-$top/blood/net/wireguard}
rm -rf "$1/blood" "$1/checks"
mkdir -p "$1/blood/net" "$1/checks/net/wireguard"
cp -r "$top/blood/xchacha" "$1/blood/xchacha"
cp -r "$src" "$1/blood/net/wireguard"
cp -r "$top/checks/net/wireguard/peer" "$top/checks/net/wireguard/ct" "$1/checks/net/wireguard/"
rm -rf "$1"/blood/*/.blood "$1/blood/net/wireguard/.blood" "$1"/checks/net/wireguard/*/.blood
echo 'Workspace { members: ["blood/xchacha", "blood/net/wireguard", "checks/net/wireguard/peer", "checks/net/wireguard/ct"] }' >"$1/workspace.blood"
