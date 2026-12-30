#!/bin/sh
# Built Blood proof branch root, Vulti checkout, and optionally --replay.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
d=$(cd "$1" && pwd)
root=$(cd "$2" && pwd)
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
export BLOOD_STD_STORE=0
ulimit -s 65520
cd "$out"
cert="$here/packet.bproof"
case ${3:-prove} in
    prove)
        mkdir -p pkg apps/vproof/specs
        cp -R "$d/std" .
        cp -R "$d/pkg/verify" pkg/
        cp "$here/package.blood" apps/vproof/
        cp "$here/packet_number_len_spec.blood" apps/vproof/specs/
        echo 'Workspace { members: ["std", "pkg/verify", "apps/vproof"] }' >workspace.blood
        python3 "$here/stage.py" "$root" "$out"
        cert="$out/packet.bproof"
        "$d/prover" prove --cic apps/vproof/specs/packet_number_len_spec.blood \
            --prelude "$d/tools/verify/kernel-lean/reflect.bproof" \
            --check-lock "$here/packet.spec.lock" --bproof "$cert" >packet.log || { cat packet.log; exit 1; }
        cat packet.log
        grep -q 'BOUNDARY ok=true' packet.log
        grep -Eq '^PROVED vproof\.packet_number_len .*goals=[1-9][0-9]*/[1-9][0-9]* paths=[1-9]' packet.log
        ;;
    --replay) ;;
    *) echo 'Expected prove or --replay' >&2; exit 2 ;;
esac
"$d/recheck" --spec-prefix Specs --contract-prefix Contracts \
    --headline Contracts.vproof.packet_number_len.verified:Proofs.vproof.packet_number_len.verified "$cert"
