#!/bin/sh
# Supply the built proof branch root (prover + recheck) and the Vulti checkout.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
d=$(cd "$1" && pwd)
root=$(cd "$2" && pwd)
mode=${3:-prove}
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
export BLOOD_STD_STORE=0
ulimit -s 65520
cd "$out"
if [ "$mode" = prove ]; then
    mkdir -p pkg apps/vproof
    cp -R "$d/std" .
    cp -R "$d/pkg/verify" pkg/
    cp "$here/package.blood" apps/vproof/
    mkdir apps/vproof/proofs
    cp "$here/timer.proof" apps/vproof/proofs/
    echo 'Workspace { members: ["std", "pkg/verify", "apps/vproof"] }' >workspace.blood
elif [ "$mode" != --replay ]; then
    echo "Unknown mode" >&2
    exit 2
fi

run_group() {
    group=$1
    shift
    cert="$here/$group.bproof"
    if [ "$mode" = prove ]; then
        if [ -d apps/vproof/specs ]; then mv apps/vproof/specs "$group.previous"; fi
        python3 "$here/stage.py" "$root" "$out" "$@"
        cert="$out/$group.bproof"
        "$d/prover" prove --cic apps/vproof/specs --prelude "$d/tools/verify/kernel-lean/reflect.bproof" \
            --check-lock "$here/$group.spec.lock" --bproof "$cert" > "$group.log" || { cat "$group.log"; exit 1; }
        cat "$group.log"
        grep -q 'BOUNDARY ok=true' "$group.log"
        if grep -Eq 'goals=0/|paths=0 |^OPEN |^FAIL ' "$group.log"; then exit 1; fi
        test "$(grep -c '^PROVED ' "$group.log")" -eq "$#"
    fi
    for sym do
        shift
        set -- "$@" --headline "Contracts.vproof.$sym.verified:Proofs.vproof.$sym.verified"
    done
    "$d/recheck" --spec-prefix Specs --contract-prefix Contracts "$@" "$cert"
}

run_group network app_kind varint_len is_due min_window initial_window message_frame_limit is_worth_raising \
    digit is_word lower made max_body_len body_of left binders_len check_range check_data_end may_carry smaller_size relay_limit
