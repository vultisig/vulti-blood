#!/bin/sh
# All tests on a copy of the port whose rounding functions stop when they are called
# outside the domain they are written for, where libcrux gives another answer. Then
# four copies that do leave it, each of which must fail.
#   harness/mldsa/guards.sh        needs vectors/acvp/fetch.sh and vectors/wycheproof/fetch.sh
set -eu
root=$(cd "$(dirname "$0")/../.." && pwd)
t=$root/target/m-mldsa/guards
export CARGO_TARGET_DIR="$t/cargo" CARGO_NET_OFFLINE=true CARGO_PROFILE_RELEASE_LTO=off CARGO_PROFILE_TEST_LTO=off
copy() { # name [file expression]
    rm -rf "${t:?}/$1"; mkdir -p "$t/$1"; cp -R "$root/blood/mldsa" "$t/$1/mldsa"; rm -rf "$t/$1/mldsa/.blood"
    perl -0pi -e '
        s/(fn power2round\(a: i32\) -> \(i32, i32\) \{\n)/$1    assert a >= 0 && a < Q\n/ == 1 or die;
        s/(fn decompose\(a: i32\) -> \(i32, i32\) \{\n)/$1    assert a >= 0 && a < Q\n/ == 1 or die;
        s/(fn use_hint\(a: i32, hint: i32\) -> i32 \{\n)/$1    assert hint == 0 || hint == 1\n/ == 1 or die;
        s/(fn make_hint\(a0: i32, a1: i32\) -> i32 \{\n)/$1    assert a0 > 0 - 2147221760 && a0 < 2147221760 && a1 >= 0 && a1 < 44\n/ == 1 or die' "$t/$1/mldsa/field.blood"
    [ $# -eq 1 ] || perl -0pi -e "$3 == 1 or die" "$t/$1/mldsa/$2"
    "$root/harness/mldsa/build-blood.sh" "$t/$1/mldsa" "$t/$1/out" > "$t/$1/log" 2>&1 || { cat "$t/$1/log"; exit 1; }
}
tests() { n=$1; shift; (cd "$root/harness/mldsa" && VD_BLOOD_LIB_DIR="$t/$n/out/static" cargo test --release --offline --locked --no-fail-fast -- "$@" > "$t/$n/said" 2>&1); }
copy guards
tests guards --include-ignored || { grep -E "FAILED|panicked" "$t/guards/said"; echo "a rounding function was called outside its domain, or a test failed"; exit 1; }
echo "in their domains: $(grep -c '^test .* ok$' "$t/guards/said") tests pass"
export VD_SCALE=5
bad=0
leaves() { copy "$@"; if tests "$1"; then echo "MISSED $1"; bad=1; else echo "caught $1"; fi; }
leaves verify-negative mldsa.blood 's/        caddq_all\(mut w\.c\)\n        apply_hint/        apply_hint/'
leaves sign-negative mldsa.blood 's/            caddq_all\(mut w0\.p\[i\]\.c\)\n//'
leaves keygen-negative mldsa.blood 's/power2round\(freeze\(t\.c\[i\]\)\)/power2round(t.c[i])/'
leaves hint-of-two poly.blood 's/(h\.p\[i\]\.c\[src\[idx\]\.to_u64\(\)\] =) 1/$1 2/'
exit $bad
