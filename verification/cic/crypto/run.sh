#!/bin/sh
# Usage: run.sh BLOOD_BUILD_ROOT VULTI_CHECKOUT [--replay]
set -eu
here=$(cd "$(dirname "$0")" && pwd)
d=$(cd "${1:?Blood build directory required}" && pwd)
root=$(cd "${2:?Vulti checkout required}" && pwd)
ulimit -s 65520
export BLOOD_STD_STORE=0
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
targets="bits_of capital check_hash ident is_control check_id Move.uses_new Purpose.from_u8 Purpose.to_u8"
recheck() {
    cert=$1
    set --
    for fn in $targets; do
        set -- "$@" --headline "Contracts.vproof.$fn.verified:Proofs.vproof.$fn.verified"
    done
    "$d/recheck" --spec-prefix Specs --contract-prefix Contracts "$@" "$cert"
}
if [ "${3:-}" = "--replay" ]; then
    recheck "$here/evidence/crypto.bproof"
    exit
fi
mkdir "$work/pkg"
cp -R "$d/std" "$work/"
cp -R "$d/pkg/verify" "$work/pkg/"
echo 'Workspace { members: ["std", "pkg/verify", "apps/vproof"] }' > "$work/workspace.blood"
python3 "$here/stage.py" "$root" "$work"
cd "$work"
"$d/prover" prove --cic apps/vproof/specs --prelude "$d/tools/verify/kernel-lean/reflect.bproof" \
    --check-lock "$here/evidence/crypto.spec.lock" --bproof crypto.bproof > crypto.log || { cat crypto.log; exit 1; }
cat crypto.log
grep -q '^BOUNDARY ok=true' crypto.log
for fn in $targets; do
    grep -F "PROVED vproof.$fn [pCIC total]" crypto.log | grep -Eq 'goals=[1-9][0-9]*/[1-9][0-9]* paths=[1-9][0-9]* traps=0 '
done
recheck crypto.bproof
