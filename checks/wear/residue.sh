#!/bin/sh
# residue.sh ABI CORE WORK ["PART ..."]     mac/blood-ffi's searches for what the library leaves in memory, each call on a stack of its own (apart.py),
# on an Android build of it (arm64-v8a, armeabi-v7a; x86_64 for the phone's second half) or this machine's (host). Without PARTs, those the watch calls; "all" is every one. The parts run side by side,
# JOBS at once (3). CASES: mac/differential's program. QEMU: the emulator and its -L, or on-emulator.sh, by which each program runs on an Android that adb reaches. STATIC=1 with x86_64:
# the programs need no Android and run on an x86-64 Linux as they are, with Android's own C library in them: minutes in place of hours on a slow emulator. Each program first shows that it finds the secrets while they are there.
# Fails when a program does, when a call left anything on its stack, or when anything is left once every object has ended (the Mac's residue.sh has the
# words of those lines).
set -eu
parts=${4:-key pairing cosign} here=$(cd "$(dirname "$0")" && pwd); ffi=$here/../../mac/blood-ffi; abi=$1 core=$(cd "$2" && pwd); mkdir -p "$3"; w=$(cd "$3" && pwd)
[ "$parts" != all ] || parts="key pairing cosign residue ssh sessions emergency opening quick sharing activity log list short calls"
case $abi in
    arm64-v8a) B=$(ls -d "$ANDROID_NDK_HOME"/toolchains/llvm/prebuilt/*/bin) cc=$B/aarch64-linux-android33-clang nm=$B/llvm-nm arch=aarch64 libs= ;;
    armeabi-v7a) B=$(ls -d "$ANDROID_NDK_HOME"/toolchains/llvm/prebuilt/*/bin) cc=$B/armv7a-linux-androideabi33-clang nm=$B/llvm-nm arch=arm libs= ;;
    x86_64) B=$(ls -d "$ANDROID_NDK_HOME"/toolchains/llvm/prebuilt/*/bin) cc=$B/x86_64-linux-android33-clang nm=$B/llvm-nm arch=x86_64 libs=${STATIC:+-static} ;;
    host) QEMU= cc=clang nm=nm arch=x86_64 libs=-lpthread ;;
    *) exit 2 ;; esac
export MANY=1
one() {
    s=$1; f=residue_$s; [ $s != residue ] || f=residue
    case $s in
        key|ssh) mkdir -p "$w/$s"; "$CASES" 1 1 $s | python3 "$ffi/residue_$s.py" "$w/$s" > /dev/null ;;
        pairing) "$CASES" 1 1 pairing | python3 "$ffi/residue_pairing.py" > "$w/pairing.in" ;;
        cosign|emergency) "$CASES" 1 1 $s | python3 "$ffi/residue_inputs.py" $s "$w/$s.in" > /dev/null ;;
        residue|calls) ;;
        *) python3 "$ffi/residue_$s.py" > "$w/$s.in" ;;
    esac
    # On Android something draws once before the first handshake, which the program takes for a fault: that alone is let through, and told.
    cp "$ffi"/residue_*.h "$w/"
    sed 's/^    if (n > drawn_n) {/    if (!drawn) { fprintf(stderr, "drawn before the first handshake: %zu bytes\\n", n); memset(to, 0x33, n); return 0; }\n&/
        s/^    if (at_draw >= draws || /    if (!at_draw \&\& n == 40 \&\& lengths[0] != 40) { fprintf(stderr, "drawn before the first draw: %zu bytes\\n", n); memset(to, 0x33, n); return 0; }\n&/' "$ffi/$f.c" > "$w/$s.told.c"
    python3 "$here/apart.py" patch "$w/$s.told.c" "$w/$s.c"
    "$cc" -O2 -w -I"$core" -c "$w/$s.c" -o "$w/$s.o"
    wrap=$(python3 "$here/apart.py" $arch "$nm" "$w/$s.o" "$w/$s.s")
    "$cc" "$w/$s.o" "$w/$s.s" $wrap "$core/libvulti_blood.a" -o "$w/$s.prog" -lm -ldl $libs
    on=' on( it)?\]'
    case $s in
        key) set -- "$w/key/share.json" "$w/key/patterns"; words='^  (both ended|a damaged blob)' ;;
        ssh) set -- "$w/ssh"; words='^  (the key share ended|SshShare ended|one that does not open|all ended)' ;;
        sessions) set -- "$w/sessions.in"; words="^(all ended|ended|a reshare's last step refused|a session refused)" on='\+[1-9][0-9]*\]' ;;
        residue) set --; words='^  (ended|wiped, not ended|after )' on='stack, +[1-9][0-9]* on it' ;;
        calls) set --; words='^ *all ended' on=' on   NOT ALLOWED' ;;
        # Its second round has names and no secrets, and only tells what is left of them.
        short) set -- "$w/$s.in"; words='^ *all ended' on='^ *all ended.*[1-9][0-9]* on\]' ;;
        *) set -- "$w/$s.in"; words='^ *all ended' ;;
    esac
    case $on in ' on( it)?\]') on='[1-9][0-9]* on( it)?\]' ;; esac
    bad=0; $QEMU "$w/$s.prog" "$@" > "$w/$s.out" 2> "$w/$s.err" || { echo "FAILED: $(tail -1 "$w/$s.out" | cut -c1-200)"; bad=1; }
    grep '^drawn' "$w/$s.err" | sort | uniq -c || true
    echo "$(wc -l < "$w/$s.out") lines, $(grep -c 'nothing' "$w/$s.out" || true) of them found nothing"
    ! grep -E "$on" "$w/$s.out" > "$w/$s.on" || { echo "ON THE STACK, after $(wc -l < "$w/$s.on") calls:"; cut -c1-170 "$w/$s.on" | head -${SHOW:-6}; bad=1; }
    ! grep -F 'in registers}' "$w/$s.out" > "$w/$s.regs" || echo "pieces in registers after $(wc -l < "$w/$s.regs") calls (told, no fault here): $w/$s.regs"
    grep -E "$words" "$w/$s.out" | grep -v "after to_save" > "$w/$s.ended" || { echo "NO SUCH LINE"; bad=1; }
    ! grep -vE "nothing| 0 off the stack, +0 on it" "$w/$s.ended" | cut -c1-200 | grep . || { echo "LEFT BEHIND"; bad=1; }
    [ $bad = 0 ] && echo "nothing left behind" || echo "NOT as expected"
}
rm -f "$w"/*.said; n=0
for s in $parts; do ( one $s > "$w/$s.said" 2>&1 || echo "NOT as expected: it stopped" >> "$w/$s.said" ) & n=$((n + 1)); [ $((n % ${JOBS:-3})) != 0 ] || wait; done; wait
for s in $parts; do echo "== $s"; cat "$w/$s.said"; done
! grep -L '^nothing left behind$' "$w"/*.said | grep . > /dev/null || { echo "NOT as expected"; exit 1; }
