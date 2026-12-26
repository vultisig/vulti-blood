# The relay-key crash in tailcat, qualified

2026-12-26, loopback only. This report qualifies one crash for the owner to weigh; **it is not a public issue and names no way to weaponise it** — what
crashes and where, not how to aim it. It was asked for by the coordinating session after the note in `derp.md` ("For the owner", 1). Blood is not the
subject here: the subject is the real tailcat the app links.

## In one line

A DERP relay that sends an all-zero (or any low-order) node key in its greeting makes the app's linked `libtailcat` **panic in a background goroutine
that nothing recovers, which ends the whole process** — a remote denial of service, no secret exposed. Upstream Tailscale has already fixed the root
cause (2026-12-11); the app's pinned tailcat, and tailcat's own `main` today, are both still before that fix.

## For the owner

### Confirmed by running (loopback)

- The pinned Tailscale DERP client the app links (`tailscale.com@v1.105.0-pre…20261118173401`, tailcat v0.8.0 at `b9491c13`) **aborts the process**
  when a relay completes the DERP HTTP upgrade and then sends a server-key frame whose key is 32 zero bytes. A small Go harness drove the real
  `derphttp`/`derp` client (the same packages, same version, from the module cache) at such a relay, in a network namespace with loopback only. The
  process died with `panic: can't seal with zero keys`, exit code 2, at `types/key.NodePrivate.SealTo` (`node.go:138`) ← `derp.(*Client).sendClientKey`
  (`derp_client.go:266`) ← `newClient` ← `derphttp.(*Client).Connect`. The harness is scratch, not committed; it is ~70 lines and needs only the pinned
  modules already on the machine.
- The panic fires while the client seals its own ClientInfo to the relay's key during connect. Had that path not panicked first, the mirror call
  `OpenFrom` on the relay's ServerInfo (`derp_client.go:206`) panics the same way (`can't open with zero keys`). Both are in the key package's own
  guard `if k.IsZero() || p.IsZero() { panic }`.

### Inferred from source (not run through the app binary)

- **Nothing recovers it.** In the app, `libtailcat` reaches the relay through `wgengine/magicsock`, which runs the connect in a goroutine of its own
  (`magicsock/derp.go:457`, `go func(){ dc.Connect(ctx) }()`, started by `goDerpConnect`), and the read loop in another (`go c.runDerpReader`, `:463`).
  Neither has a `recover`. `libtailcat`'s only `recover` is in `guard` (`cmd/libtailcat/main.go:29`), which covers the one goroutine that the app's call
  is on, not magicsock's. magicsock's sole `recover` (`magicsock_linux.go:374`, for the raw-disco receiver) even states in its comment that without it a
  panic there "would take down the" process. So the panic reaches the Go runtime and ends the process. Not driven through `libtailcat.so` itself: a full
  drive needs a crafted address pointing at the bad relay, which was not built. The client-library result above plus the goroutine reading make the
  whole-process end a firm inference, not a certainty.

### Reachability in the shipped app (by reading)

- An address the app accepts carries its own DERP region, and that region round-trips `HostName`, `CertName`, `IPv4`/`IPv6`, `DERPPort` **and
  `InsecureForTests`** (`tailcat/wire.go`, `wireNode`, cbor key `x`). So an attacker who writes a `tc…` address can name their own relay host and set
  `InsecureForTests: true`, which makes the victim's client skip TLS verification altogether — no valid certificate needed. (`CertName: "sha256-raw:…"`
  would also let them pin a self-signed cert.) That is exactly the insecure path the loopback harness used.
- The app filters a received address only by **prefix and length**: Swift `Tailcat.address` (`hasPrefix("tc")`, 1–600 chars) and Kotlin `Tailcat.parse`
  (same). It does not check the region, host, or `InsecureForTests`, and the dial passes the raw address to `tc_client_new` with `derp_map_url` empty, so
  the address's own embedded region is used rather than a trusted map. No filter stands in the way.
- Delivery paths that then dial the address: a scanned pairing / add-device / unlock QR and the share code (the guest dials `locator.tailcat` at the QR
  port, `HostLocator.connect`); and a peer address learned in-session as `tc`/`tcs` and later dialled by automatic sync. The QR and share-code paths take
  the address from whoever the victim scans — an attacker's QR is enough. The in-session path needs an already-paired (so malicious or compromised)
  co-signer, a lower boundary.

### Severity in plain terms

- **Denial of service only.** The crash is a clean `panic` that aborts the Go runtime; it is not memory corruption. It happens before any session is
  established, so **no secret is exposed** and nothing is signed or decrypted. The panic text carries no key bytes.
- **Triggered remotely by attacker-controlled data** (a scanned or relayed address), though the TCP connection itself is one the victim opens to the
  attacker's relay. Effect: the Vulti app process on the victim's device exits. Repeatable while the victim keeps dialling the bad address.

### Version and upstream status

- The app builds `libtailcat` from tailcat **v0.8.0 at `b9491c13`**, whose `go.mod` pins `tailscale.com v1.105.0-pre…20261118173401` (2026-11-18). That
  version's `derp.(*Client).recvServerKey` accepts the greeting key with no validity check (`derp_client.go:193`), so `SealTo` later panics. **Vulnerable.**
- Tailscale upstream **fixed the root cause** in `tailscale/tailscale` commit `c896e0c27a398694b44843ec2c86ec971307eb63` (2026-12-11, "types/key,
  wgengine/magicsock, net/udprelay, derp: reject low-order 25519 keys"): `recvServerKey` and the peer/relay paths now reject low-order keys (the zero key
  included) with an error before `SealTo`. The change was prompted by `golang.org/x/crypto` v0.60.0 making `nacl/box` panic on such keys rather than
  returning zeros.
- **tailcat's own `main` is still before the fix.** Current `main` (`99a15762`, 2026-12-24) pins `tailscale.com …20261208232642` (`8610e7cc`, 2026-12-08),
  which is not an ancestor of the 2026-12-11 fix (checked with `git merge-base`). So tailcat has to bump its `tailscale.com` dependency past `c896e0c2`
  before a `libtailcat` built from it is safe.

### Whose it is to fix

- **Tailscale's**, and already done in `tailscale.com` upstream. tailcat needs to pull that in (bump `tailscale.com`), and the app then rebuilds
  `libtailcat` from a tailcat that has. The app cannot fully fix it in its own code: Go goroutines must recover themselves, and the binding cannot wrap
  magicsock's internal goroutines. As defence in depth the app could refuse a received address whose region carries `InsecureForTests` or a host outside
  its own relay map — that removes the easy reachability even before the dependency is bumped. Blood's own port refuses such a relay (`derp.md`).

## Not escalated

Per the owner's wish, nothing is filed or posted anywhere, and no steps to aim this are written. The owner escalates if they judge it real.
