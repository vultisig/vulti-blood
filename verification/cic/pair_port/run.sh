#!/bin/sh
set -eu
here=$(cd "$(dirname "$0")" && pwd)
. "$here/../../env.sh"
d=$(cd "$1" && pwd)
root=$(cd "$2" && pwd)
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
export BLOOD_STD_STORE=0
ulimit -s 65520
cert="$here/pair_port.bproof"
case ${3:-prove} in
    prove)
        python3 "$here/audit.py" "${VULTI_RUST:?Set VULTI_RUST to a clone of vultisig/vulti}"
        cd "$out"
        mkdir -p pkg apps/vproof/specs apps/vproof/proofs
        cp -R "$d/std" .
        cp -R "$d/pkg/verify" pkg/
        cp "$here/package.blood" apps/vproof/
        cp "$here/pair_spec.blood" apps/vproof/specs/
        cp "$here/pair.proof" apps/vproof/proofs/
        echo 'Workspace { members: ["std", "pkg/verify", "apps/vproof"] }' >workspace.blood
        python3 "$here/stage.py" "$root" "$out"
        cert="$out/pair_port.bproof"
        "$d/prover" prove --cic apps/vproof/specs --proofs apps/vproof/proofs \
            --prelude "$d/tools/verify/kernel-lean/reflect.bproof" \
            --check-lock "$here/pair_port.spec.lock" --bproof "$cert" >pair_port.log || { cat pair_port.log; exit 1; }
        cat pair_port.log
        grep -q '^BOUNDARY ok=true headlines=276 ' pair_port.log
        grep -q '^VC_LOCK root=3743570330d373ff2138bf57578fa225f12d3fa030999d44cf0c86568b7629ea receipts=243 theorems=19 ' pair_port.log
        test "$(grep -c '^PROVED ' pair_port.log)" = 33
        if grep -Eq '^(OPEN|FAIL|ASSUMED) |goals=0/|paths=0 ' pair_port.log; then exit 1; fi
        ;;
    --replay) ;;
    *) echo 'Expected prove or --replay' >&2; exit 2 ;;
esac
cd "$out"
set -- --spec-prefix Specs --contract-prefix Contracts
for prop in purpose role code seal open next response auth complete begin partial final \
            offer_wire reply_wire finish_wire contribute
do
    for name in rust_$prop.verified port_$prop.verified port_$prop.parity
    do
        set -- "$@" --headline "Contracts.vproof.$name:Proofs.vproof.$name"
    done
done
for name in der_width.verified port_partial.unlock_history port_open.history port_seal.history
do
    set -- "$@" --headline "Contracts.vproof.$name:Proofs.vproof.$name"
done
"$d/recheck" "$@" "$cert" >recheck.log || { cat recheck.log; exit 1; }
cat recheck.log
grep -q '^PROOF_OK format=bproof.v1 strict=true .* spec_lock=e425d14ef2c59cd481711dfa8747a2bc2b0e04237654f190fca35ddb46305563$' recheck.log
