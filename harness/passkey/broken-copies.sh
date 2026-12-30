#!/bin/bash
# Shows that the harness can fail: builds copies of blood/passkey that are
# each broken in one place, outside the repo, and runs the differential tests
# on each at VPK_PERCENT (10 unless given). Every line must end in CAUGHT.
#     harness/passkey/broken-copies.sh <an empty folder>
set -eu
cd "$(dirname "$0")/../.."
repo=$(pwd)
work=${1:?a folder for the copies}
mkdir -p "$work"
work=$(cd "$work" && pwd)
export CARGO_PROFILE_RELEASE_LTO=off CARGO_TARGET_DIR=$work/target VPK_PERCENT=${VPK_PERCENT:-10}
missed=0
# BROKEN_ONLY="name name": those alone.
# Another copy of the package to break, and another compiler to build it with
# (scrub/build.sh's, reports/crypto/passkey-scrub.md).
from=${BROKEN_FROM:-blood/passkey}
build() {
    if [ -z "${BLOOD_DEV:-}" ]; then VPK_SRC=$work/$1 VPK_OUT=$work/$1.out harness/passkey/build-blood.sh; return; fi
    mkdir -p "$work/$1.out"
    (cd "$work/$1" && "$BLOOD_DEV" build passkey --release --emit staticlib -o "$work/$1.out/libvpk_passkey.a")
}
# name, file, what to replace (there once), with what
broken() {
    case " ${BROKEN_ONLY:-$1} " in *" $1 "*) ;; *) return 0;; esac
    rm -rf "${work:?}/$1" && mkdir "$work/$1" && cp "$from"/*.blood "$work/$1/"
    python3 -I - "$work/$1/$2" "$3" "$4" <<'P'
import sys
path, old, new = sys.argv[1:]
s = open(path).read()
assert s.count(old) == 1, (path, old, s.count(old))
open(path, 'w').write(s.replace(old, new))
P
    build "$1" > "$work/$1.build" 2>&1 || { tail "$work/$1.build"; echo "$1: does not build"; exit 1; }
    (cd "$repo/harness/passkey" && VPK_BLOOD_LIB_DIR=$work/$1.out cargo test --offline --release --test differential -- --nocapture) > "$work/$1.txt" 2>&1 || true
    [ "$(grep -c 'comparisons,' "$work/$1.txt")" = 8 ] || { echo "$1: not all tests ran"; exit 1; }
    by=$(sed -nE 's/^([a-z ]+): [0-9]+ cases.* ([0-9]+) comparisons.* ([1-9][0-9]*) mismatches$/\1 \3 of \2;/p' "$work/$1.txt" | tr '\n' ' ')
    [ -n "$by" ] && echo "$1: $by CAUGHT" || { echo "$1: NOT CAUGHT"; missed=1; }
    rm -rf "$work/$1/.blood"
}
p=passkey.blood
broken flag-not-set $p 'let flags = FLAG_UP | FLAG_UV | FLAG_BE | FLAG_BS |' 'let flags = FLAG_UP | FLAG_UV | FLAG_BE |'
broken cbor-long-head $p '    if n <= 23 {' '    if n <= 4 {'
broken no-key-rejection $p 'have = usable(private_key)' 'have = usable(private_key) || true'
broken short-key-left $p 'mut d[(32 - n)..32], p.private_key' 'mut d[0..n], p.private_key'
broken rp-id-trimmed $p 'let r = passkey.sites.lowercase(t[..to])' 'let r = passkey.sites.lowercase(passkey.sites.trim(t[..to]))'
broken reader-wants-utf8 sjson.blood 'whole = passed_over(src, at)' 'whole = std.json.scan_string_span(src, at, .Replace)'
broken fold-host $p 'if ea != eb { return ea }' ''
broken fold-oldest $p 'if a.created_at != b.created_at { return a.created_at < b.created_at }' ''
broken fold-id $p 'cmp_bytes(a.id, b.id) < 0' 'false'
broken order-user-name $p 'if c2 != 0 { return c2 }' ''
broken order-not-stable $p 'cmp_identity(found[order[at - 1]], found[i]) > 0' 'cmp_identity(found[order[at - 1]], found[i]) >= 0'
broken id-after-key $p '    check_id(p)?
    let pt' '    let _ = public_key_cose(p)?
    check_id(p)?
    let pt'
broken spki-last-byte $p '    out.push_bytes(SPKI_PREFIX)
    out.push_bytes(pt)' '    out.push_bytes(SPKI_PREFIX)
    out.push_bytes(pt[0..64])
    out.push_byte(pt[64] ^ 1)'
broken list-not-round sites.blood 'for i in 0..n {
        let at = if' 'for i in 0..n - near {
        let at = if'
exit $missed
