#!/bin/sh
# The watch's calls into the core, Blood against vulti-ffi, on Linux.
#
#   checks/watch/run.sh <checkout of vultisig/vulti at 3f6bfc16> [scale] [rounds]
#
# 1. calls.py: every call the watch's Swift makes is in the drop-in; three broken drop-ins are caught.
# 2. The Mac library's own cases for the parts that hold them (cosign, pairing, key, log), two seeds, both back ends.
# 3. talk: a phone and a second device on vulti-ffi, the watch on Blood, whole.
# 4. Each broken copy of mac/blood-ffi/broken/ whose function the watch calls: 2 or 3 must catch it; which, is said.
# Needs: `cargo build --release --locked` in mac/differential with CARGO_TARGET_DIR=<repo>/target/mac-cases. JOBS: 2.
# The library is that of the last commit (build.sh). STEP=calls|good|broken runs one part alone.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../.." && pwd); ffi=$root/mac/blood-ffi
app=$(cd "$1" && pwd); scale=${2:-1} rounds=${3:-60} step=${STEP:-all}
t=$root/target/watch-check gen=$root/target/mac-cases/release/vb-mac-cases talk=$root/target/watch-talk/release/watch-talk
parts="cosign pairing key log" bad=0; mkdir -p "$t"
want() { [ "$step" = all ] || [ "$step" = "$1" ]; }
core() {   # core <folder> <build arguments ...>
    d=$1; shift; mkdir -p "$d"
    for w in "$ffi"/for-tests/*/; do [ ! -d "$w" ] || set -- "$@" --with "$w"; done
    "$ffi/build.sh" "$@" -o "$d" > "$d/log" 2>&1 || { echo "BUILD FAILED $d"; tail -5 "$d/log"; return 1; }
    cc -O2 -I"$d" "$ffi/test.c" "$d/libvulti_blood.a" -o "$d/test" -lm -lpthread -ldl
    cc -O2 -shared -fPIC -I"$d" "$root/mac/differential/speed/shim.c" -Wl,-u,vulti_blood_thread_enter -Wl,-u,vulti_blood_last_trap_code \
        "$d/libvulti_blood.a" -o "$d/libwatch_core.so" -lm -lpthread -ldl
}

if want calls; then
    echo "== calls"; python3 "$here/calls.py" "$app" || bad=1
    f=$root/mac/swift/DropIn/vulti_ffi.swift n=0
    for e in 's/^public func splitQr(/public func splitQR(/' 's/^public typealias OfferInfo = .*//' '/^public func readOffer(/,/^}/s/^    .*/    missing("readOffer")/'; do
        sed "$e" "$f" > "$t/broken.swift"; ! cmp -s "$f" "$t/broken.swift" || { echo "MISSED an edit that changes nothing: $e"; bad=1; }
        if python3 "$here/calls.py" "$app" --drop-in "$t/broken.swift" > "$t/said"; then echo "MISSED $e"; bad=1; else n=$((n + 1)); echo "caught $(cat "$t/said" | sed 's/.*types; //')"; fi
    done; echo "$n of 3 broken drop-ins caught"
fi

if want good; then
    core "$t/own" & core "$t/clang" --clang & wait
    WATCH_LIB="$t/own" CARGO_TARGET_DIR="$root/target/watch-talk" cargo build --release --locked --offline --manifest-path "$here/talk/Cargo.toml" > "$t/cargo.log" 2>&1 || { tail -30 "$t/cargo.log"; exit 1; }
    for p in $parts; do for s in 1 2; do
        ("$gen" "$s" "$scale" "$p" > "$t/$p$s.cases"; for d in own clang; do "$t/$d/test" < "$t/$p$s.cases" > "$t/$d/$p$s" 2>&1 || echo FAILED >> "$t/$d/$p$s"; done; rm -f "$t/$p$s.cases") &
    done; wait; done
    calls="split_qr read_offer cosigner_first_id cosigner_last_id cosign_unlock enroll_cosigner open_enroll_part_begin open_enroll_part_finish
        new_pq_identity_seed own_identity pack_summary pack_delta unpack_sync key_share_from_bytes key_share_to_bytes key_share_device_id
        key_share_epoch key_share_vault_public_key session_responder_new_begin session_responder_new_sign session_responder_new_end
        session_responder_response session_responder_complete secure_session_peer_identity secure_session_seal secure_session_open object_end"
    for d in own clang; do
        echo "== the library's cases, $d: $(tail -1 "$t/$d/log")"
        echo "function                         cases      none too small   damaged   TRAPPED     WRONG   (the watch's, both seeds)"
        for c in $calls; do cat $(for p in $parts; do echo "$t/$d/${p}1" "$t/$d/${p}2"; done) | awk -v f="$c" '$1 == f && NF == 7 { for (i = 2; i < 8; i++) s[i] += $i } END { printf "%-28s %9d %9d %9d %9d %9d %9d\n", f, s[2], s[3], s[4], s[5], s[6], s[7]; exit !(s[2] > 0 && s[6] + s[7] == 0) }' || bad=1; done
        for p in $parts; do for s in 1 2; do echo "$p, seed $s, every call of the part: $(grep ' cases, ' "$t/$d/$p$s")"; ! grep -q FAILED "$t/$d/$p$s" || bad=1; done; done
        echo "== talk, $d"; LD_LIBRARY_PATH="$t/$d" "$talk" talk "$rounds" kinds || bad=1
    done
fi

if want broken; then
    echo "== broken copies"
    for p in $parts; do "$gen" 7 1 "$p" > "$t/$p.cases"; done
    n=0; rm -f "$t"/broken*/said
    # Functions the watch calls.
    mine='split_qr|read_offer|cosigner_(first|last)_id|cosign_unlock|enroll_cosigner|open_enroll_part_(begin|finish)|new_pq_identity_seed|own_identity|pack_(summary|delta)|unpack_sync|key_share_(from_bytes|to_bytes|device_id|epoch|vault_public_key)|session_responder_.*|secure_session_.*|object_end'
    for p in $parts; do grep -vE '^#|^$' "$ffi/broken/$p.txt" | grep -E "^($mine)\|" | sed "s/^/$p|/"; done > "$t/list"
    while IFS='|' read -r p fn file edit; do
        n=$((n + 1)); d=$t/broken$n
        (core "$d" --edit "$edit" "$file" > "$d.log" 2>&1 && {
            "$d/test" < "$t/$p.cases" > "$d/out" 2>&1 || true
            w=$(awk -v f="$fn" '$1 == f && NF == 7 { print $6 + $7 }' "$d/out")
            x=$(LD_LIBRARY_PATH="$d" timeout 60 "$talk" talk 6 2>/dev/null | sed -n 's/^blood: .* \([0-9]*\) wrong$/\1/p') || true
            if [ "${w:-0}" -gt 0 ]; then echo "caught  $fn: $w cases wrong; talk: ${x:-stopped}"; else echo "MISSED  $fn  $file; talk: ${x:-stopped}"; fi
        } || echo "NOT BUILT $fn"; rm -rf "${d:?}/src" "${d:?}/ports" "${d:?}/libvulti_blood.a") > "$d.said" 2>&1 &
        [ $((n % ${JOBS:-2})) -ne 0 ] || wait
    done < "$t/list"; wait
    for i in $(seq 1 $n); do cat "$t/broken$i.said"; done | tee "$t/broken.said"
    caught=$(grep -c '^caught' "$t/broken.said" || true); echo "$caught of $n caught"; [ "$caught" = "$n" ] || bad=1
    rm -f "$t"/*.cases
fi
[ $bad = 0 ] && echo "as expected" || { echo "NOT as expected"; exit 1; }
