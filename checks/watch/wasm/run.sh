#!/bin/sh
# The core for wasm32 over the cases that vulti-ffi answered: Blood's own part with 32-bit pointers, before an arm64_32 watch can run any of it.
#
#   checks/watch/wasm/run.sh <folder for the work> [part ...]        SEED=1 JOBS=4. BROKEN=1: the broken copies of the watch's calls instead.
#
# The library is the Mac's (mac/blood-ffi/build.sh), built once more for wasm32-unknown-unknown; what it wants from outside (getentropy, sin ...) cases.mjs gives.
# Needs node, wasm-ld, and the case program (run.sh one folder up). Not shown by it: anything of Apple's, threads, and code that is arm64's.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../../.." && pwd); gen=$root/target/mac-cases/release/vb-mac-cases; mkdir -p "$1"; w=$(cd "$1" && pwd); shift; bad=0
# Blood gives the linker no list of what the host supplies: a linker that leaves those names open.
mkdir -p "$w/bin"; real=$(command -v wasm-ld-18 || command -v wasm-ld)
case $real in "$w"/bin/*) echo "wasm: the linker is this script's own" >&2; exit 2 ;; esac
for n in wasm-ld wasm-ld-18; do printf '#!/bin/sh\nexec %s "$@" --allow-undefined\n' "$real" > "$w/bin/$n"; chmod +x "$w/bin/$n"; done
core() { # folder, build.sh's arguments
    d=$1; shift; rm -f "$d/core.wasm"; for x in "$root"/mac/blood-ffi/for-tests/*/; do set -- "$@" --with "$x"; done; "$root/mac/blood-ffi/build.sh" "$@" -o "$d" > "$d.log" 2>&1 || { tail -4 "$d.log"; return 1; }
    (cd "$d/src/vulti_mac" && PATH="$w/bin:$PATH" blood build vulti_mac --release --target wasm32-unknown-unknown --emit cdylib -o "$d/core.wasm") >> "$d.log" 2>&1 || { tail -4 "$d.log"; return 1; }
}
if [ -n "${BROKEN:-}" ]; then
    n=0 caught=0
    for p in cosign pairing key log; do
        "$gen" 7 1 "$p" > "$w/$p.cases"
        # One of each part and function, of those the watch calls.
        grep -vE '^#|^$' "$root/mac/blood-ffi/broken/$p.txt" | grep -E '^(cosign_unlock|enroll_cosigner|split_qr|session_responder_complete|secure_session_open|key_share_from_bytes|key_share_epoch|pack_delta|unpack_sync)\|' | sort -t'|' -k1,1 -u > "$w/$p.list"
        while IFS='|' read -r fn file edit; do n=$((n + 1)); rm -rf "${w:?}/broken"
            core "$w/broken" --edit "$edit" "$file" < /dev/null || { echo "NOT BUILT $fn"; continue; }
            if node "$here/cases.mjs" "$w/broken/core.wasm" "$w/broken/vb_mac.h" < "$w/$p.cases" > "$w/said"; then echo "MISSED  $fn"; else echo "caught  $fn: $(grep -E '^TRAPPED|THE CASES' "$w/said" || awk -v f="$fn" '$1 == f { print $6 + $7, "wrong" }' "$w/said")"; caught=$((caught + 1)); fi
        done < "$w/$p.list"; rm -f "$w/$p.cases"
    done; echo "$caught of $n caught"; [ "$caught" = "$n" ] || bad=1
else
    # One that lies here from before serves again only if it is of the sources and the compiler of now.
    { [ -s "$w/core/core.wasm" ] && "$root/mac/blood-ffi/build.sh" --is-fresh "$w/core"; } || core "$w/core"
    [ $# -gt 0 ] || set -- slice entries files items folders imports key codes ssh sessions emergency cosign pictures opening pairing slots passkeys quick sharing list hold log reconcile activity
    k=0; for p in "$@"; do k=$((k + 1))
        ("$gen" "${SEED:-1}" 1 "$p" 2> /dev/null | node "$here/cases.mjs" "$w/core/core.wasm" "$w/core/vb_mac.h" > "$w/$p.said" 2>&1 || echo FAILED >> "$w/$p.said") &
        [ $((k % ${JOBS:-4})) -ne 0 ] || wait
    done; wait
    for p in "$@"; do printf '%-12s %s\n' "$p" "$(grep -E ' cases, |^TRAPPED|^THE CASES|^no ' "$w/$p.said" | head -1)"; ! grep -q FAILED "$w/$p.said" || bad=1; done
fi
[ $bad = 0 ] && echo "as expected" || { echo "NOT as expected"; exit 1; }
