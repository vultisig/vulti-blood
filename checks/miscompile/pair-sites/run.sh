#!/bin/sh
# Builds blood/picture_key (stock compiler) on both back ends, and three broken copies, and
# runs the pair-site tests on each. The copies must FAIL.
#   run.sh OUT     OUT: a new folder
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$here/../../..
mkdir -p "$1"; out=$(cd "$1" && pwd)
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 CARGO_TARGET_DIR=$out/cargo
lib() { (cd "$2" && BLOOD_CACHE_DIR=$out/cache-$1 BLOOD_RELEASE_CC=$3 blood build picture_key --release --emit cdylib --lto off -o "$out/$1.so") >"$out/$1.log" 2>&1 || echo "NOT BUILT $1"; }
copy() {  # name, back end, sed expression for read.blood ("" for none); a copy each, as two builds in one folder disturb each other
    mkdir -p "$out/src-$1/blood"
    (cd "$root/blood" && tar cf - --exclude=.blood picture picture_key) | (cd "$out/src-$1/blood" && tar xf -)
    f=$out/src-$1/blood/picture_key/read.blood
    if [ -n "$3" ]; then
        sed -i "$3" "$f"; ! cmp -s "$f" "$root/blood/picture_key/read.blood" || { echo "copy $1 is not broken"; exit 1; }
    fi
    lib "$1" "$out/src-$1/blood/picture_key" "$2"
}
(cd "$here" && cargo test --offline --release --no-run) >"$out/cargo.log" 2>&1
copy builtin libllvm '' &
copy clang clang '' &
copy pivot libllvm 's/for i in c + 1\.\.8 { if/for i in c + 1..7 { if/' &
copy rows libllvm 's/for r in c + 1\.\.8 {/for r in c + 1..7 {/' &
wait
copy pairs libllvm 's/for j in i + 1\.\.peaks\.len() {/for j in i + 2..peaks.len() {/'
try() {
    (cd "$here" && VB_BLOOD_LIB_PICTURE_KEY=$out/$1.so cargo test --offline --release --test pair_sites -- --nocapture) >"$out/$1.test" 2>&1 && echo "PASS" >"$out/$1.result" || echo "FAIL" >"$out/$1.result"
}
try builtin & try clang & try pivot & wait
try rows & try pairs & wait
for l in builtin clang pivot rows pairs; do
    echo "== $l: $(cat "$out/$l.result")"
    grep -E 'homographies|pictures,|^ *(homog|lattices|autocorr): |panicked|^test result' "$out/$l.test" | cut -c1-200 | sort -u
done
