#!/bin/sh
# Blood wants packages that depend on one another in one workspace, and this
# checkout has none at its root. So: a copy of them, laid out as here, under
# a workspace of their own.  stage.sh OUT
set -eu
top=$(cd "$(dirname "$0")/../../.." && pwd)
rm -rf "$1/blood"; mkdir -p "$1/blood/net"
for p in xchacha mlkem; do cp -r "$top/blood/$p" "$1/blood/$p"; rm -rf "$1/blood/$p/.blood"; done
for p in tls secure relaymap tcaddr nacl disco derp wireguard tcp6 tailcat libtailcat nearby bonjour here road; do cp -r "$top/blood/net/$p" "$1/blood/net/$p"; rm -rf "$1/blood/net/$p/.blood"; done
echo 'Workspace { members: ["blood/xchacha", "blood/mlkem", "blood/net/*"] }' >"$1/workspace.blood"
cp "$(dirname "$0")/package.lock" "$1/package.lock"
