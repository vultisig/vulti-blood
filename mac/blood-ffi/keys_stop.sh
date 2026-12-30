#!/bin/sh
# Where a key comes from a call of std.crypto that cannot fail, the ports stop if
# it does, as the Rust does (`expect`), and never go on with a key of zeros.
# Each call is replaced by one that always fails, in a copy; the function must
# then stop in its own file. A function that gives its key of zeros is an error.
#   mac/blood-ffi/keys_stop.sh [commit]     default: the working tree
set -eu
cd "$(dirname "$0")/../.."
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
rev=${1:-}
at=$(mktemp -d)
trap 'rm -rf "$at"' EXIT
bad=0 n=0
try() { # package, file, the call, the test's use of the function, an error of the file's
    n=$((n + 1))
    d=$at/$n; mkdir -p "$d/blood"
    if [ -n "$rev" ]; then git archive "$rev" "blood/$1" | tar x -C "$d"; else cp -R "blood/$1" "$d/blood/"; fi
    d=$d/blood/$1
    rm -rf "$d/.blood" "$d"/*_tests.blood
    [ "$(grep -cF "$3" "$d/$2")" = 1 ] || { echo "$1/$2: not one place of $3" >&2; exit 1; }
    FROM=$3 perl -pi -e 's/\Q$ENV{FROM}\E/failing()?/' "$d/$2"
    printf '\nfn failing() fails { Error } { fail .%s }\n' "$5" >> "$d/$2"
    ns=$(sed -n 's/^namespace //p' "$d/$2")
    cat > "$d/stop_tests.blood" <<T
namespace $ns

test "a key of zeros" {
    let key: [u8; 32] = [0; 32]
    let none: [u8; 0] = []
    $4
    // Here only when the call came back.
    let it_went_on: bool = false
    assert it_went_on
}
T
    out=$(cd "$d" && blood test -k "a key of zeros" --no-color 2>&1) && { echo "$1/$2: the test did not run" >&2; exit 1; }
    case $out in *"executed=1 "*"failed=1 "*) ;; *) echo "$1/$2: not run:" >&2; echo "$out" | head -20 >&2; exit 1 ;; esac
    case $out in
        *"assert failed in"*"(stop_tests.blood:"*) echo "GOES ON  $1/$2"; bad=1 ;;
        *"trap: assertion_failed in"*" at $2:"*) echo "stops    $1/$2" ;;
        *) echo "$1/$2: neither:" >&2; echo "$out" | head -20 >&2; exit 1 ;;
    esac
}
hkdf='hkdf(salt, ikm, info, mut key)?'
for f in xchacha/xchacha keys/xchacha quick/xchacha seal/xchacha seal3/xchacha vault/xchacha vault3/xchacha \
    cosign/seal_xchacha sync/v_xchacha; do
    try "${f%/*}" "${f#*/}.blood" "$hkdf" 'hkdf32(none, none, none, mut key)' TooLong
done
try emergency emergency.blood 'std.crypto.pbkdf2_hmac_sha256_into(passphrase, salt, iterations, mut key)?' \
    'stretch(none, none, 10, mut key)' NoRandom
try emergency emergency.blood 'std.crypto.hkdf_sha256_expand_into(prk, SEALED_LABEL, mut key)?' \
    'let .Some(h) = HiddenKey.from_bytes(key[0..16]) else { return }; h.aead(mut key); h.release()' NoRandom
echo "$n calls"
exit $bad
