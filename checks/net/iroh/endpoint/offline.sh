#!/bin/bash
# Run only the bundled, deterministic, in-memory client/server exchange.
# No custom credentials, live sockets or system trust store.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../../../.." && pwd)
compiler=${1:?provide the local Blood compiler checkout}
shift
app=0
if [ "${1:-}" = --app ]; then app=1; shift; fi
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
if [ "$app" = 1 ]; then
    # The factory is private to bquic tests. Place test-only copies of
    # the adapter under its namespace to avoid a circular test dependency.
    cp -R "$root/blood/net/iroh/node" blood/net/iroh/
    sed -i 's#"blood/net/iroh/quic"#"blood/net/iroh/node", "blood/net/iroh/quic"#' workspace.blood
    q=blood/net/iroh/quic
    # Test helpers providing the queue owner need Clock at package
    # scope. Mirror the app worker capabilities in the disposable copy.
    sed -i 's/^    caps: \[.Fs\]/    caps: [.Fs, .Clock, .Scheduler]/; s#^    deps: \[#    deps: [Dep { name: "iroh_node", source: .Path { path: "../node" }, caps: [.Clock] }, #' "$q/package.blood"
    for file in "$root"/blood/net/iroh/stream/*.blood "$root"/blood/net/iroh/server/{session,established}.blood; do
        name=$(basename "$file" .blood)
        if [ "$name" = package ]; then continue; fi
        sed -e 's/^namespace iroh_/namespace bquic.iroh_/' -e 's/iroh_stream\./bquic.iroh_stream./g' "$file" >"$q/app_${name}_tests.blood"
    done
    cp "$here/app_bridge.blood" "$q/app_bridge_tests.blood"
    case_name="established app frames cross the original in-memory endpoint"
fi
blood test bquic -k "$case_name" "$@" </dev/null 2>&1 | tee result
grep -q 'picked=1 executed=1 passed=1 failed=0 skipped=0 refused=0' result
