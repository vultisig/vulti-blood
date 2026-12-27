# The real iroh 1.7.0 against a plain QUIC peer

Rust alone, no Blood yet. It answers what decides the size of an iroh in Blood: does iroh talk to a peer with none of its own QUIC extensions?

```
CARGO_TARGET_DIR=T cargo build --offline --locked --release
checks/net/tailcat-peer/loopback.sh T/release/vn-iroh      # a network namespace with loopback alone; needs root
```

2026-12-26:

```
  iroh accepted: paths 1, bytes 16777216 each way
ok: a plain peer dials iroh 1.7.0
ok: iroh 1.7.0 dials a plain peer
ok: the wrong key is refused: the cryptographic handshake failed: error 48: invalid peer certificate: UnknownIssuer
```

The plain peer is noq with its default transport (no multipath, no NAT traversal), X25519 alone, no session tickets, no server name, raw Ed25519 keys on
both sides. 16 MiB is thousands of packets, more than the 999 after which iroh has changed its keys. `Cargo.lock` is `crates/vulti-net`'s but for this crate's own name.
Not covered: a relay, loss, vulti-net itself (it cannot dial an IP address).

2026-12-27: taken back from before 4d9777ce for decision 64, built anew and run: the same.

## The real relay

iroh-relay 1.7.0 from static.crates.io (SHA-256 `36c60940...e962aa`, as in `Cargo.lock`), unpacked and built with its own lock file:
`cargo build --release --locked --features server --bin iroh-relay`. Then `checks/net/tailcat-peer/loopback.sh python3 -I checks/net/iroh/relay/hello.py RELAY`:

```
ping: HTTP/1.1 200 OK
all three subprotocols -> 101, iroh-relay-v2; then a binary message of 17 bytes, type 0 (the challenge)
iroh-relay-v2 alone    -> the same
iroh-relay-v3 alone    -> 426: this relay is not told its public URLs, so it has no version 3
no subprotocol         -> 400
```
(shortened)
