# Checks of blood/net/tls

Upstream's `pkg/tls` at v0.0.23 with `vulti.patch`: `reports/net/ios-roots.md`, `reports/net/post-quantum.md`.

- `upstream.sh CHECKOUT SCRATCH`: the copy is upstream's and the patch, nothing else.
- Upstream's own tests over it: in a copy of upstream's v0.0.23, `patch -d pkg/tls -p1 < vulti.patch`, upstream's `package.blood` put back with `deps: [Dep { name: "mlkem", allow_ffi: true }]` and `blood/mlkem` as `pkg/mlkem`; in `workspace.blood` only `std`, `pkg/tls`, `pkg/tls/io`, `pkg/mlkem`, `pkg/verify` (all of it takes 8 GB); `blood test --release tls` (487, and our 5) and `pkg/tls/io` (40).
- `roots-probe/run.sh SCRATCH [host]`: what upstream's `TrustStore.system()` says on iOS.
- `hybrid/`: Go's TLS server against ours with each choice of groups: `go build`, then `../tailcat-peer/loopback.sh hybrid TOOL SCRATCH`, TOOL as in `../tailcat/README.md`. `vector.go.txt` made the vector in `hybrid_tests.blood`.
- `broken.py SCRATCH`: broken copies of the hybrid.
