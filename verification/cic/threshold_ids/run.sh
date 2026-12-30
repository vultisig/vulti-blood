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
bundle="$here/evidence/threshold_ids.bproof"
if [ "$mode" != --replay ]; then
    mkdir pkg
    cp -R "$dir/std" .
    cp -R "$dir/pkg/verify" pkg/
    echo 'Workspace { members: ["std", "pkg/verify", "apps/vproof"] }' >workspace.blood
    python3 "$here/stage.py" "$root" "$scratch"
    flag=--check-lock
    lock="$here/evidence/threshold_ids.spec.lock"
    if [ "$mode" = --record ]; then flag=--write-lock; lock=threshold_ids.spec.lock; fi
    bundle=threshold_ids.bproof
    "$dir/prover" prove --cic apps/vproof/specs --proofs apps/vproof/proofs --prelude "$dir/tools/verify/kernel-lean/reflect.bproof" \
        "$flag" "$lock" --bproof "$bundle" >threshold_ids.log 2>&1 || { cat threshold_ids.log; exit 1; }
    cat threshold_ids.log
    grep -q '^BOUNDARY ok=true' threshold_ids.log
    [ "$(grep -c '^PROVED ' threshold_ids.log)" -eq 3 ]
    if grep -Eq 'goals=0/|paths=0 |^OPEN |^FAIL |^ASSUMED ' threshold_ids.log; then exit 1; fi
fi
set --
for target in enough.verified probe.verified take_id.verified onehot read_clear write insert free fresh equivalence index_mask initial; do
    set -- "$@" --headline "Contracts.vproof.$target:Proofs.vproof.$target"
done
"$dir/recheck" --spec-prefix Specs --contract-prefix Contracts "$@" "$bundle" >threshold_ids.recheck 2>&1 || { cat threshold_ids.recheck; exit 1; }
cat threshold_ids.recheck
grep -q '^PROOF_OK .*strict=true' threshold_ids.recheck
if [ "$mode" = --record ]; then
    sed -E 's@prelude: .*/reflect.bproof@prelude: SCRATCH/reflect.bproof@' threshold_ids.log > "$here/evidence/threshold_ids.log"
    cp threshold_ids.bproof threshold_ids.spec.lock threshold_ids.recheck "$here/evidence/"
else
    cmp threshold_ids.recheck "$here/evidence/threshold_ids.recheck"
fi
