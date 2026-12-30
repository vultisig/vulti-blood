#!/bin/sh
set -eu
here=$(cd "$(dirname "$0")" && pwd)
d=$(cd "$1" && pwd)
root=$(cd "$2" && pwd)
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
export BLOOD_STD_STORE=0
ulimit -s 65520
cd "$out"
cert="$here/quic_wire.bproof"
case ${3:-prove} in
    prove)
        mkdir -p pkg apps/vproof/specs apps/vproof/proofs
        cp -R "$d/std" .
        cp -R "$d/pkg/verify" pkg/
        cp "$here/package.blood" apps/vproof/
        cp "$here/wire_spec.blood" apps/vproof/specs/
        cp "$here/wire.proof" apps/vproof/proofs/
        echo 'Workspace { members: ["std", "pkg/verify", "apps/vproof"] }' >workspace.blood
        python3 "$here/stage.py" "$root" "$out"
        cert="$out/quic_wire.bproof"
        "$d/prover" prove --cic apps/vproof/specs --proofs apps/vproof/proofs \
            --prelude "$d/tools/verify/kernel-lean/reflect.bproof" \
            --check-lock "$here/quic_wire.spec.lock" --bproof "$cert" >quic_wire.log || { cat quic_wire.log; exit 1; }
        cat quic_wire.log
        grep -q '^BOUNDARY ok=true headlines=187 ' quic_wire.log
        grep -q '^VC_LOCK root=b0127c985dc9c52ef337e645fb7ae2a9d808a5a6fde9114955b39878cbb95505 receipts=183 theorems=0 ' quic_wire.log
        test "$(grep -c '^PROVED ' quic_wire.log)" = 4
        if grep -Eq '^(OPEN|FAIL|ASSUMED) |goals=0/|paths=0 ' quic_wire.log; then exit 1; fi
        ;;
    --replay) ;;
    *) echo 'Expected prove or --replay' >&2; exit 2 ;;
esac
set -- --spec-prefix Specs --contract-prefix Contracts
for name in decode_packet_number.verified take_chunk.verified check_reserved_bits.verified roundtrip.verified

do
    set -- "$@" --headline "Contracts.vproof.$name:Proofs.vproof.$name"
done
"$d/recheck" "$@" "$cert" >recheck.log || { cat recheck.log; exit 1; }
cat recheck.log
grep -q '^PROOF_OK format=bproof.v1 strict=true .* spec_lock=a1d57656ed1d4716dd34db2f3ad5e2d1bd075716f9cffbaa8621cbfe39012829$' recheck.log
