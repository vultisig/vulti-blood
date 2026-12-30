#!/bin/sh
# Fails if signing (or P-256's ECDH, with `ecdh`) leaves on the stack anything that gives the key: the key,
# the nonces, or what is made of them on the way (tools/at_return.py says how it
# looks). The registers are printed, not judged: no wipe in Blood reaches them.
#   harness/ct/residue.sh <p256|p384|frost> <work dir of check.sh for that port> [ecdh]
# After check.sh, whose four builds it uses. Needs gdb. Six sets of inputs: one
# was not enough (reports/crypto/sign-patch-or-scrub.md).
set -eu
here=$(cd "$(dirname "$0")" && pwd); port=$1; work=$(cd "$2" && pwd); bad=0
case $port in p256) fn=vp_sign rows=15;; p384) fn=vq_sign rows=15;; frost) fn= rows=28;; *) echo "p256, p384 or frost" >&2; exit 2;; esac
op=${3:-sign}; case $port-$op in *-sign) ;; p256-ecdh) fn=vp_ecdh rows=6;; *) echo "ecdh: p256 only" >&2; exit 2;; esac
for build in default x86-64 clang clang-x86-64; do
    vct=$work/$port-$build/vct; f=$fn
    # FROST: at frost.sign's own return. The export around it takes the nonces as
    # bytes, for the tests alone, and leaves them.
    [ -n "$f" ] || f=$(nm "$vct" | awk '{print $NF}' | grep '^blood$frost_frost\.sign\$[0-9a-f]*$')
    for set in 0 1 2 3 4 5; do
        "$vct" list >/dev/null; VCT_SET=$set "$vct" needles $op >"$work/needles"
        VCT_SET=$set NEEDLES=$work/needles FN=$f OP=$op gdb -batch -x "$here/tools/at_return.py" "$vct" >"$work/residue.txt" 2>&1 || true
        grep '^FOUND' "$work/residue.txt" | grep -v 'zmm0 to' >"$work/found" || true
        [ "$(wc -l <"$work/found")" = $rows ] || { echo "$build, set $set: the search did not run"; tail -3 "$work/residue.txt"; bad=1; continue; }
        awk -F'|' -v b="$build, set $set" '$3 !~ /^ 0 \// { print "LEFT ON THE STACK: " b ":" $2 "(" $3 ")"; n = 1 }
            $4 !~ /^ 0 \// { print "  in registers: " b ":" $2 "(" $4 ")" } END { exit n }' "$work/found" || bad=1
    done
done
[ $bad = 0 ] && echo "ok: nothing on the stack, 4 builds, 6 sets of inputs" || echo FAILED
exit $bad
