#!/bin/sh
# derp takes nacl by path, which Blood allows only inside one workspace: a copy
# of the two in OUT with a workspace.blood over them. stage.sh OUT [blood/net]
set -eu
from=${2:-$(cd "$(dirname "$0")/../../../blood/net" && pwd)}
mkdir -p "$1"
rm -rf "$1/nacl" "$1/derp"
cp -r "$from/nacl" "$from/derp" "$1/"
echo 'Workspace { members: ["nacl", "derp"] }' >"$1/workspace.blood"
