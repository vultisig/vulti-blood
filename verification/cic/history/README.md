# Pairing counter histories

[Blood contracts](session_spec.blood) prove totality and exact next-counter values for two projections of [Session.open and Session.seal](../../../blood/pairing/pairing.blood). The run discharged five receive and four send conditions. On receive, a complete tag (size ≥ 16), successful authentication and room below LAST advance the counter exactly once. On send, successful sealing and room advance it exactly once. Every other case preserves the counter. LAST is 2⁶⁴ − 1. The send relation uses the constant 16 for the size predicate so the receive lemmas specialize to send without an extra length assumption.

[Six kernel-checked theorems](history.proof) quantify over arbitrary sequences satisfying the respective postcondition at every step. There is no bound on history length. A finite history extends with failed steps that preserve the counter.

- `receive_step.monotone` proves nondecrease by induction on distance. `receive_step.success` proves strict progress for an accepted operation.
- `receive_step.no_reuse` and `send_step.no_reuse` prove that after a success at any index i, the counter at i + 1 + d exceeds its value at i for every natural d.
- Both `exhaustion` theorems prove that every suffix starting at LAST stays at LAST.

## Scope

[The stager](stage.py) pins both complete methods by digest, checks the exhaustion guard precedes AEAD and projects the ordered guards and counter assignments. Failure returns the old counter in the projection. The AEAD outcome is an arbitrary Boolean. The source-to-projection correspondence and guard order are inspected by the script, outside the proof kernel. The proof assumes sequential access to one live direction with no reset, cloning, restoration or other writes. It does not establish nonce derivation, key uniqueness, replay resistance of the cryptography, output or error handling, allocation safety, compiled code correctness or cross-session properties.

## Reproduction

From this directory, using the [parent proof toolchain](../run.sh) and a Vulti checkout containing `blood/pairing`, run

```sh
./run.sh "$PROVER_ROOT" ../../..
./run.sh "$PROVER_ROOT" ../../.. --replay
./test.sh ../../..
```

The first command regenerates with the specification and VC locks and rechecks. Replay checks only the stored certificate. Both require strict verification of the two contract headlines and all six named theorems, with the checker’s combined boundary digest pinned separately from the prover's specification lock. See [proof log](history.log) and [strict verdict](history.recheck). The kernel permits Classical.choice, Quot.sound and propext.

The separate [runtime test](exhaustion_tests.blood) uses Blood 0.0.23 #219fa5d2 via BLOOD_NET. In a temporary copy, a real in-memory session accepts the final permitted message, rejects three retries on both exhausted counters and still communicates in the other direction. [Test result](test.log).
