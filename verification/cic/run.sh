#!/bin/sh
set -eu
here=$(cd "$(dirname "$0")" && pwd)
. "$here/../env.sh"
root=${VULTI_ROOT:-"$here/../.."}
: "${BLOOD_SRC:?Set BLOOD_SRC to a Blood clone with feat/formal-verify}"
rev=fe71aaefeb53982af2dd4b32ceaf81782250203c
vt_proof
# A replay of nothing is not a replay: every certificate must be here, and the named one.
if [ "${1:-}" = "--replay" ]; then python3 -B "$here/../evidence.py" verify; fi
dir=$(mktemp -d)
echo "Proof build $dir"
git -C "$BLOOD_SRC" archive "$rev" > "$dir/source.tar"
tar -xf "$dir/source.tar" -C "$dir"
root=$(cd "$root" && pwd)
export VULTI_ROOT="$root"
if [ "${1:-}" != "--replay" ]; then
    sh "$here/../reference/transport.sh"
fi
cd "$dir"
export BLOOD_STD_STORE=0
ulimit -s 65520 || true
blood build --dev blood_check_proof.main -o "$dir/recheck"
areas() {
    for area in crypto network state expiry packet history universal_crypto storage hexcodec; do
        sh "$here/$area/run.sh" "$dir" "$root" "$@"
    done
}
if [ "${1:-}" = "--replay" ]; then
    areas --replay
    for area in gf256 truncation handshake vaultlife chacha_port pair_port; do sh "$here/$area/run.sh" "$dir" "$root" --replay; done
    for area in rounding bulk_port quic_wire decoy_port signed decompose share_port slot_port tls_wire hint make_hint iroh_port backup_port key_port vault_port tailcat_port barrett_port mont_port kem_port kem_key store_port tls_state canon_port worker threshold_ids quic_port quic_align decoy_state; do
        sh "$here/$area/run.sh" "$dir" "$root" --replay
    done
    for cert in "$here"/evidence/*.bproof; do
        "$here/check.sh" "$dir/recheck" "$here/evidence" "$(basename "$cert" .bproof)"
    done
    exit
fi
python3 -B "$here/../reference/oracle.py"
(
    unset BLOOD_STD_STORE
    python3 -B "$here/../reference/compare.py"
)
# Patch the producer only. The independent checker above is unmodified.
patch -s -p1 <"$here/toolchain/path-budget.patch"
blood build --dev blood.drive.main -o "$dir/prover"
prove() {
    suite=$1
    target=$2
    "$dir/prover" prove --cic "$target" --prelude "$dir/tools/verify/kernel-lean/reflect.bproof" \
        --check-lock "$here/evidence/$suite.spec.lock" --bproof "$suite.bproof" >"$suite.log" || { cat "$suite.log"; exit 1; }
    cat "$suite.log"
    grep -q 'BOUNDARY ok=true' "$suite.log"
    if grep -q 'goals=0/\|paths=0 ' "$suite.log"; then exit 1; fi
    "$here/check.sh" "$dir/recheck" "$PWD" "$suite"
}
# The upstream DER proofs depend on surrounding TLS declarations.
cp "$root/blood/net/tls/der.blood" pkg/tls/der.blood
prove der pkg/tls/specs/der_spec.blood
for suite in vulti extra tls; do
    mkdir -p "$suite/pkg"
    cp -R std "$suite/"
    cp -R pkg/verify "$suite/pkg/"
    if [ "$suite" = tls ]; then
        python3 "$here/tls.py" "$root" "$dir" "$dir/tls"
        echo 'Workspace { members: ["std", "pkg/verify", "pkg/tls"] }' >tls/workspace.blood
        (cd tls && prove tls pkg/tls/specs/record_spec.blood)
    else
        echo 'Workspace { members: ["std", "pkg/verify", "apps/vproof"] }' >"$suite/workspace.blood"
        if [ "$suite" = vulti ]; then
            python3 "$here/stage.py" "$root" "$dir/vulti"
        else
            mkdir -p extra/apps/vproof/specs
            cp vulti/apps/vproof/package.blood extra/apps/vproof/
            python3 "$here/extra.py" "$root" "$dir/extra"
            for sym in no_room sealed_len; do mv "extra/apps/vproof/specs/${sym}_spec.blood" "$sym.pending"; done
        fi
        (cd "$suite" && prove "$suite" apps/vproof/specs)
    fi
done
for sym in no_room sealed_len; do
    spec="apps/vproof/specs/${sym}_spec.blood"
    cp "$sym.pending" "extra/$spec"
    (cd extra && prove "$sym" "$spec")
done
staged() {
    suite=$1
    mkdir -p "$suite/pkg"
    cp -R std "$suite/"
    cp -R pkg/verify "$suite/pkg/"
    cp vulti/workspace.blood "$suite/"
    python3 "$here/$suite/stage.py" "$root" "$dir/$suite"
    (cd "$suite" && prove "$suite" apps/vproof/specs)
}
for suite in time access framing decode pairtext mirror; do staged "$suite"; done
for suite in host_byte token_byte; do
    mkdir -p "$suite/pkg"
    cp -R std "$suite/"
    cp -R pkg/verify "$suite/pkg/"
    cp vulti/workspace.blood "$suite/"
    python3 "$here/derp/stage.py" "$root" "$dir/$suite" "$suite"
    (cd "$suite" && prove "$suite" apps/vproof/specs)
done
areas
# A tactic can change term selection even for already closed goals.
# Preserve the producer for the earlier bundles and their exact replay receipts.
patch -s -p1 <"$here/toolchain/contradiction.patch"
blood build --dev blood.drive.main -o "$dir/prover"
for suite in concurrent isolation threshold; do staged "$suite"; done
for area in gf256 truncation handshake vaultlife chacha_port pair_port; do sh "$here/$area/run.sh" "$dir" "$root"; done
patch -s -p1 <"$here/toolchain/mask-bound.patch"
blood build --dev blood.drive.main -o "$dir/prover"
for suite in ids widecodec; do staged "$suite"; done
for area in rounding bulk_port quic_wire decoy_port; do
    sh "$here/$area/run.sh" "$dir" "$root"
done
patch -s -p1 <"$here/toolchain/signed.patch"
blood build --dev blood.drive.main -o "$dir/prover"
sh "$here/signed/run.sh" "$dir" "$root"
sh "$here/decompose/run.sh" "$dir" "$root"
for area in share_port slot_port; do
    sh "$here/$area/run.sh" "$dir" "$root"
done
patch -s -p1 <"$here/toolchain/signed-compare.patch"
blood build --dev blood.drive.main -o "$dir/prover"
sh "$here/hint/run.sh" "$dir" "$root"
patch -s -p1 <"$here/toolchain/swap.patch"
blood build --dev blood.drive.main -o "$dir/prover"
sh "$here/tls_wire/run.sh" "$dir" "$root"
for area in iroh_port backup_port key_port; do
    sh "$here/$area/run.sh" "$dir" "$root"
done
patch -s -p1 <"$here/toolchain/signed-mask.patch"
blood build --dev blood.drive.main -o "$dir/prover"
sh "$here/make_hint/run.sh" "$dir" "$root"
for area in vault_port tailcat_port barrett_port; do
    sh "$here/$area/run.sh" "$dir" "$root"
done
patch -s -p1 <"$here/toolchain/signed-trunc.patch"
blood build --dev blood.drive.main -o "$dir/prover"
for area in mont_port kem_port kem_key store_port tls_state; do
    sh "$here/$area/run.sh" "$dir" "$root"
done
patch -s -p1 <"$here/toolchain/elab-signed.patch"
patch -s -p1 <"$here/toolchain/lower-signed.patch"
blood build --dev blood.drive.main -o "$dir/prover"
sh "$here/canon_port/run.sh" "$dir" "$root"
for area in worker threshold_ids quic_port quic_align decoy_state; do
    sh "$here/$area/run.sh" "$dir" "$root"
done
