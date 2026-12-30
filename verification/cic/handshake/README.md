# Handshake decisions: the port against upstream code and three hand-written summaries

<!-- scope:begin -->
**What this is a proof of.**

- **Of:** Three kinds. (1) First-byte tables and the server dispatch, cut from `blood/net/iroh/quic/tls/{client,server}.blood` and compared with stored excerpts of upstream bquic (`originals/sources.json`, pinned by SHA-256; `origins.py` re-derives them from the five trees and is not part of the run). (2) `iroh_pin`/`rust_pin`, `tls_peer`/`old_tls_peer`, `tailcat_hello`/`go_hello`: both sides written by hand in `stage.py`; `tls_peer` and `old_tls_peer` are the same text. (3) Seven further summaries written by hand, with history theorems over them.
- **Shows:** For (1): the port's dispatch equals upstream's on the four phases they share. For (2) and (3): the hand-written summaries have the stated outputs, and two summaries with the same postcondition agree.
- **Assumes:** For (2) and (3), that each summary says what the real code does. Every signature, certificate and key check is a Boolean input shared by both sides. `rust_pin` equates Rust's "DNS name decodes" with Blood's "expected key present".
- **Does not show:** That the Blood handshake accepts the same peers as iroh, Blood TLS or Go's tailcat. No differential run exists for this bundle.
<!-- scope:end -->

[Blood contracts](handshake_spec.blood) discharged 134 conditions over 18 targets. [Eight additional theorems](handshake.proof) cover three cross-implementation comparisons and five history properties. The strongest direct comparison is the bquic server’s message-type decision. It runs the original and ported match expressions on the same symbolic byte for every shared phase. The other equivalences compare projections onto acceptance decisions.

## What matches the originals

| Upstream | Comparison and scope |
| --- | --- |
| [bquic fe89e484](https://github.com/deepso7/bquic/tree/fe89e48440800beaf375b17074bf560dd1ab2761/pkg/bquic) | `server_dispatch_parity` proves agreement for ClientHello, Finished, Complete and Failed. The port adds ClientKey and ClientProof. Their expected bytes are 11 and 15, both at Handshake level. The original client `expects` and `reading_level` functions match byte for byte and are proved against explicit message and level tables. Staging erases unused payloads and fields. These are first-byte decisions, assuming a new message at the appropriate level. |
| [Blood v0.0.23](https://github.com/anomalyco/blood/tree/f3fc22cb0beab5bef698feaf274a7d472deb61af/pkg/tls) | `tls_peer.parity` shows that the two summaries, which are the same text, accept alike if the certificate signature scheme is present, the supplied Finished comparison succeeds and no trailing bytes remain. The stager checks `hs_check_finished` is identical and `hs_on_finished_inner` differs only by retaining the certificate chain. The proof abstracts the comparison result and does not establish equivalence of the returned objects. |
| [iroh 1.7.0](https://github.com/n0-computer/iroh/blob/21eba9a79aacee3542db5ca2e820c8414e36f26f/iroh/src/tls/verifier.rs) | `iroh_pin.parity` compares the Rust server-certificate decision with the Blood client’s raw-key check. The two use different decision orders. Both require one entry, a 44-byte Ed25519 SPKI with the expected prefix, an available expected identity and matching key bytes. The model equates Rust DNS-name decoding success with availability of the expected key. It assumes a parsed end entity and represents whole-SPKI equality by length, prefix and key equality. Parsing, identity lookup, signature verification and error codes remain outside. |
| [Go Tailcat v0.8.0](https://github.com/tailscale/tailcat/tree/b9491c13c63925af4119aca70bd21b1691ff3d5b) | `tailcat_hello.parity` compares the first admission decision for a server receiving an identified meow ping. Both require at least 4 + 1 + 32 + 32 bytes, a nonzero disco key and permission. The relay supplies the source identity. The Go callback must implement the same list policy, with an empty list allowing everyone. The calculation uses the two raw widths from [Tailscale 6a92f86a](https://github.com/tailscale/tailscale/tree/6a92f86aceb2/types/key). |

Go returns early for an existing client and can suppress concurrent pending callbacks. Blood checks its static list before looking up the peer. Those cases, peer eviction and actual tunnel establishment are outside the Go comparison. The separate `tailcat_welcome` contract checks the Blood resource policy for known peers and for adding a tunnel below or at the 256-peer cap.

## Additional implementation properties

The byte-identical bquic server Finished handler is projected onto length and comparison success. The client Finished handler differs by the raw-proof branch. Staging checks the remaining source is identical. Its projected success requires a matching length and Finished, successful intermediate operations, a leaf, parameters, and a scheme or resumption. The hash length is bounded by 64. No proof compares the extra raw response or secret bytes.

The history theorems quantify over arbitrary sequences satisfying each indicated postcondition. On repeated `take_receive_secret` calls an empty slot stays empty, and any complete take empties the slot permanently in the absence of refills. The separate release decision requires both completion and presence. A client initially disconnected stays disconnected if completion and parameter acceptance never coincide. In Vulti’s native `secure.Channel.verdict` wrapper, a closed channel stays closed and rejecting a pending verdict permanently closes that verdict sequence. Phase 0 means Over, 1 Judging and 2 Open. No upstream counterpart is assumed for this wrapper. The histories exclude other operations that change the modeled state.

## Reproduce

Run from this directory using the [proof build](../run.sh).

```sh
./run.sh "$PROVER_ROOT" ../../..
./run.sh "$PROVER_ROOT" ../../.. --replay
python3 origins.py "$UPSTREAM_TREES"
```

The first command checks local function pins, regenerates the bundle against the specification and VC locks, then independently checks all 26 named results. Replay checks the stored certificate alone. See the [proof log](handshake.log) and [strict verdict](handshake.recheck). The source audit is independent. Supply the five revision trees in subdirectories named `blood`, `bquic`, `iroh-1.7.0` (unpacked crate), `tailcat` and `tailscale`. The audit re-extracts the [manifest](originals/sources.json), including 12 file hashes and 16 declaration hashes. The manifest retains changed excerpts and the relevant part of Go’s admission callback. See licenses under [originals](originals).

[Staging](stage.py) checks the [local declarations](functions.json) and original excerpts before constructing proof targets. The source mapping, manual scalar projections, compiler frontend, BIR translation and specification elaboration are trusted. The checker permits Classical.choice, propext and Quot.sound. The certificate covers neither whole-protocol equivalence nor compiled executables, cryptographic security, concurrency or side channels.
