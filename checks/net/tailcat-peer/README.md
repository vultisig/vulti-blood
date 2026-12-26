# The real tailcat, on loopback, as a test peer

A Go program around tailcat v0.8.0 (commit b9491c13) with a DERP and STUN
server of its own on 127.0.0.1. `go.mod` expects the clone at `../src`
(`/opt/net/tailcat/peer` beside `/opt/net/tailcat/src`); `go.sum` is tailcat's.
Findings: `reports/net/tailcat-wire.md`.

    export GOFLAGS=-mod=readonly GOTOOLCHAIN=local GOPROXY=https://proxy.golang.org GOSUMDB=off \
      GOPATH=/opt/net/tailcat/gopath GOCACHE=/opt/net/tailcat/gocache GOTELEMETRY=off
    cd /opt/net/tailcat/peer
    go build -p 2 -tags "$(cat ../src/build-tags.txt)" -o ../bin/tailcat-peer .
    (cd ../src && CGO_ENABLED=1 go build -p 2 -buildmode=c-shared -tags "$(cat build-tags.txt)" -ldflags "-s -w" -o ../bin/libtailcat.so ./cmd/libtailcat)
    ./run-all.sh ../bin ../run

`loopback.sh CMD` runs CMD as root in a network namespace with loopback only.
Every networked command refuses to start where another interface exists. A
test of another implementation must start both ends under one `loopback.sh`.

- `serve -file F`: relay and server, inner ports 47823 and 47824 echo; F (0600)
  gets the address (a secret), region, and the relay's TLS, plain HTTP and STUN
  ports. Ends with stdin. Add `-plain` to count relayed frames.
- `dial -file F`: the real client, 1 MiB each way.
- `vectors`, `parse`: the address codec (`parse` reads one address a line). No network.
- `selftest [-plain] [-relayed] [-refuse-derp]`, `miniclient`, `miniserver`,
  `stranger`, `hostile CASE`: see the report.
