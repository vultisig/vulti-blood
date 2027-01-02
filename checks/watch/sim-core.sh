#!/bin/sh
# The core as Xcode's clang makes it for a watch, arm64, in the watch's simulator: the cases that vulti-ffi answered, and the searches for what stays in memory
# (mac/blood-ffi/residue.sh, as it stands). On a Mac with Apple silicon and a watch simulator that is booted. Nothing is installed, no keychain is touched, test keys only.
#
#   checks/watch/sim-core.sh <UDID of the simulator> <a new folder> [part ...]        no part: all but `pictures`, which takes long. SEED=1
#
# Needs the pinned compiler as `blood`, and the case program (mac/differential: cargo build --release --locked, CARGO_TARGET_DIR=<repo>/target/mac-cases).
# What it does not show: a watch's own processor, its keychain, the Swift around the core, and time.
#
# Each program is made by the `cc` below: Xcode's clang for the simulator, and in the program's place a small script that runs it there.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../.." && pwd); ffi=$root/mac/blood-ffi gen=${VB_CASES:-$root/target/mac-cases/release/vb-mac-cases}
udid=$1; mkdir "$2"; w=$(cd "$2" && pwd); shift 2; bad=0; export SIM_UDID="$udid" TARGET=arm64-apple-watchos10.4-simulator
[ -x "$gen" ] || { echo "sim-core: no case program at $gen" >&2; exit 2; }
mkdir "$w/bin"; cat > "$w/bin/cc" <<'C'
#!/bin/sh
# The arguments as they come, but for the program's name.
out=; last=; n=$#; i=0
while [ $i -lt "$n" ]; do i=$((i + 1)); a=$1; shift; if [ "$last" = -o ]; then out=$a; a=$a.sim; fi; last=$a; set -- "$@" "$a"; done
[ -n "$out" ] || { echo "cc: no -o" >&2; exit 2; }
xcrun --sdk watchsimulator clang -target "$TARGET" "$@" || exit
codesign -s - -f "$out.sim" 2> /dev/null || exit
# A variable reaches the program only under this name.
cat > "$out" <<R
#!/bin/sh
[ -z "\${MANY:-}" ] || export SIMCTL_CHILD_MANY="\$MANY"
exec xcrun simctl spawn "$SIM_UDID" "$out.sim" "\$@"
R
chmod +x "$out"
C
chmod +x "$w/bin/cc"
# First the way itself: what goes in, what comes out, a variable, and how a program ends.
cat > "$w/way.c" <<'C'
#include <stdio.h>
#include <stdlib.h>
#include <TargetConditionals.h>
#if !TARGET_OS_WATCH || !TARGET_OS_SIMULATOR || !defined(__aarch64__)
#error not the watch simulator on arm64
#endif
int main(int c, char **v) { int n = 0; while (getchar() != EOF) n++; printf("%d %s %s\n", n, c > 1 ? v[1] : "-", getenv("MANY") ? getenv("MANY") : "-"); return 3; }
C
"$w/bin/cc" -O2 "$w/way.c" -o "$w/way"
head -c 300000 /dev/zero > "$w/way.in"; e=0; said=$(MANY=2 "$w/way" one < "$w/way.in") || e=$?
[ "$said $e" = "300000 one 2 3" ] || { echo "sim-core: the simulator does not pass things on: \"$said\", ended with $e" >&2; exit 2; }
make() { # the folder, and build.sh's arguments
    d=$1; shift; mkdir -p "$d"; for x in "$ffi"/for-tests/*/; do set -- "$@" --with "$x"; done
    "$ffi/build.sh" --target watchos-sim-arm64 "$@" -o "$d" > "$d/log" 2>&1 || { tail -5 "$d/log"; echo "NOT BUILT $d"; exit 1; }
    "$w/bin/cc" -O2 -I"$d" "$ffi/test.c" "$d/libvulti_blood.a" -o "$d/test" -lm -lpthread
}
# As packages have it, without the crash text; and with it.
VB_PACKAGED=yes make "$w/libs/own"; make "$w/libs/clang" --clang
for d in own clang; do tail -1 "$w/libs/$d/log"; otool -l "$w/libs/$d/test.sim" | awk '$1 == "platform" || $1 == "minos" { printf "%s %s  ", $1, $2 } END { print "" }'; done
[ $# -gt 0 ] || set -- $(cd "$ffi/broken" && ls *.txt | sed 's/\.txt$//' | grep -vE '^(threads|pictures)$')
for p in "$@"; do "$gen" "${SEED:-1}" 1 "$p" > "$w/cases"; for d in own clang; do
    "$w/libs/$d/test" < "$w/cases" > "$w/$p-$d.said" 2>&1 || { echo FAILED >> "$w/$p-$d.said"; bad=1; }
    printf '%-12s %-6s %s\n' "$p" "$d" "$(grep -E ' cases, |FAILED' "$w/$p-$d.said" | tr '\n' ' ')"; grep -q ' cases, ' "$w/$p-$d.said" || bad=1
done; done; rm -f "$w/cases"
# Residue: its own script, with our `cc`.
echo "== residue"; PATH="$w/bin:$PATH" VB_CASES="$gen" sh "$ffi/residue.sh" "$w/libs" > "$w/residue.txt" 2>&1 || bad=1
grep -nE 'FAILED|LEFT BEHIND|NO SUCH LINE|NOT ALLOWED|nothing left behind|NOT as expected|^== ' "$w/residue.txt" | grep -vE '^[0-9]+:== ' || true; echo "$(grep -c '^== ' "$w/residue.txt") programs; whole: $w/residue.txt"
[ $bad = 0 ] && echo "as expected" || { echo "NOT as expected"; exit 1; }
