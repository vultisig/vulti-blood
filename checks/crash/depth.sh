#!/bin/sh
# depth.sh CASES WORK x64|arm64 [PART...]      how deep the stack goes below each call of the core that works on a secret, with the crash text and without it, against what
# unlock.cover_stack covers (blood/unlock/stack.blood: 96 KiB below its caller). A secret that lay deeper than that would stay (secure's point 4, decision 116).
#   CASES: mac/differential's vb-mac-cases. For both libraries the cover itself is made small (512 bytes) in a copy, for else every call is as deep as the cover.
#   arm64 by qemu-aarch64. Says for each function the deepest of all its cases, plain and stripped, in bytes, and ends with 1 when one is over 64 KiB (a third to spare).
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../.." && pwd); gen=$1; mkdir -p "$2"; w=$(cd "$2" && pwd); arch=$3; shift 3
[ $# -gt 0 ] || set -- key opening slots pairing cosign emergency sharing sessions quick ssh entries passkeys pictures codes
case $arch in x64) t=linux-x64 cc=cc run= ;; arm64) t=aarch64-unknown-linux-gnu cc=aarch64-linux-gnu-gcc run="qemu-aarch64 -L /usr/aarch64-linux-gnu" ;; *) exit 2 ;; esac
python3 - "$root/mac/blood-ffi/test.c" "$w/depth.c" <<'P'
import sys
s = open(sys.argv[1]).read()
def once(a, b):
    global s
    if s.count(a) != 1: sys.exit(f"depth: test.c is not as expected: {a[:60]}")
    s = s.replace(a, b)
once("static int run(void) {", '''enum { BELOW = 224 * 1024 };
static unsigned long deepest[OPS];
/* What is below this frame is painted, the call made, and the last byte that is not paint any more looked for. */
__attribute__((noinline)) static uint64_t *low(void) { return (uint64_t *)(((uintptr_t)__builtin_frame_address(0) - BELOW) & ~7ul); }
__attribute__((noinline)) static void paint(void) { volatile uint64_t *p = low(); for (long i = 0; i < (BELOW - 512) / 8; i++) p[i] = 0xC3C3C3C3C3C3C3C3u; }
__attribute__((noinline)) static unsigned long used(void) { volatile uint64_t *p = low(); long i = 0; while (i < (BELOW - 512) / 8 && p[i] == 0xC3C3C3C3C3C3C3C3u) i++; return (unsigned long)(BELOW - 8 * i); }
static int run(void) {''')
once("        int32_t got = FN[op].call(a, n, x, out, ROOM);", "        paint(); int32_t got = FN[op].call(a, n, x, out, ROOM); { unsigned long d = used(); if (d > deepest[op]) deepest[op] = d; }")
once('''        all += cases[i];''', '''        printf("DEPTH %s %lu\\n", FN[i].name, deepest[i]); all += cases[i];''')
open(sys.argv[2], "w").write(s)
P
cp "$root"/mac/blood-ffi/*.h "$w/" 2> /dev/null || true
for k in plain stripped; do
    p=; [ $k = plain ] || p=yes
    made() { VB_PACKAGED=$p "$root/mac/blood-ffi/build.sh" --target $t --with "$root/mac/blood-ffi/for-tests/list_hold" --with "$root/mac/blood-ffi/for-tests/shared_state" "$@" -o "$w/$arch-$k" > "$w/$arch-$k.log" 2>&1; }
    # Every cover in the core, small: there are several, one for each port that has its own. An edit of a file that is not there stops the build once the sources are put together.
    ! made --edit x none.blood || exit 2
    rm -rf "$w/a" "$w/b"; mkdir "$w/a" "$w/b"; cp -r "$w/$arch-$k/src/vulti_mac" "$w/a/x"; cp -r "$w/$arch-$k/src/vulti_mac" "$w/b/x"; (cd "$w/b/x" && grep -rl 98304 . | xargs sed -i 's/98304/512/g; s/49152/256/g')
    (cd "$w" && diff -ru a b > small.patch) || :; n=$(grep -c '^+.*\[u8; 512\]' "$w/small.patch"); [ "$n" -ge 5 ] || { echo "depth: only $n covers were made small"; exit 2; }
    made --patch "$w/small.patch" || { tail -5 "$w/$arch-$k.log"; exit 2; }; echo "depth: $arch, $k: $n covers made small"
    $cc -O2 -I"$w/$arch-$k" -I"$root/mac/blood-ffi" "$w/depth.c" "$w/$arch-$k/libvulti_blood.a" -o "$w/$arch-$k.run" -lm -lpthread -ldl
done
: > "$w/$arch.said"
for part; do "$gen" 1 1 "$part" > "$w/$arch.in"; for k in plain stripped; do $run "$w/$arch-$k.run" < "$w/$arch.in" > "$w/$arch.out" 2>&1 || { grep -v DEPTH "$w/$arch.out" | tail -3; echo "depth: $part $k: wrong answers"; exit 1; }
    sed -n "s/^DEPTH /$k /p" "$w/$arch.out" >> "$w/$arch.said"; done; done; rm "$w/$arch.in"
python3 - "$w/$arch.said" "$arch" <<'P'
import sys
d = {}
for l in open(sys.argv[1]):
    k, n, v = l.split(); d.setdefault(n, {}).setdefault(k, 0); d[n][k] = max(d[n][k], int(v))
deep = sorted(d, key=lambda n: -max(d[n].values())); 
# These two hold ML-DSA's signature, and never relied on that cover: pairing has one of its own for its scalar, and the signature wipes its own frames
# (reports/crypto/mldsa.md, which has its depth). Said by the secure session, 2 January 2027. A limit of their own, so that they do not grow unseen.
OWN = {"session_initiator_finish_sign": 176 * 1024, "session_responder_new_sign": 176 * 1024}
over = [n for n in deep if max(d[n].values()) > OWN.get(n, 65536)]; rest = [n for n in deep if n not in OWN]
print(f"{'function':34}{'plain':>9}{'stripped':>9}{'deeper by':>10}")
for n in deep: print(f"{n:34}{d[n].get('plain', 0):>9,}{d[n].get('stripped', 0):>9,}{d[n]['stripped'] - d[n]['plain']:>+10,}")
more = [d[n]['stripped'] - d[n]['plain'] for n in d]
print(f"{sys.argv[2]}: {len(d)} functions; the deepest {max(max(d[n].values()) for n in rest):,} of the 98,304 that are covered, and {max([max(d[n].values()) for n in d if n in OWN] or [0]):,} in the two that wipe for themselves, of 180,224 allowed; stripped deeper in {sum(x > 0 for x in more)}, by {max(more):,} at most; over its limit: {' '.join(over) or 'none'}")
sys.exit(bool(over))
P
