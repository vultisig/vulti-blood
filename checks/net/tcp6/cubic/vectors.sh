#!/bin/sh
# What gVisor's own cubic.go does with windows made at random, as rows for blood/net/tcp6/cubic_tests.blood.
# vectors.sh SCRATCH TAILCAT ROWS SEED ...   `go` on PATH; TAILCAT as for ../run.sh. No downloads.
set -eu
here=$(cd "$(dirname "$0")" && pwd); mkdir -p "$1"; out=$(cd "$1" && pwd); tc=$(cd "$2" && pwd); rows=$3; shift 3
export GOFLAGS=-mod=readonly GOTOOLCHAIN=local GOPROXY=off GOSUMDB=off GOTELEMETRY=off GOPATH=$tc/gopath GOCACHE=$tc/gocache
g=$(cd "$here/.." && go list -m -f '{{.Dir}}' gvisor.dev/gvisor)/pkg/tcpip/transport/tcp
cp "$here/../go.mod" "$here/../go.sum" "$out"; cp "$here/stub.go.txt" "$out/main.go"
sed 's/^package tcp$/package main/' "$g/cubic.go" >"$out/cubic.go"
{ printf 'package main\n\nimport (\n\t"time"\n\n\t"gvisor.dev/gvisor/pkg/tcpip"\n\t"gvisor.dev/gvisor/pkg/tcpip/seqnum"\n)\n\n'; sed -n '/^type TCPCubicState struct/,/^}/p' "$g/state.go"; } >"$out/state.go"
cd "$out"; go build -o vectors .
for s in "$@"; do ./vectors "$s" "$rows"; echo; done
