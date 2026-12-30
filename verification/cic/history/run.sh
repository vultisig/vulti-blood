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
        grep -q '^BOUNDARY ok=true headlines=17 ' history.log
        grep -q '^PROVED vproof.receive_step .*goals=5/5 paths=4 ' history.log
        grep -q '^PROVED vproof.send_step .*goals=4/4 paths=3 ' history.log
        grep -q '^VC_LOCK root=bea06b3821488b1d5f77318e23c65fd69908ebd91add99b04c904e96ada023b8 receipts=15 theorems=6 ' history.log
        ;;
    --replay) ;;
    *) echo 'Expected prove or --replay' >&2; exit 2 ;;
esac
set -- --spec-prefix Specs --contract-prefix Contracts
for name in receive_step.verified send_step.verified receive_step.monotone receive_step.success \
            receive_step.no_reuse receive_step.exhaustion send_step.no_reuse send_step.exhaustion
do
    set -- "$@" --headline "Contracts.vproof.$name:Proofs.vproof.$name"
done
"$d/recheck" "$@" "$cert" >recheck.log || { cat recheck.log; exit 1; }
cat recheck.log
grep -q '^PROOF_OK format=bproof.v1 strict=true .* spec_lock=2c58ea2161c4787da96f677bd674531cddcfef4f907955cb8f3a3c8aca33e9e0$' recheck.log
