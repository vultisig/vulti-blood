#!/bin/bash
# Check the real source graph. No server, connection or socket is created.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../../../.." && pwd)
compiler=${1:?provide the local Blood compiler checkout}
dir=$(mktemp -d "${TMPDIR:-/tmp}/iroh-server-source.XXXXXXXX")
printf 'Offline source workspace %s\n' "$dir"
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 BLOOD_JOBS=1
blood --version
mkdir -p "$dir/blood/net/iroh"
cp -R "$root"/blood/net/iroh/{node,stream,datagram,server,quic} "$dir/blood/net/iroh/"
cp -R "$root/blood/net/tls" "$dir/blood/net/"
cp -R "$root/blood/mlkem" "$dir/blood/"
# Only the disposable test-dependency declaration changes. Resolve verify
# from the same fork revision as the compiler, without a Git mirror.
git -C "$compiler" archive f81cf33ecc0d7737615fbbd2ed188653fbaedafd pkg/verify | tar -x -C "$dir"
cd "$dir"
sed -i.bak 's#name: "verify", source: .Blood#name: "verify", source: .Path { path: "../../../../pkg/verify" }#' blood/net/iroh/quic/package.blood
printf 'Workspace { toolchain: "0.0.25", members: ["blood/net/iroh/node", "blood/net/iroh/stream", "blood/net/iroh/datagram", "blood/net/iroh/server", "blood/net/iroh/quic", "blood/net/tls", "blood/mlkem", "pkg/verify"] }\n' >workspace.blood
blood check blood/net/iroh/server/ --all-errors </dev/null
