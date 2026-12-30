#!/bin/sh
# Blood proof branch build, Vulti checkout and optional replay-only flag.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
d=$(cd "$1" && pwd)
root=$(cd "$2" && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cd "$work"
export BLOOD_STD_STORE=0
ulimit -s 65520
case ${3:-prove} in
    prove)
        mkdir -p pkg
        cp -R "$d/std" .
        cp -R "$d/pkg/verify" pkg/
        echo 'Workspace { members: ["std", "pkg/verify", "apps/vproof"] }' >workspace.blood
        python3 "$here/stage.py" "$root" "$work"
        cert="$work/gf256.bproof"
        "$d/prover" prove --cic apps/vproof/specs \
            --prelude "$d/tools/verify/kernel-lean/reflect.bproof" \
            --check-lock "$here/gf256.spec.lock" --bproof "$cert" >proof.log || { cat proof.log; exit 1; }
        cat proof.log
        grep -q '^BOUNDARY ok=true' proof.log
        for stem in gf rust; do
            grep -Fq "PROVED vproof.${stem}_mul [pCIC total]: goals=8/8 paths=1 traps=0 safety=4 " proof.log
            grep -Fq "PROVED vproof.${stem}_inv [pCIC total]: goals=11/11 paths=1 traps=0 safety=2 " proof.log
        done
        grep -Fq 'MODULAR_CLOSURE ok (2 callee edge(s), all proved in this run)' proof.log
        ;;
    --replay) cert="$here/gf256.bproof" ;;
    *) echo 'Expected prove or --replay' >&2; exit 2 ;;
esac
set -- --spec-prefix Specs --contract-prefix Contracts
for name in gf_mul.verified gf_inv.verified rust_mul.verified rust_inv.verified mul_agrees inv_agrees; do
    set -- "$@" --headline "Contracts.vproof.$name:Proofs.vproof.$name"
done
"$d/recheck" "$@" "$cert"
