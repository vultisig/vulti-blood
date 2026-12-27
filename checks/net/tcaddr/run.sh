#!/bin/sh
# The address codec against tailcat's own (in Go):
#   run.sh SCRATCH TAILCAT [ROUNDS]
# TAILCAT: a folder with tailcat's clone in src, gopath and gocache
# (reports/net/tailcat-wire.md). Both back ends, two seeds, no network. `blood`
# and `go` on PATH.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$1" && out=$(cd "$1" && pwd); tc=$(cd "$2" && pwd); rounds=${3:-60000}
backs=${VN_BACK_ENDS:-libllvm clang}
export GOFLAGS=-mod=readonly GOTOOLCHAIN=local GOPROXY=off GOSUMDB=off GOTELEMETRY=off GOPATH=$tc/gopath GOCACHE=$tc/gocache
src=${VN_SRC:-$here/../../../blood/net/tcaddr}
mkdir -p "$tc/tcaddr" && cp "$here"/*.go "$here"/go.mod "$here"/go.sum "$tc/tcaddr/"
for b in $backs; do
    mkdir -p "$out/$b"
    (cd "$src" && BLOOD_CACHE_DIR="$out/$b/cache" BLOOD_RELEASE_CC=$b blood --db "$out/$b/db" build tcaddr --release --emit staticlib -o "$out/$b/libvn_tcaddr.a") >"$out/$b/log" 2>&1 || { cat "$out/$b/log"; exit 1; }
    # Go does not see that a library changed: each has a folder named after what is in it.
    lib=$out/$b/$(sha256sum "$out/$b/libvn_tcaddr.a" | cut -c1-16); mkdir -p "$lib"; cp "$out/$b/libvn_tcaddr.a" "$lib/"
    (cd "$tc/tcaddr" && CGO_LDFLAGS="-L$lib" go build -p 2 -tags "$(cat ../src/build-tags.txt)" -o "$out/$b/vn-tcaddr" .)
done
r=0
for b in $backs; do for s in 1 2; do "$out/$b/vn-tcaddr" $s "$rounds" >"$out/$b/$s.txt" || r=1; sed "s/^/$b: /" "$out/$b/$s.txt"; done; done
exit $r
