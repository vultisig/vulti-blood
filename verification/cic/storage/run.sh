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
bundle="$here/evidence/storage.bproof"
if [ "$mode" != --replay ]; then
    mkdir -p pkg
    cp -R "$dir/std" .
    cp -R "$dir/pkg/verify" pkg/
    echo 'Workspace { members: ["std", "pkg/verify", "apps/vproof"] }' > workspace.blood
    python3 "$here/stage.py" "$root" "$PWD"
    flag=--check-lock
    lock="$here/evidence/storage.spec.lock"
    if [ "$mode" = --record ]; then flag=--write-lock; lock=storage.spec.lock; fi
    bundle=storage.bproof
    "$dir/prover" prove --cic apps/vproof/specs --proofs apps/vproof/proofs --prelude "$dir/tools/verify/kernel-lean/reflect.bproof" \
        "$flag" "$lock" --bproof "$bundle" >storage.log 2>&1 || { cat storage.log; exit 1; }
    cat storage.log
    grep -q '^BOUNDARY ok=true' storage.log
    [ "$(grep -c '^PROVED ' storage.log)" -eq 8 ]
    if grep -Eq 'goals=0/|paths=0 |^OPEN |^FAIL ' storage.log; then exit 1; fi
fi
set --
for target in ack_implies_recovery ack fold_slot installed prefer_disk recover saved epoch_step; do
    set -- "$@" --headline "Contracts.vproof.$target.verified:Proofs.vproof.$target.verified"
done
for theorem in epoch_step.monotone epoch_step.published fold_slot.backward ack.all_changed; do
    set -- "$@" --headline "Contracts.vproof.$theorem:Proofs.vproof.$theorem"
done
"$dir/recheck" --spec-prefix Specs --contract-prefix Contracts "$@" "$bundle" >storage.recheck 2>&1 || { cat storage.recheck; exit 1; }
cat storage.recheck
grep -q '^PROOF_OK .*strict=true' storage.recheck
if [ "$mode" = --record ]; then
    sed -E 's@prelude: .*/reflect.bproof@prelude: SCRATCH/reflect.bproof@' storage.log > clean.log
    mv clean.log storage.log
    cp storage.bproof storage.log storage.spec.lock storage.recheck "$here/evidence/"
fi
