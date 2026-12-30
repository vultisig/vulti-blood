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
bundle="$here/evidence/bulk_port.bproof"
if [ "$mode" != --replay ]; then
    mkdir pkg
    cp -R "$dir/std" .
    cp -R "$dir/pkg/verify" pkg/
    echo 'Workspace { members: ["std", "pkg/verify", "apps/vproof"] }' >workspace.blood
    python3 "$here/stage.py" "$root" "$scratch"
    flag=--check-lock
    lock="$here/evidence/bulk_port.spec.lock"
    if [ "$mode" = --record ]; then flag=--write-lock; lock=bulk_port.spec.lock; fi
    bundle=bulk_port.bproof
    "$dir/prover" prove --cic apps/vproof/specs --proofs apps/vproof/proofs --prelude "$dir/tools/verify/kernel-lean/reflect.bproof" \
        "$flag" "$lock" --bproof "$bundle" >bulk_port.log 2>&1 || { cat bulk_port.log; exit 1; }
    cat bulk_port.log
    grep -q '^BOUNDARY ok=true' bulk_port.log
    grep -Fq 'PROVED vproof.packed [pCIC total]: goals=6/6 paths=1 traps=0 safety=2 ' bulk_port.log
    [ "$(grep -c '^PROVED ' bulk_port.log)" -eq 1 ]
    if grep -Eq 'goals=0/|paths=0 |^OPEN |^FAIL |^ASSUMED ' bulk_port.log; then exit 1; fi
fi
set --
for target in packed.verified extract lane; do
    set -- "$@" --headline "Contracts.vproof.$target:Proofs.vproof.$target"
done
"$dir/recheck" --spec-prefix Specs --contract-prefix Contracts "$@" "$bundle" >bulk_port.recheck 2>&1 || { cat bulk_port.recheck; exit 1; }
cat bulk_port.recheck
grep -q '^PROOF_OK .*strict=true' bulk_port.recheck
if [ "$mode" = --record ]; then
    sed -E 's@prelude: .*/reflect.bproof@prelude: SCRATCH/reflect.bproof@' bulk_port.log > "$here/evidence/bulk_port.log"
    cp bulk_port.bproof bulk_port.spec.lock bulk_port.recheck "$here/evidence/"
else
    cmp bulk_port.recheck "$here/evidence/bulk_port.recheck"
fi
