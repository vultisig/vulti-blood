#!/bin/sh
# Mutate only the temporary Blood side. Keep upstream contracts fixed.
set -eu
here=$(cd "$(dirname "$0")/.." && pwd)
root=$(cd "$here/../.." && pwd)
d=$(cd "${1:?pass the final proof build directory}" && pwd)
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
export BLOOD_STD_STORE=0
ulimit -s 65520
cd "$out"
mkdir pkg
cp -R "$d/std" .
cp -R "$d/pkg/verify" pkg/
echo 'Workspace { members: ["std", "pkg/verify", "apps/vproof"] }' > workspace.blood
python3 "$here/ids/stage.py" "$root" "$out"
prove() {
    "$d/prover" prove --cic apps/vproof/specs --prelude "$d/tools/verify/kernel-lean/reflect.bproof" \
        --check-lock "$here/evidence/ids.spec.lock" --bproof "$1.bproof"
}
prove ids
"$here/check.sh" "$d/recheck" "$out" ids
body=apps/vproof/body.blood
sed 's/id \& 63/id \& 127/g' "$body" > mutant
mv mutant "$body"
if prove wrong > negative.log 2>&1; then
    echo "Unexpected acceptance of a seven-bit offset" >&2
    exit 1
fi
grep -F "OPEN vproof.offset " negative.log
grep -F "OPEN vproof.mask " negative.log
test ! -e wrong.bproof

# The upstream interval includes LAST. A strict upper bound must fail.
rm -r apps/vproof/specs apps/vproof/proofs
mkdir apps/vproof/specs
python3 "$here/extra.py" "$root" "$out"
mv apps/vproof/specs/no_room_spec.blood .
mv apps/vproof/specs/sealed_len_spec.blood .
sed 's/id <= LAST/id < LAST/' "$body" > mutant
mv mutant "$body"
if "$d/prover" prove --cic apps/vproof/specs --prelude "$d/tools/verify/kernel-lean/reflect.bproof" \
        --check-lock "$here/evidence/extra.spec.lock" --bproof excluded.bproof > endpoint.log 2>&1; then
    echo "Unexpected acceptance of the excluded endpoint" >&2
    exit 1
fi
grep -F 'OPEN vproof.is_cosigner ' endpoint.log || { cat endpoint.log; exit 1; }
test ! -e excluded.bproof
