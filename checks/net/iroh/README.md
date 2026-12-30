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

## The QUIC in Blood

`blood/net/iroh/quic` is bquic's engine and its TLS (`blood/net/iroh/THIRD-PARTY.md`), so far with only what 0.0.23 and our `tls` need: no raw public keys yet, so it cannot talk to iroh.
`stage.sh W UPSTREAM` makes a workspace of it, then `blood test --release bquic` there. `changes.sh BQUIC` shows every line we changed.

2026-12-27, upstream's Blood 0.0.23, x86-64, libllvm, over `blood/net/tls`: **574 of 574 of bquic's own tests, 0 refused**, 24 s. In 4 of its test files a value is bound to a name before it is changed, as 0.0.23 wants it (9 definitions were refused); what they check is the same. Not run: the other back end, its programs against other QUICs.

The numbers above are from before raw keys. Since then (`reports/net/iroh/stage-1.md`): 589 of 589, `live.sh BLOOD_TOOL RUST` with the real iroh 7 of 7 (run it by `checks/net/tailcat-peer/loopback.sh`), `relay-live.sh BLOOD_TOOL RUST RELAY` 8 of 8, `relay-tls.sh` 12 of 12 and `relay-lost.sh` 12 of 12 (the same three arguments, by loopback.sh too), `broken.py BLOOD DB W` 68 of 68 in 2 minutes, `exporter/run.sh BLOOD_TOOL RUST GO` 24 of 24, and `speed.py`.

## Offline node tests

The connection book in `blood/net/iroh/node` is standalone. Use a Blood 0.0.25 environment with its matching std store and a cache outside the checkout.
Run the following from the repository root.

```sh
(cd blood/net/iroh/node && blood test && blood test --release)
python3 checks/net/iroh/node-contract.py
python3 checks/net/iroh/node-broken.py
```

The cases use node handles, connection tickets, waiters and a synthetic
worker. The worker adapter disposes of streams on `shut`. For the contract
see [node lifecycle](../../../reports/net/iroh/node.md).
The contract script checks 14 non-key declarations against the held road
interface without applying it. No app build, packets, sockets, relays,
key material or vaults are needed. The tests do not establish compatibility with a live endpoint.

## Isolated stream adapter

Run with the 0.0.25 compiler and matching store, with TMPDIR and
BLOOD_CACHE_DIR outside the checkout.

```sh
bash checks/net/iroh/stream/run.sh
bash checks/net/iroh/stream/run.sh --release
```

Each run creates and prints a fresh temporary workspace. It compares the
five connection methods and four event variants against the existing
bquic source. The synthetic connection uses the real stream identifiers.
The two-app loopback moves application bytes through the unmodified
bquic send buffer, byte ranges and reassembly code. Offers, delivery,
acknowledgements and EOF are simulated. The temporary copy is retained
for inspection. No real QUIC connection, endpoint or relay runs.
See [the adapter report](../../../reports/net/iroh/node.md#two-app-offline-loopback).

## Check the real stream dependencies on Linux

Activate the 0.0.25 fork with its own std store, set TMPDIR and
BLOOD_CACHE_DIR outside the checkout, then run the following with a
local Blood checkout containing f81cf33e.

```sh
bash checks/net/iroh/stream/check-source.sh /path/to/blood
```

This runs an offline `blood check` of the stream package against the
repository's actual bquic, node, TLS and ML-KEM packages. It stages
a temporary workspace and redirects bquic's test-only `verify` dependency
to the copy from the pinned compiler revision. It uses no stand-in
connection. The workspace path is printed and retained. The check does
not build, link or execute a transport.

## Link and run the offline stream smoke test

Use the same local toolchain and paths as the source check.

```sh
bash checks/net/iroh/stream/check-source.sh /path/to/blood --smoke
```

This optional mode compiles a Linux development executable with debug
symbols. It adds a fixture helper to the staged bquic namespace because
stream identifier fields are private. It uses the real stream and event
types, registers incoming and outgoing routes, dispatches two local
bytes, requests finish and tears down both tickets. There is no connection,
socket, identity or packet exchange. The staged binary is `iroh-smoke`
in the printed workspace.

## Offline relay wire fixtures

Run `checks/net/iroh/relay/offline.sh` or add `--release` under patched
Blood 0.0.25. The check stages the existing URL and frame sources with
three tests from `blood/net/iroh/relay/relay_tests.blood` in a disposable
directory. It reads the 32 opaque bytes in the published vector directly
from its hex literal. No identity derivation, login or socket is needed.

The examples from iroh-base and iroh-relay 1.7.0 check canonical URLs,
control messages, packet and segmented packet offsets, and the exact
outgoing packet header and payload. The negative case covers all 256
tags with 40 lengths and three fill bytes, plus empty and denied inputs.
These are byte-level compatibility checks. They do not exercise live
QUIC, authentication, WebSocket upgrade, relay delivery or discovery.

Patched Linux Blood 0.0.25 passed 3/3 in both native modes. A debug
trace recorded no socket, bind, connect, sendto or recvfrom calls.

## Offline QUIC wire fixtures

Run `checks/net/iroh/wire.sh /path/to/blood` with or without `--release`.
The script uses the local fork's pinned f81cf33e verify package and
copies the vendored frame, packet number, stream ID, varint and error
fixtures unchanged. Its disposable workspace includes the alert names
and codes required by the error formatter. The initial isolated check
missed that formatter and packet number decoding. Both are staged now.

Coverage includes RFC 9000 frame layout, packet number recovery,
integer examples, stream IDs and transport errors, RFC 9221 DATAGRAM
layout, truncated frames, and seeded round trips. The fixtures exercise
plaintext formats in isolation. No peer, protected packet, negotiation,
login, live relay or app backend is involved.

Patched Linux Blood 0.0.25 passed 35/35 cases in native debug and
release. The debug trace recorded no IPv4 or IPv6 sockets. Staging
attempted local Unix socket lookups for the name service cache.

## The app's calls

`app/` tries `blood/net/iroh/app` against the released app's own library; numbers in `reports/net/iroh/app.md`. Everything that runs goes through `checks/net/tailcat-peer/loopback.sh`, in an empty folder.

```sh
app/released.sh VULTI OUT                          # VULTI: a checkout of vultisig/vulti at 3f6bfc16, only read
app/stage.py WORKSPACE                             # then `blood pkg fetch` and `blood build iroh_check.main.main --release -o IROH_CHECK` there
# The part `given_up` wants PEER=T/release/vn-iroh (above), and says so without it.
app/app.py IROH_CHECK LIBVULTI_NET IROH_RELAY      # IROH_CHECK-silent, -wrong and -eager beside it: stage.py's other workspaces
app/broken.py BLOOD FOLDER LIBVULTI_NET IROH_RELAY # STRANGERS=IROH_CHECK; not by loopback.sh, it does that itself
app/speed.py, app/secrets.py
app/bad.py IROH_CHECK LIBVULTI_NET IROH_RELAY far   # or slow, crawl, lossy, cut, hole
app/public.py IROH_CHECK LIBVULTI_NET               # iroh's public relays: a few runs, never in a loop, and not by loopback.sh
road/run.sh ROAD GO_FOLDER IROH_RELAY FOLDER second   # ROAD: stage.py WORKSPACE road
```
