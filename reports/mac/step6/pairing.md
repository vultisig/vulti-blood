# Step 6: pairing

**An experiment. No cryptographer has read the code that joins the ports; no Swift was written or compiled.** Linux x86-64. Rust `3f6bfc16`.
20 calls of the app as 26 functions: `qrLink`, `qrWithVault`, `qrWithTailcat`, `splitQr`, `readOffer`; `sealDevicePackage`, `openDevicePackage`; `sealUnsyncedNote`, `openUnsyncedNote`; `newPqIdentitySeed`, `ownIdentity`;
`SessionInitiator.init`, `qr`, `finish`; `SessionResponder.init`, `response`, `complete`; `SecureSession.seal`, `open`, `peerIdentity`.
`mac/blood-ffi/pairing_calls.blood`, `parts_pairing.blood` (one function in blood/pairing's namespace, no logic), `schema/17-pairing.toml`. Over blood/pairing, pqid, vaults, share, device, and seal in place of the last two's own
sealing, which only Rust's cryptography can answer (an `extern` service); the two labels are written again here.

## What the app does where the Rust calls back
Each line is in the Rust's order. A step's object is ended with `objectEnd` whatever happened; that is also all there is to do when a key refuses.

| Rust | here |
|---|---|
| `openDevicePackage`, `openUnsyncedNote` | `…Begin` gives the point, `ecdh`, `…Finish` with its answer. No state between |
| `ownIdentity` | `publicKey`, `pqSeed`, then the call |
| `SessionInitiator.init` | `publicKey`, then `sessionInitiatorNew` |
| `SessionInitiator.finish` | `…FinishBegin` (all checks of the response; the initiator is used up), `pqSeed`, `…FinishSign`, `sign`, `…FinishEnd` |
| `SessionResponder.init` | `…NewBegin` (the QR, the pins), `publicKey`, `pqSeed`, `…NewSign`, `sign`, `…NewEnd` |

An error of the provider's is made in Swift: `deviceKey(reason: "device key: …")`, the Rust having put the thrown error's own text (`VultiError`'s, "device key: x" for `deviceKey("x")`) in the reason.
`SecureSession` and the handshake objects are lent to one call at a time. The Rust waits; here a second call at the same moment is told that there is no such object. **The Swift class needs a lock of its own around each**, `seal` and `open` of one session together.

## Results
| | cases | damaged arguments | wrong | traps |
|---|---|---|---|---|
| seed 1, both back ends | 42,077 | 9,649 | 0 | 0 |
| seed 2, both back ends | 41,482 | 9,606 | 0 | 0 |

36 of 36 broken copies caught, each function at least once. Deepest stack 174 KiB of 512. A whole handshake, both ends: 1.8 ms of processor time, 0.4 of it for checking the response a second time (below).

- **Which errors were reached** was counted from the answers of the Rust: every one that these functions can give, a zero drawn for each kind of key and an ML-KEM key that is none in a response that is otherwise right among them.
  **Not reached:** the last counter of a session (2^64 messages; harness/pairing has it), ML-DSA refusing to sign, no random bytes, no slot left.
- **One use:** after each step the same step is asked again and says what the Rust says of a used one; also after a refused response or finish message, a bad seed, and a key that refuses. Pins that do not read leave the initiator as it was, as in the Rust.
- **Counters:** messages both ways, lost, twice, out of order, damaged, cut, one's own; one of 932,000 bytes. After half of all `seal`s the call is made again with a byte too little: the next message is still the Rust's.
  A copy that asks for room after the counter moved, one that never counts and one that counts a message that does not open are all caught.
- A package of exactly 512 KiB, one byte more, and one byte more sealed; JSON written otherwise in seven ways. Routes are carried as they are: an iroh address with its relay is among them.

## Differs from the Rust
1. `pqSeed` is asked for even when `publicKey` gave no point (`ownIdentity`, `SessionResponder.init`); the Rust stops before. The error is the same, unless the seed is refused too.
2. `SessionInitiator.init`: the key is asked for before anything is drawn, not after.
3. `finish` checks the response twice, to ask for the seed only when it is good, as the Rust does. Same bytes, kept in the step.
4. serde_json's words, as everywhere. With no slot left (65,536; a handshake has five at most) a call says the object is not there, and the initiator or responder is used up.
5. The library wipes the QR's text when the initiator ends; the Rust does not.

## What is left in memory
`residue_pairing.c`, 57 patterns worked out by `residue_pairing.py` from one handshake of the case program: the QR's secret, both ephemeral scalars, the ML-KEM seed and message, both shared secrets, the session's keys and what they are made of,
both ML-DSA seeds and their K, the signing randomness; a password, notes, a code, a card's number, a passkey, a note's site, name and device; the scalars and answers of both seals. Both back ends alike.

- While objects live: one copy of what each holds, none on the stack. After all ended, and after each of 12 refusals and abandoned steps: **nothing**.
- `qrWithTailcat` leaves one copy of the QR's text: blood/vaults' text grows by its last part. Not changed. Not looked for: the ephemeral keys' points, ML-DSA's s1 and s2, registers.

## For a cryptographer
1. The device's ECDSA signature is the end of each signed message and nothing else is made of it. blood/pairing runs with an `Identity` that keeps the message and signs with no bytes; `…End` puts the device's signature behind. So a session's keys
   exist before the device has signed, inside the step; its number is given out only by `…End`. A wrong signature is not noticed here, as in the Rust: the other end refuses.
2. **Held:** an initiator the ephemeral scalar and the QR's secret, till `FinishSign`; its QR text till it ends. A responder the QR's secret, x and the ML-KEM seed, till `complete`. A session its two keys. The seed only during a call.
3. If a call traps, what it had lent or taken stays unwiped till the process ends: the same things, and the seed.
## OWNER
- A login's alternate sites do not travel in a device package: `quick_view` keeps them, `DeviceEntryNote` has no field. Ported as it is (blood/device/HARDENING.md has it too).
- `SessionInitiator.qr()` still gives the used QR's text, secret and all, after `finish`, for as long as the object lives.
