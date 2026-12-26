#!/bin/sh
# Builds the library with one back end and the Go harness on it:
#   build.sh OUT BACK_END [blood/net]   gives OUT/vd-derp and OUT/derp-tool
# TAILCAT: the folder with tailcat's gopath and gocache (reports/net/tailcat-wire.md).
set -eu
here=$(cd "$(dirname "$0")" && pwd); tc=${TAILCAT:-/opt/net/tailcat}
lib=$("$here/build-blood.sh" "$@")
export GOFLAGS=-mod=readonly GOTOOLCHAIN=local GOPROXY=off GOSUMDB=off GOTELEMETRY=off GOPATH=$tc/gopath GOCACHE=${VN_GOCACHE:-$tc/gocache}
cd "$here" && CGO_LDFLAGS="-L$lib" go build -p 2 -tags "$(cat "$tc/src/build-tags.txt")" -o "$1/vd-derp" .
