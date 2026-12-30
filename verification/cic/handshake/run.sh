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
cert="$here/handshake.bproof"
case ${3:-prove} in
    prove)
        mkdir -p pkg apps/vproof/specs apps/vproof/proofs
        cp -R "$d/std" .
        cp -R "$d/pkg/verify" pkg/
        cp "$here/package.blood" apps/vproof/
        cp "$here/handshake_spec.blood" apps/vproof/specs/
        cp "$here/handshake.proof" apps/vproof/proofs/
        echo 'Workspace { members: ["std", "pkg/verify", "apps/vproof"] }' >workspace.blood
        python3 "$here/stage.py" "$root" "$out"
        cert="$out/handshake.bproof"
        "$d/prover" prove --cic apps/vproof/specs --proofs apps/vproof/proofs \
            --prelude "$d/tools/verify/kernel-lean/reflect.bproof" \
            --check-lock "$here/handshake.spec.lock" --bproof "$cert" >handshake.log || { cat handshake.log; exit 1; }
        cat handshake.log
        grep -q '^BOUNDARY ok=true headlines=160 ' handshake.log
        grep -q '^VC_LOCK root=4e95c4d29b493d2aaaadfe0a8dd352e903a6e0737b9bbbf92e9dbebee17b29cc receipts=142 theorems=8 ' handshake.log
        test "$(grep -c '^PROVED ' handshake.log)" = 18
        if grep -Eq '^(OPEN|FAIL|ASSUMED) |goals=0/|paths=0 ' handshake.log; then exit 1; fi
        ;;
    --replay) ;;
    *) echo 'Expected prove or --replay' >&2; exit 2 ;;
esac
set -- --spec-prefix Specs --contract-prefix Contracts
for name in client_level reading_level expects server_expects server_dispatch_parity \
            iroh_pin server_finished client_finished quic_connect quic_slot quic_release \
            tls_peer tls_verdict tailcat_hello tailcat_welcome go_hello old_tls_peer rust_pin
do
    set -- "$@" --headline "Contracts.vproof.$name.verified:Proofs.vproof.$name.verified"
done
for name in quic_slot.empty quic_slot.consumed quic_connect.blocked tls_verdict.closed \
            tls_verdict.rejection tailcat_hello.parity tls_peer.parity iroh_pin.parity
do
    set -- "$@" --headline "Contracts.vproof.$name:Proofs.vproof.$name"
done
"$d/recheck" "$@" "$cert" >recheck.log || { cat recheck.log; exit 1; }
cat recheck.log
grep -q '^PROOF_OK format=bproof.v1 strict=true .* spec_lock=aba28e8cc9c2f0e792bc0a6f381255d6367adefdff3686df626ef149c41dc3b9$' recheck.log
