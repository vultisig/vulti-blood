# TLS protected flight: six helper functions with the text of Blood 0.0.23, and a step model

<!-- scope:begin -->
**What this is a proof of.**

- **Of:** Six functions cut from `blood/net/tls`, with key fields replaced by integers in the types; 21 declarations must be the same text as upstream Blood `pkg/tls` at f3fc22cb. `step` is a model written for the proof. The original here is upstream Blood, not the Rust or Swift.
- **Shows:** The six functions meet their tables. In the step model, a peer is verified only after a valid CertificateVerify and then a valid Finished, in that order.
- **Assumes:** `valid` is one input that stands for framing, parsing, trust, the signature and the Finished check. The history theorems assume that the sequence obeys the step rule. That the dispatch code follows the model is not proved.
- **Does not show:** That the client refuses an unauthenticated peer, that any signature, certificate or MAC is checked, or anything about the parts of these files that differ from upstream.
<!-- scope:end -->

The client in [Vulti](../../../blood/net/tls/handshake/wire.blood) and [Blood v0.0.23](https://github.com/anomalyco/blood/blob/f3fc22cb0beab5bef698feaf274a7d472deb61af/pkg/tls/handshake/wire.blood) shares the same protected-flight dispatch declarations. [Staging](stage.py) reads the original Git objects and requires exact declaration equality and the [pinned file digests](pins.json) on both sides. All four complete files have other changes in Vulti.

## What is checked

The [proof log](evidence/tls_state.log) records 60 receipts. Nine total contracts contribute 54 verification conditions, and six [history theorems](state.proof) cover arbitrary sequences. [Independent strict replay](evidence/tls_state.recheck) checks all 15 named results. Both modular calls are proved in the same bundle.

Six function bodies, cut at staging and equal as text to upstream, are checked against types whose key fields are replaced by integers. The state, scheme and message tags below are real Blood declarations.

| Function | Contract |
| --- | --- |
| hs_takes | Every byte and both request flags. EncryptedExtensions takes 8, Certificate takes 11 or one optional 13, CertificateVerify takes 15 and Finished takes 20. |
| hs_phase | Exact reported phase for every protected-flight wait. |
| hs_waiting | Exact suspended state with the same flight and leaf payloads under the projections below. |
| hs_verified | CertificateVerify becomes Finished, recording the supplied signature scheme while preserving key references, expiration and chain length. Other waits preserve their variant and payload. |
| hs_idle | Increment below 32. Otherwise return UnexpectedMessage without mutation. |
| hs_once | Set an unseen flag. A duplicate returns IllegalParameter and leaves the flag set. |

The two CertificateVerify [adapters](adapter.blood) have the same postcondition on the fields that Finished observes. The split path calls hs_verified. The joined path uses the constructor extracted from hs_flight_messages, with an empty buffer represented by zero. Given the same verified scheme, chain length and expiry, both reach Finished with exactly those values. The original paths intentionally differ in storage of the key.

## Sequence model

The one-message adapter calls the actual hs_takes. Its state numbers are 0 for EncryptedExtensions, 1 for Certificate, 2 for Certificate after a request, 3 for CertificateVerify, 4 for Finished, 5 for peer verified and 6 for failure. Verification of the peer ends this modeled flight. Further inputs leave either terminal state unchanged. A coalesced certificate and signature correspond to successive logical messages.

The postcondition implies monotonic progress, absorbing failure and success, and at most one accepted CertificateRequest. In the step model, over every prefix starting before signature verification, no peer is verified without a valid type 15 at state 3; validity is an input, and the dispatch loop is not shown to follow the model. Over every prefix starting before peer verification, a valid type 20 at state 4 is also necessary.

The [postconditions](state_spec.blood) assume a complete message and an external validity result covering the relevant framing, parsing, trust, signature or Finished checks. The proofs cover ordering and state effects conditional on that result. Staging compares the full dispatchers hs_flight_message and hs_flight_messages and the CertificateRequest handler against upstream, but does not translate their full loops or calls into proof terms. The adapter's correspondence to those dispatchers is reviewed manually. The terminal states model completion and error outside the wait enum.

Leaf key bytes and key descriptors are represented by separate opaque integer identifiers. Flight, HelloPlan and HelloSent use opaque identifiers. The HandshakeState projection erases its linear qualifier because this producer rejects linear enums. The proof covers value propagation. It does not prove linear ownership, secret erasure, key contents, parser equivalence, cryptographic checks or compiler correctness.

## Runtime comparison

[The runtime check](test.sh) runs all 84 tests from the pinned upstream handshake_tests.blood file in two disposable workspaces. [Both passed](test.log). This includes split and coalesced CertificateVerify, invalid signatures, rejected chains, malformed requests, Finished boundaries and recorded handshakes. For the Vulti variant only, the script supplies zero initialization in three HelloPlan fixtures for the added fresh field and three TrafficState fixtures for exporter. No assertion is changed. Both test workspaces include the upstream verify test dependency. No production source is edited.

From this directory, set BLOOD_SRC to a Git clone containing the pinned revision. It defaults to ~/Dev/Vulti/blood-fork. BLOOD_NET can override the Blood v0.0.23 test executable. Replay uses the stored certificate and stock checker.

```sh
./run.sh "$PROVER_ROOT" ../../..
./run.sh "$PROVER_ROOT" ../../.. --replay
./test.sh ../../..
```
