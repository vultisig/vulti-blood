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
bundle="$here/evidence/kem_key.bproof"
if [ "$mode" != --replay ]; then
    mkdir pkg
    cp -R "$dir/std" .
    cp -R "$dir/pkg/verify" pkg/
    echo 'Workspace { members: ["std", "pkg/verify", "apps/vproof"] }' >workspace.blood
    python3 "$here/stage.py" "$root" "$scratch"
    flag=--check-lock
    lock="$here/evidence/kem_key.spec.lock"
    if [ "$mode" = --record ]; then flag=--write-lock; lock=kem_key.spec.lock; fi
    bundle=kem_key.bproof
    "$dir/prover" prove --cic apps/vproof/specs --proofs apps/vproof/proofs --prelude "$dir/tools/verify/kernel-lean/reflect.bproof" \
        "$flag" "$lock" --bproof "$bundle" >kem_key.log 2>&1 || { cat kem_key.log; exit 1; }
    cat kem_key.log
    grep -q '^BOUNDARY ok=true' kem_key.log
    [ "$(grep -c '^PROVED ' kem_key.log)" -eq 2 ]
    if grep -Eq 'goals=0/|paths=0 |^OPEN |^FAIL |^ASSUMED ' kem_key.log; then exit 1; fi
fi
set --
for target in length.verified position.verified repack injective unpack_bounds pack_bounds decode_wire encode_wire pair bytes prefix mlkem768 reduced_bound admission; do
    set -- "$@" --headline "Contracts.vproof.$target:Proofs.vproof.$target"
done
"$dir/recheck" --spec-prefix Specs --contract-prefix Contracts "$@" "$bundle" >kem_key.recheck 2>&1 || { cat kem_key.recheck; exit 1; }
cat kem_key.recheck
grep -q '^PROOF_OK .*strict=true' kem_key.recheck
if [ "$mode" = --record ]; then
    sed -E 's@prelude: .*/reflect.bproof@prelude: SCRATCH/reflect.bproof@' kem_key.log > "$here/evidence/kem_key.log"
    cp kem_key.bproof kem_key.spec.lock kem_key.recheck "$here/evidence/"
else
    cmp kem_key.recheck "$here/evidence/kem_key.recheck"
fi
