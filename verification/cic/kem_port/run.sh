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
bundle="$here/evidence/kem_port.bproof"
if [ "$mode" != --replay ]; then
    mkdir pkg
    cp -R "$dir/std" .
    cp -R "$dir/pkg/verify" pkg/
    echo 'Workspace { members: ["std", "pkg/verify", "apps/vproof"] }' >workspace.blood
    python3 "$here/stage.py" "$root" "$scratch"
    flag=--check-lock
    lock="$here/evidence/kem_port.spec.lock"
    if [ "$mode" = --record ]; then flag=--write-lock; lock=kem_port.spec.lock; fi
    bundle=kem_port.bproof
    "$dir/prover" prove --cic apps/vproof/specs --proofs apps/vproof/proofs --prelude "$dir/tools/verify/kernel-lean/reflect.bproof" \
        "$flag" "$lock" --bproof "$bundle" >kem_port.log 2>&1 || { cat kem_port.log; exit 1; }
    cat kem_port.log
    grep -q '^BOUNDARY ok=true' kem_port.log
    grep -q "^MODULAR_CLOSURE ok .*all proved in this run" kem_port.log
    [ "$(grep -c '^PROVED ' kem_port.log)" -eq 5 ]
    if grep -Eq 'goals=0/|paths=0 |^OPEN |^FAIL |^ASSUMED ' kem_port.log; then exit 1; fi
fi
set --
for target in unpack valid pack4 unpack4 representative_delta; do
    set -- "$@" --headline "Contracts.vproof.$target.verified:Proofs.vproof.$target.verified"
done
"$dir/recheck" --spec-prefix Specs --contract-prefix Contracts "$@" "$bundle" >kem_port.recheck 2>&1 || { cat kem_port.recheck; exit 1; }
cat kem_port.recheck
grep -q '^PROOF_OK .*strict=true' kem_port.recheck
if [ "$mode" = --record ]; then
    sed -E 's@prelude: .*/reflect.bproof@prelude: SCRATCH/reflect.bproof@' kem_port.log > "$here/evidence/kem_port.log"
    cp kem_port.bproof kem_port.spec.lock kem_port.recheck "$here/evidence/"
else
    cmp kem_port.recheck "$here/evidence/kem_port.recheck"
fi
