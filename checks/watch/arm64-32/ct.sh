#!/bin/sh
# Constant time on the arm64_32 code: checks/wear/ct's look (a qemu plugin; calls that differ only in their secrets have to do the same), at the watch's program.
#
#   checks/watch/arm64-32/ct.sh <folder of run.sh> <qemu-aarch64 of 8.2 with plugins> <qemu-plugin.h's folder>
#
# What differs has to be in checks/wear/ct/accepted.txt, which was read for arm64-v8a. Not seen: heap addresses, time itself, what these cases do not reach.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../../.." && pwd); wear=$root/checks/wear/ct w=$(cd "$1" && pwd) qemu=$2 inc=$3; o=$w/ct; mkdir -p "$o"; rm -f "$o/bad"
gcc -O2 -shared -fPIC -I"$inc" $(pkg-config --cflags glib-2.0) "$wear/plugin.c" -o "$o/plugin.so"
python3 "$wear/ct.py" driver "$root/mac/blood-ffi/test.c" "$o/driver.c"
# The image looked at is the watch's program, not this host's; and of the stack what lies below the call.
end=$(sort "$w/names" | awk '$1 < "30000000" { e = $1 } END { print e }')
sed -i "s/__executable_start, _end, &here_)/(void *)0x4000L, (void *)(0x$end + 0x10000L), (char *)\&here_ - 65536)/" "$o/driver.c"; grep -q '(void \*)0x4000L' "$o/driver.c" || { echo "ct: driver.c has changed" >&2; exit 2; }
aarch64-linux-gnu-gcc -O2 -static -no-pie -w -Wl,-Ttext-segment=0x60000000 -I"$w/h" "$o/driver.c" "$here/loader.c" -o "$o/driver" -lm -lpthread
# The jumps into Apple's library stand after the last function, without a name in the list: each gets its own. Those of the allocator's calls get the one that accepted.txt has.
llvm-objdump-18 --macho --indirect-symbols "$w/program" | awk '/__stubs/ { on = 1; next } /^Indirect/ { on = 0 } on && $1 ~ /^0x/ { n = $3; sub(/^_/, "", n); print substr($1, 3), "t", (n ~ /^(malloc|calloc|realloc|free|posix_memalign|mmap|munmap)$/ ? "qfnthunk_" : "jump_to_") n }' > "$o/jumps"; [ -s "$o/jumps" ]
printf '#!/bin/sh\n{ cat "%s/jumps"; echo 00004000 T __executable_start; sed "s/ _/ t /" "%s/names"; } | sort\n' "$o" "$w" > "$o/nm"; chmod +x "$o/nm"
# A jump runs another number of times only if what calls it does: a caller that nobody accepted stands in the report itself.
{ cat "$wear/accepted.txt"; echo 'jump_to_(memcpy|memmove|memset|bzero|memcmp)   its callers, each of which has to be on this list'; } > "$o/accepted.txt"
one() {    # PART FUNCTION ...
    p=$1; shift; "$root/target/mac-cases/release/vb-mac-cases" 1 1 "$p" > "$o/$p.all"; python3 -I "$wear/pick.py" "$o/$p.all" 40 "$o/$p.in" "$@" > /dev/null; rm "$o/$p.all"
    W32="$w" CT_OUT="$o/$p.report" "$qemu" -plugin "$o/plugin.so" "$o/driver" < "$o/$p.in" > "$o/$p.log" 2>&1 || { tail -4 "$o/$p.log"; echo x >> "$o/bad"; }
    grep ' cases, ' "$o/$p.log"
    grep -E '^op' "$o/$p.log" | while read -r _ k n; do
        case " $* " in *" $n "*) ;; *) continue ;; esac
        [ "$n" != cosign_unlock ] || continue
        # The two exceptions are checks/wear/ct/run.sh's, with their reasons.
        if [ "$n" = open_enroll_part_finish ]; then printf '%s, known to try once or twice: ' "$n"; CT_TWO=1 CT_KIND=$k python3 -I "$wear/ct.py" read x "$o/$p.report" "$o/nm" > "$o/said" || echo x >> "$o/bad"; head -1 "$o/said"; continue; fi
        printf '%s: ' "$n"; CT_KIND=$k python3 -I "$wear/ct.py" read x "$o/$p.report" "$o/nm" "$o/accepted.txt" > "$o/said" && head -1 "$o/said" || { grep -E '^[0-9?]' "$o/said"; echo x >> "$o/bad"; }
    done
    [ "$p" != cosign ] || { printf 'cosign_unlock, one challenge for every share: '; CT_KIND=511 python3 -I "$wear/ct.py" read x "$o/$p.report" "$o/nm" /dev/null || echo x >> "$o/bad"; }
}
one cosign open_enroll_part_begin enroll_cosigner cosign_unlock open_enroll_part_finish
one key key_share_from_bytes key_share_to_bytes key_share_device_id key_share_epoch key_share_vault_public_key
one pairing session_responder_new_begin session_responder_new_sign session_responder_new_end session_responder_response session_responder_complete secure_session_seal secure_session_open secure_session_peer_identity
[ ! -e "$o/bad" ] && echo "nothing unexplained" || { echo "UNEXPLAINED"; exit 1; }
