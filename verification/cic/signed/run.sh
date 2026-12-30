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
bundle="$here/evidence/signed.bproof"
if [ "$mode" != --replay ]; then
    mkdir pkg
    cp -R "$dir/std" .
    cp -R "$dir/pkg/verify" pkg/
    echo 'Workspace { members: ["std", "pkg/verify", "apps/vproof"] }' >workspace.blood
    python3 "$here/stage.py" "$root" "$scratch"
    flag=--check-lock
    lock="$here/evidence/signed.spec.lock"
    if [ "$mode" = --record ]; then flag=--write-lock; lock=signed.spec.lock; fi
    bundle=signed.bproof
    "$dir/prover" prove --cic apps/vproof/specs --prelude "$dir/tools/verify/kernel-lean/reflect.bproof" \
        "$flag" "$lock" --bproof "$bundle" >signed.log 2>&1 || { cat signed.log; exit 1; }
    cat signed.log
    grep -q '^BOUNDARY ok=true' signed.log
    grep -q '^MODULAR_CLOSURE ok .*all proved in this run' signed.log
    [ "$(grep -c '^PROVED ' signed.log)" -eq 3 ]
    if grep -Eq 'goals=0/|paths=0 |^OPEN |^FAIL |^ASSUMED ' signed.log; then exit 1; fi
fi
set --
for target in power2round rust_power delta; do
    set -- "$@" --headline "Contracts.vproof.$target.verified:Proofs.vproof.$target.verified"
done
"$dir/recheck" --spec-prefix Specs --contract-prefix Contracts "$@" "$bundle" >signed.recheck 2>&1 || { cat signed.recheck; exit 1; }
cat signed.recheck
grep -q '^PROOF_OK .*strict=true' signed.recheck
if [ "$mode" = --record ]; then
    sed -E 's@prelude: .*/reflect.bproof@prelude: SCRATCH/reflect.bproof@' signed.log > "$here/evidence/signed.log"
    cp signed.bproof signed.spec.lock signed.recheck "$here/evidence/"
else
    cmp signed.recheck "$here/evidence/signed.recheck"
fi
