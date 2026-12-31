#!/bin/sh
# Blood wants packages that depend on one another in one workspace, and this
# checkout has none at its root. So: a copy of them, laid out as here, under
# a workspace of their own.  stage.sh OUT
set -eu
top=$(cd "$(dirname "$0")/../../.." && pwd)
rm -rf "$1/blood"; mkdir -p "$1/blood/net"
for p in xchacha mlkem; do cp -r "$top/blood/$p" "$1/blood/$p"; rm -rf "$1/blood/$p/.blood"; done
for p in tls secure relaymap tcaddr nacl disco derp wireguard tcp6 tailcat libtailcat ways nearby bonjour here road; do cp -r "$top/blood/net/$p" "$1/blood/net/$p"; rm -rf "$1/blood/net/$p/.blood"; done
# Upstream's `cbor`: from beside the toolkit where BLOOD_SRC has it (as blood/ui_app/workspace.sh, for Blood 0.0.27), so that nothing is fetched and no lock
# is needed; without BLOOD_SRC by the lock, which is of v0.0.23 and which a newer Blood refuses.
rev=$(sed -n 's/^BLOOD_UI=//p' "$top/release/pins" | head -1); more=
if [ -n "${BLOOD_SRC:-}" ]; then
    rm -rf "$1/pkg"; git -C "$BLOOD_SRC" archive "$rev" pkg/cbor | tar -xf - -C "$1"; more=', "pkg/cbor"'
    sed 's/name: "cbor", source: .Blood/name: "cbor"/' "$top/blood/net/tcaddr/package.blood" >"$1/blood/net/tcaddr/package.blood"
    rm -f "$1/package.lock" "$1/blood/net/tcaddr/package.lock"
else cp "$(dirname "$0")/package.lock" "$1/package.lock"; fi
echo 'Workspace { members: ["blood/xchacha", "blood/mlkem", "blood/net/*"'"$more"'] }' >"$1/workspace.blood"
