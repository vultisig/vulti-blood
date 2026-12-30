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
        cert="$work/chacha_port.bproof"
        "$d/prover" prove --cic apps/vproof/specs \
            --prelude "$d/tools/verify/kernel-lean/reflect.bproof" \
            --check-lock "$here/chacha_port.spec.lock" --bproof "$cert" >proof.log || { cat proof.log; exit 1; }
        cat proof.log
        grep -q '^BOUNDARY ok=true' proof.log
        grep -Fq 'PROVED vproof.quarters [pCIC total]: goals=1/1 paths=1 traps=0 ' proof.log
        ;;
    --replay) cert="$here/chacha_port.bproof" ;;
    *) echo 'Expected prove or --replay' >&2; exit 2 ;;
esac
set -- --spec-prefix Specs --contract-prefix Contracts
for name in quarters.verified double_round hchacha_words split_words; do
    set -- "$@" --headline "Contracts.vproof.$name:Proofs.vproof.$name"
done
"$d/recheck" "$@" "$cert"
