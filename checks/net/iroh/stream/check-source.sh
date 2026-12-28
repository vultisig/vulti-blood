#!/bin/bash
# Check the real source graph. Only --smoke builds and runs a local executable.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../../../.." && pwd)
compiler=${1:?provide the local Blood compiler checkout}
dir=$(mktemp -d "${TMPDIR:-/tmp}/iroh-source.XXXXXXXX")
printf 'Offline source workspace %s\n' "$dir"
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 BLOOD_JOBS=1
blood --version
mkdir -p "$dir/blood/net/iroh"
cp -R "$root"/blood/net/iroh/{node,stream,quic} "$dir/blood/net/iroh/"
cp -R "$root/blood/net/tls" "$dir/blood/net/"
cp -R "$root/blood/mlkem" "$dir/blood/"
# Only the disposable test-dependency declaration changes. Resolve verify
# from the same fork revision as the compiler, without a Git mirror.
git -C "$compiler" archive f81cf33ecc0d7737615fbbd2ed188653fbaedafd pkg/verify | tar -x -C "$dir"
cd "$dir"
sed -i 's#name: "verify", source: .Blood#name: "verify", source: .Path { path: "../../../../pkg/verify" }#' blood/net/iroh/quic/package.blood
printf 'Workspace { toolchain: "0.0.25", members: ["blood/net/iroh/node", "blood/net/iroh/stream", "blood/net/iroh/quic", "blood/net/tls", "blood/mlkem", "pkg/verify"] }\n' >workspace.blood
case "${2:-}" in
    "") blood check blood/net/iroh/stream/ --all-errors </dev/null ;;
    --smoke)
        mkdir smoke
        cp "$here"/smoke/{main,package}.blood smoke/
        cp "$here"/smoke/identifier.blood blood/net/iroh/quic/
        sed -i 's/"pkg\/verify"\]/"pkg\/verify", "smoke"]/' workspace.blood
        blood build iroh_smoke.main --dev --symbols -o "$dir/iroh-smoke" </dev/null
        "$dir/iroh-smoke" </dev/null
        echo 'ok: real stream identifiers, route registration, queue dispatch and teardown'
        ;;
    *) echo 'expected an optional --smoke' >&2; exit 2 ;;
esac
