#!/bin/sh
# Proves the harness can fail: builds deliberately broken copies of blood/pqid
# outside the repository's sources and runs the tests against each. Every one
# must be caught.
#   harness/pqid/broken.sh <scratch folder> [copy ...]
# VQ_SCALE (default 5) percent of the differential counts. `none` is the control.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$1"; scratch=$(cd "$1" && pwd); shift
[ $# -gt 0 ] || set -- none context error long_seed randomness other_context
export VQ_SCALE="${VQ_SCALE:-5}"
edit() { # old, new: the old text must be there once in pqid.blood
    python3 - "$src/pqid.blood" "$1" "$2" <<'PY'
import sys
p, old, new = sys.argv[1:]
s = open(p).read()
assert s.count(old) == 1, (old, s.count(old))
open(p, "w").write(s.replace(old, new))
PY
}
missed=0
for name in "$@"; do
    src=$scratch/$name/pqid; mkdir -p "$src"
    cp "$here"/../../blood/pqid/*.blood "$src"
    want=yes
    case $name in
        none) want=no ;;
        context) edit '{ "vulti/id/v3" }' '{ "vulti/id/v2" }' ;;
        error) edit '    match try pqid.mldsa.verify(p.bytes, message, ctx, signature) {
        .Ok(_) => {},
        .Err(_) => { fail .BadRetirement },' '    match try pqid.mldsa.verify(p.bytes, message, ctx, signature) {
        .Ok(_) => {},
        .Err(_) => { fail .HandshakeFailed },' ;;
        long_seed) edit '    if seed.len() != SEED_LEN { fail .Malformed }
    held(seed)' '    if seed.len() < SEED_LEN { fail .Malformed }
    held(seed[0..32])' ;;
        randomness) edit '    defer std.mem.volatile_zero(mut rnd)
' '' ;;
        other_context) edit 'pqid.mldsa.verify(p.bytes, message, ctx, signature)' 'pqid.mldsa.verify(p.bytes, message, context(), signature)' ;;
        *) echo "no such copy: $name" >&2; exit 2 ;;
    esac
    "$here/build-blood.sh" "$src" "$scratch/$name/lib" > "$scratch/$name/build.txt" 2>&1 || { echo "$name: DOES NOT BUILD"; tail -5 "$scratch/$name/build.txt"; missed=1; continue; }
    (cd "$here" && VQ_BLOOD_LIB_DIR=$scratch/$name/lib/static cargo test --offline --locked --no-fail-fast -- --nocapture) > "$scratch/$name/test.txt" 2>&1 && caught=no || caught=yes
    if ! grep -q '^test result:' "$scratch/$name/test.txt"; then echo "$name: THE TESTS DID NOT RUN"; missed=1; continue; fi
    echo "$name: caught=$caught by: $(sed -n 's/^    \([a-z_]*\)$/\1/p' "$scratch/$name/test.txt" | sort -u | tr '\n' ' ')"
    [ $caught = $want ] || missed=1
done
exit $missed
