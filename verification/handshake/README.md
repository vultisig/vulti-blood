# In-memory authenticated channel checks

Run [run.sh](run.sh) from the workspace with a local Blood clone in `BLOOD_SRC`, a Vulti port checkout in `VULTI_ROOT` and the Blood 0.0.23 executable in `BLOOD_NET`. The Vulti checkout defaults to the repository root; the other two must be set. The [recorded run](run.log) uses compiler 219fa5d2, upstream verify and cbor packages at f3fc22cb0beab5bef698feaf274a7d472deb61af, and the build43 working tree at b992abfd.

The runner uses a temporary workspace, redirects dependencies to the local copies, adds test dependencies and excludes two CLI entry files from derp and tcp6. The transport and pairing implementations are unchanged. All endpoints, keys, clocks and messages are fixtures. The runner uses no sockets, public relays or real vaults. It disables cached verdicts and requires eight tests executed and passed.

## Six finite checks

Each test requires Blood's exact `Proved` verdict with the graph size below. A transition calls the real Blood functions in their own packages. Each model except the delivery graph treats one complete scenario as one transition from idle. Every terminal outcome has a reset edge to idle, with all secrets and state discarded. The verifier exhausts these finite choices. It does not explore arbitrary execution schedules inside a handshake.

| Check | States | Edges | Required behavior |
| --- | ---: | ---: | --- |
| [Pairing](pair_tests.blood) | 8 | 103 | All six session purposes, with four allowlist choices independently on each side. A valid list includes the expected peer after an unrelated pin. Empty, unrelated and mismatched post-quantum pins must yield UnknownDevice. Six accepted sessions must agree on reciprocal pins, purpose, ID and six-character confirmation code, then carry ordered messages in both directions. |
| [Paired message delivery](pair_tests.blood) | 9 | 72 | Two sealed messages in each direction in a pinned Sync session. All pairs of receive positions 0–2 and all four ciphertexts to either receiver. Only the correct next message may open. Reflection, reordering and replay must yield Decrypt and preserve both counters. Each edge reconstructs the canonical valid prefix. |
| [TLS relay](tls_tests.blood) | 3 | 34 | Combinations of matching hostname, trusted root and in-date leaf at four server chunk sizes. Valid cases exchange 100,000 bytes each way and reject post-close sends. All other combinations require a certificate error. |
| [QUIC raw-key handshake](quic_tests.blood) | 3 | 10 | A correct or different pinned server key at four fragment sizes. Wrong identity must fail before client completion. Valid cases require matching handshake secrets, server receive-secret withholding before client proof, the expected client identity and matching 1-RTT secrets. This is the iroh QUIC TLS layer. |
| [WireGuard tunnel](wireguard_tests.blood) | 3 | 10 | Independent expected or wrong public keys at each side and expected or wrong shared key. Only the matching case may establish a tunnel and deliver packets. Repeating the reply must deliver just once. |
| [Tailcat](tailcat_tests.blood) | 4 | 9 | Three allowlists and two shared-key choices through a simulated DERP hub. An excluded client stays unanswered. An admitted client with a different shared key can receive a hello but obtains no application connection. Allowed matching peers echo a payload through the tunnel and TCP stack. Observations use a bounded simulated clock. |

## Additional checks and limits

The pairing negative control deliberately substitutes a permissive list on the responder and requires a `Violated` result. A separate test enumerates all 36 ordered pairs of purposes. Different purposes reuse the same deterministic fixture entropy to hold the session ID constant. Equal purposes use independent fixture sessions. In both cases ciphertext must be rejected across sessions and correct subsequent traffic must still open in each direction. The test uses synthetic identities exclusively.

The models call the pairing, TLS, QUIC, WireGuard and Tailcat packages separately. No conclusion follows about production composition, user confirmation, first-contact trust, the OS certificate evaluator, real devices, the network scheduler, arbitrary packet content, cryptographic strength, timing, memory erasure or native code. These are finite implementation checks, separate from Blood pCIC function certificates.
