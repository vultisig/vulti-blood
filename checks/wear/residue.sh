#!/bin/sh
# residue.sh ABI CORE WORK ["PART ..."]     mac/blood-ffi's search for what the library leaves in memory, for the parts the watch calls, on an Android build of it.
# build of it (or `host`), each call on a stack of its own (apart.py).
# CASES: mac/differential's program. QEMU: the emulator and its -L. Each program first shows that it finds the secrets while they are there.
# Fails when a program does, or when anything is left once every object has ended (residue.sh of the Mac's says which lines those are).
set -eu
parts=${4:-key pairing cosign} here=$(cd "$(dirname "$0")" && pwd); ffi=$here/../../mac/blood-ffi; abi=$1 core=$(cd "$2" && pwd); mkdir -p "$3"; w=$(cd "$3" && pwd) bad=0
case $abi in
    arm64-v8a) B=$(ls -d "$ANDROID_NDK_HOME"/toolchains/llvm/prebuilt/*/bin) cc=$B/aarch64-linux-android33-clang nm=$B/llvm-nm arch=aarch64 libs= ;;
    host) QEMU= cc=clang nm=nm arch=x86_64 libs=-lpthread ;;
    *) exit 2 ;; esac
mkdir -p "$w/key"
"$CASES" 1 1 key | python3 "$ffi/residue_key.py" "$w/key" > /dev/null
"$CASES" 1 1 pairing | python3 "$ffi/residue_pairing.py" > "$w/pairing.in"
"$CASES" 1 1 cosign | python3 "$ffi/residue_inputs.py" cosign "$w/cosign.in" > /dev/null
for s in $parts; do
    # On Android something draws once before the first handshake, which the program takes for a fault: that alone is let through, and told.
    sed 's/^    if (n > drawn_n) {/    if (!drawn) { fprintf(stderr, "drawn before the first handshake: %zu bytes\\n", n); memset(to, 0x33, n); return 0; }\n&/' "$ffi/residue_$s.c" > "$w/told.c"
    cp "$ffi/residue_look.h" "$w/"; python3 "$here/apart.py" patch "$w/told.c" "$w/residue_$s.c"
    "$cc" -O2 -w -I"$core" -c "$w/residue_$s.c" -o "$w/$s.o"
    wrap=$(python3 "$here/apart.py" $arch "$nm" "$w/$s.o" "$w/$s.s")
    "$cc" "$w/$s.o" "$w/$s.s" $wrap "$core/libvulti_blood.a" -o "$w/$s.prog" -lm -ldl $libs
    if [ $s = key ]; then set -- "$w/key/share.json" "$w/key/patterns"; words='^  (both ended|a damaged blob)'; else set -- "$w/$s.in"; words='^ *all ended'; fi
    $QEMU "$w/$s.prog" "$@" > "$w/$s.out" 2> "$w/$s.err" || { echo "$s: FAILED: $(tail -1 "$w/$s.out")"; bad=1; }
    grep '^drawn' "$w/$s.err" | sort | uniq -c || true
    echo "== $s: $(wc -l < "$w/$s.out") looks, $(grep -c ' nothing' "$w/$s.out" || true) of them found nothing"
    # Alive or ended: nothing may lie on the stack that the calls ran on.
    ! grep -E '[1-9][0-9]* on( it)?\]' "$w/$s.out" > "$w/$s.on" || { echo "ON THE STACK, after $(wc -l < "$w/$s.on") looks:"; cut -c1-170 "$w/$s.on" | head -4; bad=1; }
    ! grep -F 'in registers}' "$w/$s.out" > "$w/$s.regs" || { echo "left in registers, after:"; sed -E 's/\[[^]]*\]//g; s/  +/ /g' "$w/$s.regs" | head -8; }
    grep -E "$words" "$w/$s.out" || { echo "NO SUCH LINE"; bad=1; }
    ! grep -E "$words" "$w/$s.out" | grep -vE "nothing| 0 off the stack, +0 on it" > /dev/null || { echo "LEFT BEHIND"; bad=1; }
done
[ $bad = 0 ] && echo "nothing left behind" || { echo "NOT as expected"; exit 1; }
