#!/bin/sh
set -eu
here=$(cd "$(dirname "$0")" && pwd)
d=$(cd "$1" && pwd)
root=$(cd "$2" && pwd)
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
export BLOOD_STD_STORE=0
ulimit -s 65520
cd "$out"
cert="$here/history.bproof"
case ${3:-prove} in
    prove)
        mkdir -p pkg apps/vproof/specs apps/vproof/proofs
        cp -R "$d/std" .
        cp -R "$d/pkg/verify" pkg/
        cp "$here/package.blood" apps/vproof/
        cp "$here/session_spec.blood" apps/vproof/specs/
        cp "$here/history.proof" apps/vproof/proofs/
        echo 'Workspace { members: ["std", "pkg/verify", "apps/vproof"] }' >workspace.blood
        python3 "$here/stage.py" "$root" "$out"
        cert="$out/history.bproof"
        "$d/prover" prove --cic apps/vproof/specs --proofs apps/vproof/proofs \
            --prelude "$d/tools/verify/kernel-lean/reflect.bproof" \
            --check-lock "$here/history.spec.lock" --bproof "$cert" >history.log || { cat history.log; exit 1; }
        cat history.log
        grep -q '^BOUNDARY ok=true headlines=21 ' history.log
        grep -q '^PROVED vproof.receive_step .*goals=5/5 paths=4 ' history.log
        grep -q '^PROVED vproof.send_step .*goals=4/4 paths=3 ' history.log
        grep -q '^VC_LOCK root=925cb9b1942628bb0f5b585ac7643c1f4eeb5a827d023d44ff86c0a6b70af126 receipts=19 theorems=10 ' history.log
        ;;
    --replay) ;;
    *) echo 'Expected prove or --replay' >&2; exit 2 ;;
esac
set -- --spec-prefix Specs --contract-prefix Contracts
for name in receive_step.verified send_step.verified receive_step.monotone receive_step.success \
            receive_step.no_reuse receive_step.exhaustion send_step.no_reuse send_step.exhaustion \
            receive_step.exact_count send_step.exact_count receive_step.causality receive_step.ordered
do
    set -- "$@" --headline "Contracts.vproof.$name:Proofs.vproof.$name"
done
"$d/recheck" "$@" "$cert" >recheck.log || { cat recheck.log; exit 1; }
cat recheck.log
grep -q '^PROOF_OK format=bproof.v1 strict=true .* spec_lock=77c023eb7650c5a9d079d8561cd399da9e4050102cfdaa538ce4952ecf297606$' recheck.log
