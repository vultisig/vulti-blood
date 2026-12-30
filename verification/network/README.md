# Blood network verification

Run the parent [runner](../run.sh) from the workspace. The network suite is offline and uses synthetic values. [stage.py](stage.py) extracts the specified declarations from the selected checkout into a temporary package. It changes namespaces so private helpers can be called by the checks. Tailcat's admission prefix is instrumented with a marker and a minimal stand-in for its node. Review the extraction boundaries whenever upstream source changes.

## Offline behavior checks

Blood 0.0.22 and the matching `pkg/verify` passed nine checks. The first two rows use exhaustive state-graph exploration. The others enumerate the stated input domain or exercise boundary cases. Each graph requires `Proved` with the exact state and edge counts. All code paths ran in a test build, with no network or clock capabilities.

| Source under blood/net | What was checked | Scope |
| --- | --- | --- |
| [WireGuard replay](../../blood/net/wireguard/replay.blood) and [QUIC received](../../blood/net/iroh/quic/received.blood) | [Replay model](network_tests.blood) calls the actual receive helpers. Acceptance and resulting window bits, range endpoints, floor and maximum must agree with a reference set. A caller that treats duplicates as accepted must produce a violation. | 256 sets of authenticated packet numbers 60–67, 2,560 transitions. Each edge starts from a canonical replay of the set. Actions include a WireGuard limit check at 68 and an epoch reset. QUIC time is fixed, no ACK-eliciting packets. Additional tests cover window wrap, age cutoffs, range eviction and forgetting. |
| [DERP byte predicates](derp_tests.blood) | Check token characters against visible ASCII minus separators and host characters against ASCII host ranges. A mutation admitting carriage return must fail. | One state, 256 transitions. Every possible byte, excluding surrounding parser logic. |
| [TLS framing](../../blood/net/tls/record.blood) | Header-only classification, error type, partial versus complete and decoded length and content type | All 16,777,216 byte-type and 16-bit length combinations at TLS legacy version 0x0303 with five bytes available. Every allowed positive length with the last byte absent and present at version 0x0000, zero-filled payloads. |
| [Tailcat packet](../../blood/net/tailcat/node.blood) | Exact early returns in the server hello branch through the allowlist check, ending before peer lookup | 3,408 combinations of role, empty/matching/other allowlist, lengths 0–70, message types 0–3 and zero/nonzero final disco-key byte. Empty allowlist intentionally permits any sender through this prefix. The peer has not yet authenticated. |
| [iroh relay](../../blood/net/iroh/relay/client.blood) | [Admission matrix](relay/admission_tests.blood) calls `take_message` with a synthetic client. Only login phases accept confirmation. Only Up emits nonempty packet events. | Nine phase, version and challenge-response combinations × three message codes × lengths 1–39 with zero-filled bodies. Assumes the WebSocket message has been assembled. |
| [iroh queue](../../blood/net/iroh/relay/held.blood) | Capacity, ordered drain, expiration and second drain | 0–66 queued packets across five dial ages around the three-second expiration point. |

[907 package tests](regression.log) passed with Blood 0.0.23 using
[the offline runner](full.sh). The four shared-owner polling adapters in
[admission.blood](../../blood/net/iroh/server/admission.blood) explicitly type
the nested option returned by the mutex. This preserves the difference between
lock contention and an empty poll before both yield an empty public result.
The [server source check](../../checks/net/iroh/server/check-source.sh) also
passed with the patched 0.0.25 compiler. Neither check establishes scheduling
or liveness guarantees.

## Remaining obligations

The following inventory covers the package directories in `blood/net`. A passing check above cannot establish a claim about a complete package or the shipping apps.

| Packages | Open work |
| --- | --- |
| tls, secure | Certificate path and hostname validation, platform trust decisions, key updates, session state, record protection and secret disposal |
| iroh/quic, iroh/relay | Handshake and connection state, stream limits, ACK scheduling, key epochs, retry and migration, relay login binding and framing |
| iroh/datagram, iroh/link, iroh/node, iroh/server, iroh/stream | Peer identity propagation, lifecycle and cancellation, capability ownership, flow control and concurrency |
| tailcat, libtailcat, wireguard, nacl, disco, derp, relaymap, tcaddr, tcp6 | Peer binding through transport, path changes and reconnect, cryptographic operations, transport reassembly, region selection, C interface and resource lifetime |
| bonjour, here, nearby, nearby_apple, road | Discovery trust, local route selection, session binding and cancellation of losing connections |

[Decision 66](../../reports/decisions.md) conditions iroh's app integration on port readiness. The tests here exercise source present in the tree. Establish app reachability separately per platform. The network [build report](../../reports/net/blood-0.0.25.md) describes additional toolchain versions. Repeat checks under each release compiler before attributing results to a binary.
