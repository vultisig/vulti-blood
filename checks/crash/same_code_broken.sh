#!/bin/sh
# same_code_broken.sh      does same_code.py see what it is for? A made-up function of C, once whole and once with each fault, for x86-64 and arm64. Needs clang and llvm-objdump.
set -eu
here=$(cd "$(dirname "$0")" && pwd); d=$(mktemp -d); trap 'rm -rf "$d"' EXIT; bad=0
name='__asm__("blood$vulti_mac_seal.pick$00")'
made() { printf 'unsigned long pick(unsigned long a, unsigned long b, unsigned long m, const unsigned long *t) %s;\nunsigned long pick(unsigned long a, unsigned long b, unsigned long m, const unsigned long *t) { %s }\n' "$name" "$2" > "$d/$1.c"
    clang --target=$cpu-linux-gnu -O1 -fno-if-conversion -c "$d/$1.c" -o "$d/$1.o" 2> /dev/null || clang --target=$cpu-linux-gnu -O1 -c "$d/$1.c" -o "$d/$1.o"; }
said() { # WHAT PATTERN ARGUMENT...
    w=$1 p=$2; shift 2; python3 "$here/same_code.py" "$d/plain.o" "$d/other.o" "$@" > "$d/said" 2>&1 || true
    if grep -qE "$p" "$d/said"; then echo "ok    $cpu: $w"; else echo "WRONG $cpu: $w"; cat "$d/said"; bad=1; fi; }
for cpu in x86_64 aarch64; do
    made plain 'return m ? a : b;'
    made other 'return m ? a : b;'; said "the same is the same" '^all +1 +0 +0 +0 +0'
    made other 'if (m) { __asm__ volatile(""); return a; } __asm__ volatile("nop"); return b;'; said "a select that became a jump" 'FEWER SELECTS 1 to 0.*jumps come' --kinds; said "and by the count of jumps" '^MORE seal .*jumps 0 to 1'
    made other 'return (m ? a : b) / (a | 1);'; said "a division" '^MORE seal .*divisions 0 to 1'
    made other 'return t[(m ? a : b) & 15];'; said "a look-up" '^MORE seal .*tables 0 to 1'
    made other 'return (m ? a : b) + 1;'; said "another sum" '^all +0 +0 +0 +1 +0'
    rm "$d/other.o"; said "a file that is not there" 'could not be taken apart'
done
exit $bad
