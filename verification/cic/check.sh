#!/bin/sh
# Recheck each theorem by name. Fail if any expected contract is missing.
set -eu
checker=$1
dir=$2
suite=$3
case "$suite" in
    widecodec) names="vproof.compress vproof.decompress" ;;
    ids)
        set -- --spec-prefix Specs --contract-prefix Contracts
        for name in admit.verified mask.verified offset.verified present.verified word.verified present.sticky present.duplicate present.reserved offset.unique present.fresh admit.complete; do
            set -- "$@" --headline "Contracts.vproof.${name}:Proofs.vproof.${name}"
        done
        "$checker" "$@" "$dir/$suite.bproof"
        exit ;;
    threshold)
        set -- --spec-prefix Specs --contract-prefix Contracts
        for name in sufficient.verified valid_partial.verified advance.verified advance.backward advance.required advance.quorum; do
            set -- "$@" --headline "Contracts.vproof.$name:Proofs.vproof.$name"
        done
        "$checker" "$@" "$dir/$suite.bproof"
        exit ;;
    isolation)
        "$checker" --spec-prefix Specs --contract-prefix Contracts \
            --headline Contracts.vproof.protected_step.verified:Proofs.vproof.protected_step.verified \
            --headline Contracts.vproof.protected_step.preserved:Proofs.vproof.protected_step.preserved "$dir/$suite.bproof"
        exit ;;
    concurrent)
        "$checker" --spec-prefix Specs --contract-prefix Contracts \
            --headline Contracts.vproof.may_run.verified:Proofs.vproof.may_run.verified \
            --headline Contracts.vproof.occupancy.verified:Proofs.vproof.occupancy.verified \
            --headline Contracts.vproof.occupancy.held:Proofs.vproof.occupancy.held \
            --headline Contracts.vproof.occupancy.exclusive:Proofs.vproof.occupancy.exclusive "$dir/$suite.bproof"
        exit ;;
    host_byte|token_byte) names="vproof.$suite" ;;
    mirror) names="vproof.displayed vproof.counted vproof.emitted vproof.copyable vproof.consistent" ;;
    framing) names="vproof.open_size vproof.seal_size" ;;
    pairtext) names="vproof.is_white_space" ;;
    decode) names="vproof.decompress" ;;
    access) names="vproof.Packed.is_at_end vproof.padded_room vproof.may_hold" ;;
    time) names="std.u64.checked_add std.u64.saturating_add vproof.later vproof.after vproof.wireguard_after" ;;
    tls) names="tls.RecordKind.from_code tls.sealed_len" ;;
    vulti) names="vproof.due vproof.is_key_id vproof.since vproof.aes_schedule_len" ;;
    sealed_len|no_room) names="vproof.$suite" ;;
    extra) names="vproof.is_cosigner vproof.third" ;;
    der) names="tls.DerReader.new tls.DerReader.done tls.DerReader.peek tls.DerReader.finish tls.DerReader.over tls.der_item_shape_ok tls.der_item_in tls.der_bool tls.der_null tls.DerReader.enter tls.der_context tls.der_universal_ok" ;;
    *) exit 2 ;;
esac
set --
for sym in $names; do
    set -- "$@" --headline "Contracts.$sym.verified:Proofs.$sym.verified"
done
"$checker" --spec-prefix Specs --contract-prefix Contracts "$@" "$dir/$suite.bproof"
