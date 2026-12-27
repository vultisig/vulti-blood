#!/bin/sh
# The rules of HTTPS_PROXY and NO_PROXY against Go's own (golang.org/x/net/http/httpproxy), on cases made at random:
#   run.sh SCRATCH TAILCAT [CASES]      TAILCAT as in ../tcaddr/run.sh, with peer/ from ../tailcat-peer. Both back ends, two seeds, no network.
set -eu
here=$(cd "$(dirname "$0")" && pwd); mkdir -p "$1"; out=$(cd "$1" && pwd); tc=$(cd "$2" && pwd); n=${3:-200000}
mkdir -p "$tc/peer/proxyrules"; cp "$here/main.go" "$tc/peer/proxyrules/"
(export GOFLAGS=-mod=readonly GOTOOLCHAIN=local GOPROXY=off GOSUMDB=off GOTELEMETRY=off GOPATH="$tc/gopath" GOCACHE="$tc/gocache"
 cd "$tc/peer" && go build -o "$out/go" ./proxyrules)
for s in 1 2; do "$out/go" $s "$n" >"$out/$s.txt"; done
"$here/../tailcat/stage.sh" "$out/ws"
cp "$here/inside.blood" "$out/ws/blood/net/libtailcat/"
rm -rf "$out/ws/checks"; mkdir -p "$out/ws/checks/net/proxy"; cp "$here/main.blood" "$here/package.blood" "$out/ws/checks/net/proxy/"
echo 'Workspace { members: ["blood/xchacha", "blood/mlkem", "blood/net/*", "checks/net/proxy"] }' >"$out/ws/workspace.blood"
r=0
for b in ${VN_BACK_ENDS:-libllvm clang}; do
    (cd "$out/ws" && BLOOD_RELEASE_CC=$b blood --db "$out/db-$b" build proxyrules.main.main --release -o "$out/$b")
    for s in 1 2; do printf '%s, seed %s: ' $b $s; "$out/$b" "$out/$s.txt" || r=1; done
done
exit $r
