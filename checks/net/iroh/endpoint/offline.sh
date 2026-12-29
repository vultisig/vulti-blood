#!/bin/bash
# Run only the bundled, deterministic, in-memory client/server exchange.
# No custom credentials, live sockets or system trust store.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../../../.." && pwd)
compiler=${1:?provide the local Blood compiler checkout}
shift
if [ "$#" -gt 1 ]; then exit 2; fi
if [ "$#" = 1 ] && [ "${1:-}" != --release ]; then exit 2; fi
dir=$(mktemp -d "${TMPDIR:-/tmp}/iroh-endpoint.XXXXXXXX")
printf 'Offline endpoint workspace %s\n' "$dir"
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 BLOOD_JOBS=1
blood --version
mkdir -p "$dir/blood/net/iroh"
cp -R "$root/blood/net/iroh/quic" "$dir/blood/net/iroh/"
cp -R "$root/blood/net/tls" "$dir/blood/net/"
cp -R "$root/blood/mlkem" "$dir/blood/"
git -C "$compiler" archive f81cf33ecc0d7737615fbbd2ed188653fbaedafd pkg/verify | tar -x -C "$dir"
cd "$dir"
# Resolve only the test dependency from the pinned local compiler.
sed -i 's#name: "verify", source: .Blood#name: "verify", source: .Path { path: "../../../../pkg/verify" }#' blood/net/iroh/quic/package.blood
printf 'Workspace { toolchain: "0.0.25", members: ["blood/net/iroh/quic", "blood/net/tls", "blood/mlkem", "pkg/verify"] }\n' >workspace.blood
case_name="our client and our server agree"
grep -qF "test \"$case_name\"" blood/net/iroh/quic/endpoint_net_tests.blood
blood test bquic -k "$case_name" "$@" </dev/null 2>&1 | tee result
grep -q 'picked=1 executed=1 passed=1 failed=0 skipped=0 refused=0' result
