#!/bin/sh
# All that is compared with Go, on both back ends, two seeds each:
#   run.sh OUT [BOX ROUNDS] [STREAM ROUNDS]
# `blood` is the one on PATH (reports/fork/upstream-0.0.23/use.sh); TAILCAT as in
# build.sh. The live part runs in a network namespace with loopback alone, as root.
set -eu
here=$(cd "$(dirname "$0")" && pwd); mkdir -p "$1"; out=$(cd "$1" && pwd); boxes=${2:-40000}; streams=${3:-30000}
for b in libllvm clang; do "$here/build.sh" "$out/$b" $b; done
code() { objdump -d --no-show-raw-insn "$out/$1/libvd_derp.a" | sed 1,2d | grep -v 'file format' | sha256sum | cut -c1-16; }
l=$(code libllvm); c=$(code clang)
echo "code of the two back ends: $l $c"
[ "$l" != "$c" ] || { echo "THE SAME CODE TWICE"; exit 1; }
r=0
one() {
    q=0; vd=$out/$1/vd-derp
    {
        "$vd" request || q=1
        for s in 1 2; do "$vd" box $s "$boxes" || q=1; "$vd" stream $s "$streams" || q=1; done
        "$here/../tailcat-peer/loopback.sh" "$vd" live "$out/$1/derp-tool" || q=1
        "$here/secrets.sh" "$out/$1" || q=1
    } >"$out/$1.txt" 2>&1
    return $q
}
one libllvm & x=$!; one clang & y=$!
wait $x || r=1; wait $y || r=1
for b in libllvm clang; do sed "s/^/$b: /" "$out/$b.txt"; done
[ $r = 0 ] && echo "run.sh: all as it should be" || echo "run.sh: FAILED"
exit $r
