#!/bin/sh
# wiped.sh PIN APP CORE RECORD WORK     what the layer in C (android/bindings) gives back or keeps, with the watch's library for this machine:
# android/checks/wiped.h looks into every block it frees, and after each call the thread's buffer of answers must be zero. RECORD is played by
# play.sh's program (built for the host in WORK). Two broken copies must be seen. Needs the compiler's CORE for the host.
set -eu
root=$(cd "$(dirname "$0")/../.." && pwd); pin=$(cd "$1" && pwd) app=$(cd "$2" && pwd) core=$(cd "$3" && pwd) rec=$4; mkdir -p "$5"; w=$(cd "$5" && pwd) bad=0
"$root/checks/wear/play.sh" build host "$w" "$app" > "$w/build.log" 2>&1
one() {    # NAME, then pairs WAS NOW put into a copy of vu.c
    n=$1; shift; rm -rf "${w:?}/$n"; mkdir -p "$w/$n"; cp -r "$root/wear" "$root/android" "$w/$n/"
    python3 - "$w/$n/android/bindings/vu.c" "$@" <<'P'
import sys
f, *pairs = sys.argv[1:]; s = open(f).read()
end = "void done(size_t n) { Thread *t = thread(); wipe(t->p, n);"
for was, now in [(end, """static void look(void) { static atomic_long seen; Thread *t = thread(); size_t k = 0; for (size_t i = 0; i < t->room; i++) k += t->p[i] != 0;
    if (k && !atomic_fetch_add(&seen, 1)) fprintf(stderr, "KEPT: the buffer of answers is not zero after a call\\n"); }
""" + end + " look();")] + list(zip(pairs[::2], pairs[1::2])):
    assert s.count(was) == 1, was
    s = s.replace(was, now)
open(f, "w").write(s)
P
    CFLAGS="-Wno-unused-function -include $root/android/checks/wiped.h" APP=$app "$w/$n/wear/lib.sh" "$pin" "$core" "$w/$n/lib.so" host "$root/wear/calls.txt" > "$w/$n/lib.log" 2>&1 || { tail -3 "$w/$n/lib.log"; exit 1; }
    LD_PRELOAD=$w/random.so "$w/replay" "$w/$n/lib.so" "$rec" > "$w/$n/said" 2>&1 || true
    grep -E '^replay:' "$w/$n/said" > /dev/null || { echo "$n: did not play to its end"; exit 1; }
    echo "$n: $(grep -c 'NOT WIPED' "$w/$n/said" || true) not wiped, $(grep -c '^KEPT' "$w/$n/said" || true) kept; $(grep -oE 'wiped: .*' "$w/$n/said" | tail -1)"
}
faults() { [ "$(grep -cE 'NOT WIPED|^KEPT' "$w/$1/said" || true)" -gt 0 ]; }
one whole; ! faults whole || bad=1
one kept "wipe(t->p, n); look();" "(void)n; look();"; faults kept || { echo "MISSED"; bad=1; }
one given 'if (b.data) { wipe(b.data, b.len ? b.len : b.capacity);' 'if (b.data) {'; faults given || { echo "MISSED"; bad=1; }
[ $bad = 0 ] && echo "nothing given back or kept unwiped, both broken copies seen" || { echo "NOT as expected"; exit 1; }
