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
        cert="$work/universal_crypto.bproof"
        "$d/prover" prove --cic apps/vproof/specs \
            --prelude "$d/tools/verify/kernel-lean/reflect.bproof" \
            --check-lock "$here/universal_crypto.spec.lock" --bproof "$cert" >proof.log || { cat proof.log; exit 1; }
        cat proof.log
        grep -q '^BOUNDARY ok=true' proof.log
        grep -Eq '^PROVED vproof\.compress \[pCIC total\]: goals=1/1 paths=1 traps=0 ' proof.log
        ;;
    --replay) cert="$here/universal_crypto.bproof" ;;
    *) echo 'Expected prove or --replay' >&2; exit 2 ;;
esac
"$d/recheck" --spec-prefix Specs --contract-prefix Contracts \
    --headline Contracts.vproof.compress.verified:Proofs.vproof.compress.verified "$cert"
