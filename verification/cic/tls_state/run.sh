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
if [ "$mode" != --replay ]; then
    mkdir pkg
    cp -R "$dir/std" .
    cp -R "$dir/pkg/verify" pkg/
    echo 'Workspace { members: ["std", "pkg/verify", "apps/vproof"] }' >workspace.blood
fi
name=tls_state
prefix=$here/evidence/$name
cert=$prefix.bproof
if [ "$mode" != --replay ]; then
    python3 -B "$here/stage.py" "$root" "$scratch"
    flag=--check-lock
    lock=$prefix.spec.lock
    if [ "$mode" = --record ]; then flag=--write-lock; lock=$name.spec.lock; fi
    cert=$name.bproof
    "$dir/prover" prove --cic apps/vproof/specs --proofs apps/vproof/proofs \
        --prelude "$dir/tools/verify/kernel-lean/reflect.bproof" "$flag" "$lock" --bproof "$cert" \
        >"$name.log" 2>&1 || { cat "$name.log"; exit 1; }
    cat "$name.log"
    grep -q '^BOUNDARY ok=true headlines=69 ' "$name.log"
    grep -Fq 'MODULAR_CLOSURE ok (2 callee edge(s), all proved in this run)' "$name.log"
    grep -Fq 'VC_LOCK root=6a20838ba1029516ba5c51a633d38a44a415bba40e7a20e04a22d79804ac2c45 receipts=60 theorems=6 ' "$name.log"
    [ "$(grep -c '^PROVED ' "$name.log")" -eq 9 ]
    if grep -Eq 'goals=0/|paths=0 |^OPEN |^FAIL |^ASSUMED ' "$name.log"; then exit 1; fi
fi
set -- --spec-prefix Specs --contract-prefix Contracts
for target in hs_idle hs_once hs_phase hs_takes hs_verified hs_waiting split_verify joined_verify step; do
    set -- "$@" --headline "Contracts.vproof.$target.verified:Proofs.vproof.$target.verified"
done
for target in step.closed step.established step.monotone step.request_once step.no_unverified_peer step.no_unfinished_peer; do
    set -- "$@" --headline "Contracts.vproof.$target:Proofs.vproof.$target"
done
"$dir/recheck" "$@" "$cert" >"$name.recheck" 2>&1 || { cat "$name.recheck"; exit 1; }
cat "$name.recheck"
grep -q '^PROOF_OK .*strict=true' "$name.recheck"
if [ "$mode" = --record ]; then
    sed -E 's@prelude: .*/reflect.bproof@prelude: SCRATCH/reflect.bproof@' "$name.log" > "$prefix.log"
    cp "$name.bproof" "$name.spec.lock" "$name.recheck" "$here/evidence/"
else
    cmp "$name.recheck" "$prefix.recheck"
fi
