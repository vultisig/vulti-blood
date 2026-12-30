#!/bin/sh
# Produce and independently check every named contract and induction theorem.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
dir=$(cd "$1" && pwd)
root=$(cd "$2" && pwd)
mode=${3:---check}
case "$mode" in --check|--record|--replay) ;; *) exit 2;; esac
export BLOOD_STD_STORE=0
ulimit -s 65520
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
cd "$scratch"
if [ "$mode" != --replay ]; then
    mkdir -p pkg
    cp -R "$dir/std" .
    cp -R "$dir/pkg/verify" pkg/
    echo 'Workspace { members: ["std", "pkg/verify", "apps/vproof"] }' > workspace.blood
fi
for suite in formation combining restore credentials rotation records admission; do
    evidence="$here/evidence/$suite"
    bundle="$evidence.bproof"
    names="$evidence.names"
    if [ "$mode" != --replay ]; then
        rm -rf apps/vproof
        python3 "$here/stage.py" "$root" "$suite"
        set --
        if [ -d apps/vproof/proofs ]; then set -- --proofs apps/vproof/proofs; fi
        if [ "$mode" = --record ]; then
            names=$suite.names
            set -- "$@" --write-lock "$suite.spec.lock"
        else
            cmp "$names" "$suite.names"
            set -- "$@" --check-lock "$evidence.spec.lock"
        fi
        bundle=$suite.bproof
        "$dir/prover" prove --cic apps/vproof/specs "$@" --prelude "$dir/tools/verify/kernel-lean/reflect.bproof" --bproof "$bundle" >"$suite.log" 2>&1 || { cat "$suite.log"; exit 1; }
        cat "$suite.log"
        if [ "$suite" = records ]; then
            grep -q '^MODULAR_CLOSURE ok .*all proved in this run' "$suite.log"
        fi
        grep -q '^BOUNDARY ok=true' "$suite.log"
        [ "$(grep -Ec '^(THEOREM|PROVED) ' "$suite.log")" -eq "$(wc -l < "$names")" ]
        if grep -Eq 'goals=0/|paths=0 |^OPEN |^FAIL |^ASSUMED ' "$suite.log"; then exit 1; fi
    fi
    set -- --spec-prefix Specs --contract-prefix Contracts
    while read -r target; do
        set -- "$@" --headline "Contracts.vproof.$target:Proofs.vproof.$target"
    done <"$names"
    "$dir/recheck" "$@" "$bundle" >"$suite.recheck" 2>&1 || { cat "$suite.recheck"; exit 1; }
    cat "$suite.recheck"
    grep -q '^PROOF_OK .*strict=true' "$suite.recheck"
    if [ "$mode" = --record ]; then
        sed -E 's@prelude: .*/reflect.bproof@prelude: SCRATCH/reflect.bproof@' "$suite.log" > "$evidence.log"
        cp "$bundle" "$suite.spec.lock" "$suite.recheck" "$names" "$here/evidence/"
    else
        cmp "$suite.recheck" "$evidence.recheck"
    fi
done
