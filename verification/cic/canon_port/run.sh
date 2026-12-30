#!/bin/sh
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
bundle="$here/evidence/canon_port.bproof"
if [ "$mode" != --replay ]; then
    mkdir pkg
    cp -R "$dir/std" .
    cp -R "$dir/pkg/verify" pkg/
    echo 'Workspace { members: ["std", "pkg/verify", "apps/vproof"] }' >workspace.blood
    python3 "$here/stage.py" "$root" "$scratch"
    flag=--check-lock
    lock="$here/evidence/canon_port.spec.lock"
    if [ "$mode" = --record ]; then flag=--write-lock; lock=canon_port.spec.lock; fi
    bundle=canon_port.bproof
    "$dir/prover" prove --cic apps/vproof/specs --proofs apps/vproof/proofs --prelude "$dir/tools/verify/kernel-lean/reflect.bproof" \
        "$flag" "$lock" --bproof "$bundle" >canon_port.log 2>&1 || { cat canon_port.log; exit 1; }
    cat canon_port.log
    grep -q '^BOUNDARY ok=true' canon_port.log
    grep -Fq " receipts=39 theorems=1 " canon_port.log
    [ "$(grep -c '^PROVED ' canon_port.log)" -eq 3 ]
    if grep -Eq 'goals=0/|paths=0 |^OPEN |^FAIL |^ASSUMED ' canon_port.log; then exit 1; fi
fi
set -- --headline "Contracts.vproof.canon.satisfiable:Proofs.vproof.canon.satisfiable"
for target in canon rust_lane compare; do
    set -- "$@" --headline "Contracts.vproof.$target.verified:Proofs.vproof.$target.verified"
done
"$dir/recheck" --spec-prefix Specs --contract-prefix Contracts "$@" "$bundle" >canon_port.recheck 2>&1 || { cat canon_port.recheck; exit 1; }
cat canon_port.recheck
grep -q '^PROOF_OK .*strict=true' canon_port.recheck
if [ "$mode" = --record ]; then
    sed -E 's@prelude: .*/reflect.bproof@prelude: SCRATCH/reflect.bproof@' canon_port.log > "$here/evidence/canon_port.log"
    cp canon_port.bproof canon_port.spec.lock canon_port.recheck "$here/evidence/"
else
    cmp canon_port.recheck "$here/evidence/canon_port.recheck"
fi
