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
cert="$here/tls_wire.bproof"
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
        cert="$out/tls_wire.bproof"
        "$d/prover" prove --cic apps/vproof/specs --proofs apps/vproof/proofs \
            --prelude "$d/tools/verify/kernel-lean/reflect.bproof" \
            --check-lock "$here/tls_wire.spec.lock" --bproof "$cert" >tls_wire.log || { cat tls_wire.log; exit 1; }
        cat tls_wire.log
        grep -q '^BOUNDARY ok=true headlines=130 ' tls_wire.log
        grep -q '^VC_LOCK root=c3a57885226309336468bc37e0fa0b519a6b667365518946884f34705fff8559 receipts=114 theorems=0 ' tls_wire.log
        test "$(grep -c '^PROVED ' tls_wire.log)" = 16
        if grep -Eq '^(OPEN|FAIL|ASSUMED) |goals=0/|paths=0 ' tls_wire.log; then exit 1; fi
        ;;
    --replay) ;;
    *) echo 'Expected prove or --replay' >&2; exit 2 ;;
esac
set -- --spec-prefix Specs --contract-prefix Contracts
for name in vproof.hs_alert_code.verified vproof.hs_u8.verified vproof.RecordKind.from_code.verified vproof.HashAlg.len.verified vproof.hs_done.verified vproof.hs_finished_size.verified vproof.record_frame.verified vproof.hs_alert_level.verified std.bytes.load_u16_le.verified std.bytes.load_u16_be.verified std.bytes.load_u24_be.verified vproof.be16.verified vproof.handshake_ready.verified vproof.hs_take.verified vproof.be24.verified vproof.hs_u16.verified

do
    set -- "$@" --headline "Contracts.$name:Proofs.$name"
done
"$d/recheck" "$@" "$cert" >recheck.log || { cat recheck.log; exit 1; }
cat recheck.log
grep -q '^PROOF_OK format=bproof.v1 strict=true .* spec_lock=b5a82e40f293c6fe0e5a385654b3cbebd26b5051e34e802abac763e388cbb7b8$' recheck.log
