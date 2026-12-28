#!/bin/sh
# The Mac library's cases in an Apple simulator, on a Mac: the core built for ios-sim-arm64 or
# watchos-sim-arm64, test.c linked with it, every case file of mac/differential run by it.
#
#   mac/blood-ffi/on-simulator.sh <ios-sim-arm64 | watchos-sim-arm64> <device's UDID> <work folder> [cases of a part ...]
#
# The device must be booted already: this neither boots nor shuts one. blood on PATH, as for build.sh.
# SEED (1) and TIMES (1) go to the case maker. The Rust's answers are made on the Mac and are in the
# case files, so the simulator runs only the Blood. JOBS (3) parts at a time.
# Needs some 6 GB for the case files of three parts at once; each goes when its part is done.
# A copy with a wrong constant is run too, and must be caught: else the answer 0 says nothing.
set -eu
target=${1:?target} device=${2:?UDID}; mkdir -p "${3:?work folder}"; work=$(cd "$3" && pwd); shift 3
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../.." && pwd)
case $target in
    ios-sim-arm64) sdk=iphonesimulator triple=arm64-apple-ios17.4-simulator ;;
    watchos-sim-arm64) sdk=watchsimulator triple=arm64-apple-watchos10.4-simulator ;;
    *) echo "on-simulator: which target?" >&2; exit 2 ;;
esac
xcrun simctl list devices booted | grep -q "$device" || { echo "on-simulator: $device is not booted" >&2; exit 1; }
# for-tests: exports some cases ask for and no app gets.
with=$(for d in "$here"/for-tests/*/; do printf -- '--with %s ' "$d"; done)
sh "$here/build.sh" --target "$target" $with -o "$work/lib" | tee "$work/build.txt"
echo "objects that ask for __getdirentries64, which Apple does not publish for this system: $(nm -u "$work/lib/libvulti_blood.a" 2>/dev/null | grep -c -w ___getdirentries64 || true)"
make_test() { xcrun -sdk "$sdk" clang -target "$triple" -O2 -I"$1" "$here/test.c" "$1/libvulti_blood.a" -o "$2"; codesign -s - -f "$2" 2>/dev/null; }
make_test "$work/lib" "$work/test"
(cd "$root/mac/differential" && CARGO_TARGET_DIR="$work/cargo" cargo build --release --locked 2>&1 | tail -1)
cases=$work/cargo/release/vb-mac-cases
[ $# -gt 0 ] || set -- $(ls "$here"/broken/*.txt | sed 's#.*/##; s/\.txt$//' | grep -v '^threads$')
cat > "$work/one.sh" <<'O'
"$1" "${SEED:-1}" "${TIMES:-1}" "$5" > "$4/$5.cases"
xcrun simctl spawn "$2" "$3" < "$4/$5.cases" > "$4/$5.out" 2>&1 || true
rm "$4/$5.cases"
echo "$5: $(grep -E 'wrong$|FAILED|no function' "$4/$5.out" | tail -1)"
O
printf '%s\n' "$@" | xargs -P "${JOBS:-3}" -I{} sh "$work/one.sh" "$cases" "$device" "$work/test" "$work" {} | tee "$work/result.txt"
echo "parts: $# asked, $(grep -c ' 0 wrong$' "$work/result.txt" || true) with 0 wrong"
# The first edit of codes.txt.
line=$(grep -v '^#' "$here/broken/codes.txt" | head -1); fn=${line%%|*}; rest=${line#*|}
sh "$here/build.sh" --target "$target" $with --edit "${rest#*|}" "${rest%%|*}" -o "$work/broken" | tail -1
make_test "$work/broken" "$work/test-broken"
"$cases" 1 1 codes > "$work/codes.cases"
xcrun simctl spawn "$device" "$work/test-broken" < "$work/codes.cases" > "$work/broken.out" 2>&1 || true
echo "the broken copy ($fn): $(grep -E 'wrong$|FAILED|no function' "$work/broken.out" | tail -1)"
