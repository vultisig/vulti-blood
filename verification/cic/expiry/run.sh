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
bundle="$here/evidence/expiry.bproof"
if [ "$mode" != --replay ]; then
    mkdir -p pkg
    cp -R "$dir/std" .
    cp -R "$dir/pkg/verify" pkg/
    echo 'Workspace { members: ["std", "pkg/verify", "apps/vproof"] }' > workspace.blood
    python3 "$here/stage.py" "$root" "$PWD"
    flag=--check-lock
    lock="$here/evidence/expiry.spec.lock"
    if [ "$mode" = --record ]; then flag=--write-lock; lock=expiry.spec.lock; fi
    bundle=expiry.bproof
    "$dir/prover" prove --cic apps/vproof/specs --prelude "$dir/tools/verify/kernel-lean/reflect.bproof" \
        "$flag" "$lock" --bproof "$bundle" >expiry.log 2>&1 || { cat expiry.log; exit 1; }
    cat expiry.log
    grep -q '^BOUNDARY ok=true' expiry.log
    grep -Fq 'PROVED vproof.Model.looks_on [pCIC total]: goals=4/4 paths=2 traps=0 safety=2' expiry.log
fi
"$dir/recheck" --spec-prefix Specs --contract-prefix Contracts \
    --headline Contracts.vproof.Model.looks_on.verified:Proofs.vproof.Model.looks_on.verified \
    "$bundle" >expiry.recheck 2>&1 || { cat expiry.recheck; exit 1; }
cat expiry.recheck
grep -q '^PROOF_OK .*strict=true' expiry.recheck
if [ "$mode" = --record ]; then
    cp expiry.bproof expiry.log expiry.spec.lock expiry.recheck "$here/evidence/"
fi
