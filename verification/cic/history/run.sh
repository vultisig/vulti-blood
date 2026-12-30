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
        grep -q '^VC_LOCK root=07386c7162aaa181a4ea68847a26ccbeb270120f1ee0a95f8f625bd8fd154298 receipts=19 theorems=10 ' history.log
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
grep -q '^PROOF_OK format=bproof.v1 strict=true .* spec_lock=303a87e91e51442972e42527cbe0e4b8fd4f9f1f77745b126008413848a4741e$' recheck.log
