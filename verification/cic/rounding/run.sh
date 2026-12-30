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
bundle="$here/evidence/rounding.bproof"
if [ "$mode" != --replay ]; then
    mkdir pkg
    cp -R "$dir/std" .
    cp -R "$dir/pkg/verify" pkg/
    echo 'Workspace { members: ["std", "pkg/verify", "apps/vproof"] }' >workspace.blood
    python3 "$here/stage.py" "$root" "$scratch"
    flag=--check-lock
    lock="$here/evidence/rounding.spec.lock"
    if [ "$mode" = --record ]; then flag=--write-lock; lock=rounding.spec.lock; fi
    bundle=rounding.bproof
    "$dir/prover" prove --cic apps/vproof/specs --proofs apps/vproof/proofs --prelude "$dir/tools/verify/kernel-lean/reflect.bproof" \
        "$flag" "$lock" --bproof "$bundle" >rounding.log 2>&1 || { cat rounding.log; exit 1; }
    cat rounding.log
    grep -q '^BOUNDARY ok=true' rounding.log
    grep -q '^MODULAR_CLOSURE ok .*all proved in this run' rounding.log
    [ "$(grep -c '^PROVED ' rounding.log)" -eq 6 ]
    if grep -Eq 'goals=0/|paths=0 |^OPEN |^FAIL |^ASSUMED ' rounding.log; then exit 1; fi
fi
set --
for target in power_high power_low rounded mask high low; do
    set -- "$@" --headline "Contracts.vproof.$target.verified:Proofs.vproof.$target.verified"
done
"$dir/recheck" --spec-prefix Specs --contract-prefix Contracts "$@" "$bundle" >rounding.recheck 2>&1 || { cat rounding.recheck; exit 1; }
cat rounding.recheck
grep -q '^PROOF_OK .*strict=true' rounding.recheck
if [ "$mode" = --record ]; then
    sed -E 's@prelude: .*/reflect.bproof@prelude: SCRATCH/reflect.bproof@' rounding.log > "$here/evidence/rounding.log"
    cp rounding.bproof rounding.spec.lock rounding.recheck "$here/evidence/"
else
    cmp rounding.recheck "$here/evidence/rounding.recheck"
fi
