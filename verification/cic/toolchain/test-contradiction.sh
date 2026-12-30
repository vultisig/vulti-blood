#!/bin/sh
# Pass the temporary proof build printed by cic/run.sh after a full rebuild.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../../.." && pwd)
d=$(cd "${1:?pass the patched Blood build directory}" && pwd)
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
export BLOOD_STD_STORE=0
ulimit -s 65520
cd "$out"
mkdir pkg
cp -R "$d/std" .
cp -R "$d/pkg/verify" pkg/
echo 'Workspace { members: ["std", "pkg/verify", "apps/vproof"] }' > workspace.blood
python3 "$here/../isolation/stage.py" "$root" "$out"
prove() {
    "$d/prover" prove --cic apps/vproof/specs \
        --prelude "$d/tools/verify/kernel-lean/reflect.bproof" \
        --check-lock "$here/../evidence/isolation.spec.lock" --bproof "$1"
}
prove isolation.bproof
"$here/../check.sh" "$d/recheck" "$out" isolation
# The theorem is false for ordinary sessions. Require this exact rejection.
proof=apps/vproof/proofs/isolation.proof
sed 's/Bool.true/Bool.false/g' "$proof" > ordinary.proof
mv ordinary.proof "$proof"
if prove ordinary.bproof > negative.log 2>&1; then
    echo 'Unexpected ordinary-session proof' >&2
    exit 1
fi
grep -F 'open goal `vproof.protected_step.preserved.succ.inr.intro` (contradiction: no contradiction found)' negative.log
test ! -e ordinary.bproof
