# Checks of blood/net/tls

Upstream's `pkg/tls` at v0.0.23 with `vulti.patch`: `reports/net/ios-roots.md`.

- `upstream.sh CHECKOUT SCRATCH`: the copy is upstream's and the patch, nothing else.
- Upstream's own tests over it: in a copy of upstream's v0.0.23, `patch -d pkg/tls -p1 < vulti.patch`, upstream's `package.blood` put back, `blood test --release pkg/tls` (527).
- `roots-probe/run.sh SCRATCH [host]`: what upstream's `TrustStore.system()` says on iOS.
