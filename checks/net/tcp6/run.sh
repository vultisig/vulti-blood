#!/bin/sh
# blood/net/tcp6 beside gVisor's TCP: run.sh SCRATCH TAILCAT [WHAT]
# TAILCAT: a folder with gopath and gocache (reports/net/tailcat-wire.md). WHAT: any of packets fuzz edges sweep net many real
# bench, or nothing for all of it. Both back ends, two seeds. No sockets: packets go through pipes and memory. The bad
# networks run in virtual time, but still take some minutes. `blood` and `go` on PATH.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$1"; out=$(cd "$1" && pwd); tc=$(cd "$2" && pwd); shift 2
what=${*:-packets fuzz edges sweep many bench real net}
export GOFLAGS=-mod=readonly GOTOOLCHAIN=local GOPROXY=off GOSUMDB=off GOTELEMETRY=off GOPATH=$tc/gopath GOCACHE=$tc/gocache
for b in libllvm clang; do
    "$here/build-blood.sh" "$out/$b" $b >"$out/$b.log" 2>&1 || { cat "$out/$b.log"; exit 1; }
    (cd "$here" && CGO_LDFLAGS="-L$(readlink -f "$out/$b/lib")" go build -p 2 -o "$out/$b/vt" .)
done
# Two back ends, not one twice.
if cmp -s "$out/libllvm/tcp6" "$out/clang/tcp6" || cmp -s "$out/libllvm/lib/libvt_tcp6.a" "$out/clang/lib/libvt_tcp6.a"; then echo "both back ends gave the same code"; exit 1; fi
r=0
for w in $what; do for b in libllvm clang; do
    vt() { "$out/$b/vt" -blood "$out/$b/tcp6" "$@" >"$out/$b-$w.txt" 2>&1 || r=1; sed "s/^/$b: /" "$out/$b-$w.txt"; }
    case $w in
    packets) for s in 1 2; do vt packets $s 100000; done;;
    fuzz) for s in 1 2; do "$out/$b/tcp6" fuzz $s 60000 >"$out/$b-fuzz.txt" 2>&1 || r=1; sed "s/^/$b: /" "$out/$b-fuzz.txt"; done;;
    net) if [ $b = libllvm ]; then vt net 1; else vt net 2; fi;;
    sweep) # Blood with Blood, many seeds: 5 % lost and a relay, for each size of buffer
        for k in 4096 16384 1048576; do for f in "50 20 50 20 0" "10 0 0 5 32"; do
            n=0; for s in $(seq 1 500); do "$out/$b/tcp6" transfer $s 200000 $f $k >"$out/$b-sweep.txt" && n=$((n + 1)) || { r=1; cat "$out/$b-sweep.txt"; }; done
            echo "$b: sweep of 500 seeds, faults $f, buffers $k: $n right"
        done; done;;
    many) for s in 1 2; do vt many $s 2000; done;;
    edges) vt edges;;
    real) vt real;;
    bench) uptime; for k in 1 2 3; do "$out/$b/tcp6" bench 1073741824 | sed "s/^/$b: /"; done
        [ $b = clang ] || for p in 1 1 4; do vt bench 1073741824 $p; done;;
    esac
done; done
exit $r
