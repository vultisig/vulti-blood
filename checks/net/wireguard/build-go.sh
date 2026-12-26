#!/bin/sh
# Builds the harness as a test program: build-go.sh SCRATCH TAILCAT. TAILCAT is the folder with
# gopath and gocache (reports/net/tailcat-wire.md). Nothing is downloaded.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$1/go"; go=$(cd "$1/go" && pwd); tc=$(cd "$2" && pwd)
export GOFLAGS=-mod=readonly GOTOOLCHAIN=local GOPROXY=off GOSUMDB=off GOTELEMETRY=off GOPATH=$tc/gopath GOCACHE=$tc/gocache
rm -rf "$go/wireguard-go" "$go/harness"
cp -r "$tc/gopath/pkg/mod/github.com/tailscale/wireguard-go@v0.0.0-20261117232807-a1800e9c5305" "$go/wireguard-go"
chmod -R u+w "$go/wireguard-go"
cp -r "$here/harness" "$go/harness"
cp "$here/harness/hooks/zz_vulti_hooks.go" "$go/wireguard-go/device/"
cd "$go/harness" && go vet . && go test -p 2 -c -o "$go/vn.test" .
