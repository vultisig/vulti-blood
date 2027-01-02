#!/bin/sh
# run.sh CORE WORK [--edit 'sed script' file]     the constant-time look (plugin.c) at the watch's calls that hold a secret, arm64-v8a; ABI=armeabi-v7a for the 32-bit one.
#   CORE: a folder of mac/blood-ffi/build.sh --target android-arm64; with --edit a copy with a leak is built instead, in WORK/leak.
#   QEMU: qemu-aarch64 (or qemu-arm) of 8.2 with plugins, and its -L; PLUGIN: plugin.c built; CASES: mac/differential's program.
# Says how many calls were held against each other, and what of the core differed that accepted.txt does not explain: ends with 1 then.
# What it does not see: addresses on the heap; time itself; instructions that take longer for some numbers (none is known of arm64's multiply,
# and no division is reported here; 32-bit ARM's long multiply is not looked at); code that these cases do not reach.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../../.." && pwd); core=$1; mkdir -p "$2"; w=$(cd "$2" && pwd)
B=$(ls -d "$ANDROID_NDK_HOME"/toolchains/llvm/prebuilt/*/bin)
case ${ABI:-arm64-v8a} in arm64-v8a) target=android-arm64 cc=aarch64-linux-android33-clang ;; armeabi-v7a) target=android-armv7 cc=armv7a-linux-androideabi33-clang ;; *) echo "run: what is $ABI?" >&2; exit 2 ;; esac
if [ "${3:-}" = --edit ]; then core=$w/leak; "$root/mac/blood-ffi/build.sh" --target $target --edit "$4" "$5" -o "$core" > "$w/leak.log" 2>&1 || { tail -5 "$w/leak.log"; exit 2; }; fi
python3 "$here/ct.py" driver "$root/mac/blood-ffi/test.c" "$w/driver.c"
"$B/$cc" -O2 -I"$core" -I"$root/mac/blood-ffi" "$w/driver.c" "$core/libvulti_blood.a" -o "$w/driver" -lm -ldl
bad=0
one() {    # PART FUNCTION ...
    p=$1; shift; "$CASES" 1 1 "$p" > "$w/$p.all"; python3 -I "$here/pick.py" "$w/$p.all" 40 "$w/$p.in" "$@" > /dev/null; rm "$w/$p.all"
    CT_OUT=$w/$p.report $QEMU -plugin "$PLUGIN" "$w/driver" < "$w/$p.in" > "$w/$p.log" 2>&1 || { tail -4 "$w/$p.log"; bad=1; }
    grep ' cases, ' "$w/$p.log"
    grep -E '^op' "$w/$p.log" | while read -r _ k n; do
        case " $* " in *" $n "*) ;; *) continue ;; esac
        # Judged by the series below instead: here each case has its own challenge, at its own place in the list, and both are public.
        [ "$n" != cosign_unlock ] || continue
        # seal.open_with_x: the device's key gives x alone, so the even point is tried and then the odd one, as the Rust does and says. One bit.
        if [ "$n" = open_enroll_part_finish ]; then printf '%s, known to try once or twice: ' "$n"; CT_TWO=1 CT_KIND=$k python3 -I "$here/ct.py" read "$w/driver" "$w/$p.report" "$B/llvm-nm" > "$w/said" || echo x >> "$w/bad"; head -1 "$w/said"; continue; fi
        printf '%s: ' "$n"; CT_KIND=$k python3 -I "$here/ct.py" read "$w/driver" "$w/$p.report" "$B/llvm-nm" "$here/accepted.txt" > "$w/said" && head -1 "$w/said" || { grep -E '^[0-9?]' "$w/said"; echo x >> "$w/bad"; }
    done
    [ "$p" != cosign ] || { printf 'cosign_unlock, one challenge for every share: '; CT_KIND=511 python3 -I "$here/ct.py" read "$w/driver" "$w/$p.report" "$B/llvm-nm" /dev/null || echo x >> "$w/bad"; }
}
rm -f "$w/bad"
one cosign open_enroll_part_begin enroll_cosigner cosign_unlock open_enroll_part_finish
one key key_share_from_bytes key_share_to_bytes key_share_device_id key_share_epoch key_share_vault_public_key
one pairing session_responder_new_begin session_responder_new_sign session_responder_new_end session_responder_response session_responder_complete secure_session_seal secure_session_open secure_session_peer_identity
[ ! -e "$w/bad" ] && [ $bad = 0 ] && echo "nothing unexplained" || { echo "UNEXPLAINED"; exit 1; }
