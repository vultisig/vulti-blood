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
bundle="$here/evidence/share_port.bproof"
if [ "$mode" != --replay ]; then
    mkdir pkg
    cp -R "$dir/std" .
    cp -R "$dir/pkg/verify" pkg/
    echo 'Workspace { members: ["std", "pkg/verify", "apps/vproof"] }' >workspace.blood
    python3 "$here/stage.py" "$root" "$scratch"
    flag=--check-lock
    lock="$here/evidence/share_port.spec.lock"
    if [ "$mode" = --record ]; then flag=--write-lock; lock=share_port.spec.lock; fi
    bundle=share_port.bproof
    "$dir/prover" prove --cic apps/vproof/specs --proofs apps/vproof/proofs --prelude "$dir/tools/verify/kernel-lean/reflect.bproof" \
        "$flag" "$lock" --bproof "$bundle" >share_port.log 2>&1 || { cat share_port.log; exit 1; }
    cat share_port.log
    grep -q '^BOUNDARY ok=true' share_port.log
    grep -Fq 'PROVED vproof.at_factors [pCIC total]: goals=6/6 paths=2 traps=0 safety=4 ' share_port.log
    grep -Fq 'PROVED vproof.zero_factors [pCIC total]: goals=5/5 paths=2 traps=0 safety=3 ' share_port.log
    [ "$(grep -c '^PROVED ' share_port.log)" -eq 2 ]
    if grep -Eq 'goals=0/|paths=0 |^OPEN |^FAIL |^ASSUMED ' share_port.log; then exit 1; fi
fi
set --
for target in zero_factors.verified at_factors.verified zero_num zero_den zero_coefficient at_num at_den at_coefficient combine verification_share_at; do
    set -- "$@" --headline "Contracts.vproof.$target:Proofs.vproof.$target"
done
"$dir/recheck" --spec-prefix Specs --contract-prefix Contracts "$@" "$bundle" >share_port.recheck 2>&1 || { cat share_port.recheck; exit 1; }
cat share_port.recheck
grep -q '^PROOF_OK .*strict=true' share_port.recheck
if [ "$mode" = --record ]; then
    sed -E 's@prelude: .*/reflect.bproof@prelude: SCRATCH/reflect.bproof@' share_port.log > "$here/evidence/share_port.log"
    cp share_port.bproof share_port.spec.lock share_port.recheck "$here/evidence/"
else
    cmp share_port.recheck "$here/evidence/share_port.recheck"
fi
