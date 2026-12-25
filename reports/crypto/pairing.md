# pairing.rs in Blood (experiment, 2026-12-25)

## State

**SLOW (decision 13): correct and checked, but 6 of 20 operations take longer
than the Rust, up to 1.35 times: reading an offer, a roster's fingerprint and
the JSON of a purpose. The handshake is under Rust's time now (0.67 to 0.80). What is left is in shared primitives ("Speed against Rust").**
All of vulti-core's `pairing.rs` (vultisig/vulti 3f6bfc16) is in
Blood 0.0.22: identities, offers and their QR texts, the three-step handshake
(P-384 and ML-KEM-768 under the QR's secret, ECDSA and ML-DSA-65 signatures),
the session, the roster. Linux x86-64 only.

- Against the real module: **0 mismatches in 6,011,175 comparisons** on two
  seeds (3,005,971 and 3,005,204), 1,252,840 of them refusals.
- The core's six pinned outputs of a handshake (`tests/hash_pins.rs`
  `pairing`: response, finish, code, a message each way, the roster's digits)
  are reproduced by Blood.
- 33 broken copies, all caught. The first round found a gap in the harness
  (the order of the checks), closed by a new test.
- Machine code read and watched for branches and addresses that depend on a
  secret; what is left in memory measured; speed measured.
- Blood's own tests: 10 of 10, dev and `--release`.

Nothing here ships and nothing is production ready: no cryptographer has
reviewed it.

**Open**
- Speed: the rest waits for `blood/p384` (through `blood/shares`); then resync
  and measure.
- The initiator's ephemeral scalar stays on the stack ("What is left"). It
  waits for the compiler (`reports/decisions.md`, 11).
- arm64 was not built, and its machine code not read.
- Rust's `Debug` of a `Pin`, `Session` parts and `Roster` is not ported; that
  of an `Offer` is, and compared.

**For the owner** (nothing was changed; the port does what Rust does)
1. **The Rust leaves a session's keys on the stack**, whole, in both
   directions, after the session is dropped, and with them the ECDH secret
   and the QR's secret; the responder also the ML-KEM seed, the initiator its
   ephemeral scalar and the secret K of its expanded ML-DSA key. Seen in this harness's release build (opt-level 3, LTO,
   x86-64) in 3 of 3 runs on each side. Who can read the process's memory
   afterwards and recorded the traffic can open that session. Some of the
   copies may come from this harness moving the values on, as an app would
   too; which line makes which was not traced, and the shipped builds were not
   looked at. The core's own wipe tests (`protocol_wipes.rs`) look at the heap
   only, where nothing was found here either; `stack_wipe.rs` does not cover
   pairing.
2. Nothing else in `pairing.rs` looked wrong.

## Building on it

- Package `blood/pairing`, namespace `pairing`. Copy every file but
  `package.blood`, `seam.blood`, `seam_state.blood` and
  `pairing_tests.blood`, and put your package's name in front of `pairing.`,
  by a `sync-copies.sh` with `--check` as here. It holds copies of
  `blood/shares` (`pairing.shares`), `blood/pqid` with `blood/mldsa`
  (`pairing.pqid`) and `blood/mlkem` (`pairing.mlkem`): use those, a second
  copy beside them would be other types. P-256
  (`pairing.shares.p256`) and ML-DSA are copied from `blood/p256` and
  `blood/mldsa` themselves: the copies in `blood/shares` and `blood/pqid` are
  older.
- `long.blood` is in the namespace of the copied P-256 group: copy it too.
- `Offer`, `Initiator`, `Responder`, `Session` and `SoftwareIdentity` are
  linear: hand them on or `release` them. `Initiator.finish` and
  `Responder.complete` take theirs, as in Rust, and release it when they fail.
- Random bytes: `needs { pairing.shares.Vc }`, asked for in Rust's order and
  sizes. The device's keys (Rust's `trait IdentityKey`): the service
  `pairing.Identity`; its refusals come back as `Error.Identity { code }`.
  `pairing.Software` is Rust's `SoftwareIdentity`, for tests only.
- An `Identity`'s signature may take 256 bytes at most (DER takes 72). Rust
  has no such limit. Plaintexts from `Session.open` are the caller's to wipe.

## What was written

| File | Lines | |
|---|---|---|
| `pairing.blood` | 997 | the module |
| `long.blood` | 20 | one more form of a P-256 key, and whether two are the same |
| `seam.blood`, `seam_state.blood` | 466 | 11 C functions for the harness; the state of a handshake as bytes, which only the harness needs |
| `pairing_tests.blood` | 332 | 10 tests: the Rust tests of `pairing.rs`, `tests/pairing.rs` and `tests/pairing_v3.rs` that need no other module |
| `harness-pairing/` | about 2,100 | reference, tests, tools |

Not carried over: `vault_setup_over_paired_sessions` (it is sharing's flow
inside sessions) and the check of libcrux against a second ML-DSA.

Kept exactly, each a case of its own in the tests: the order of every check
and of every draw; random bytes are drawn for the KEM only once the response
is believed and its KEM key is one; the pin is looked for before any
cryptography; of two pins for one P-256 key the first counts; an empty list
of pins allows nobody; ECDSA is not held to low s; a KEM key with a number not
below q is refused as `HandshakeFailed`; a ciphertext that does not fit gives
another secret, so the tag is wrong; `seal` runs the cipher before it finds
that the last count is reached; `open` refuses the last count first.

## Tests against the Rust

`harness-pairing` links the Blood library statically, so it cannot skip Blood
(`VB_REQUIRE_BLOOD=1` was set too; nothing here reads it). Each case makes
its input from its seed and number.

| Test | Cases | Comparisons, first seed | second seed | What |
|---|---|---|---|---|
| `handshakes` | 20,000 | 288,222 | 287,286 | whole handshakes, byte for byte, with the count of random bytes; one byte fewer is refused; messages both ways, lost, doubled, changed, reflected |
| `wrong` | 60,000 | 126,480 | 126,747 | one thing wrong in a message, the pins or the device |
| `order` | 40,000 | 40,000 | 40,000 | two or more things wrong at once: which refusal comes first |
| `forged` | 20,000 | 30,006 | 29,897 | messages no honest device makes, right in all but one thing |
| `counters` | 20,000 | 1,200,000 | 1,200,000 | sessions at any count, the last ones above all |
| `offers` | 200,000 | 1,200,000 | 1,200,000 | offers and QR texts, good and damaged |
| `rosters` | 20,000 | 60,000 | 60,000 | `id_of`, `peers_of`, `fingerprint` |
| `identities` | 10,000 | 41,263 | 41,274 | made keys, signatures, pins |
| `purposes` | 20,000 | 20,000 | 20,000 | serde's JSON of a `Purpose` |

All against vulti-core itself, with two exceptions: `counters`, and the state
between the steps in one handshake of four, are compared with the same file
`pairing.rs` compiled into the harness with a few reading functions added at
its end (`src/peek.rs`), because the core keeps them private. The roster's pin
needs a vault key dealt by `sharing.rs`; the Rust does that.

## Broken copies

`harness-pairing/tools/broken.py <folder>`, each on 4% of the cases:

| The one change | Mismatches of comparisons | Blood tests that fail, of 10 |
|---|---|---|
| finish does not look at the responder's tag | order 15/1600, wrong 54/5103 | 1 |
| complete does not look at the initiator's tag | order 18/1600, wrong 50/5103 | 1 |
| the ECDSA signature is not checked | forged 208/1202, order 131/1600, wrong 551/5103 | 3 |
| the ML-DSA signature is not checked | forged 194/1202, order 64/1600, wrong 172/5103 | 2 |
| a KEM key that is none is refused after the KEM's bytes are drawn, not before | forged 76/1202, order 35/1600 | 0 |
| finish does not compare the pin's ML-DSA key | forged 62/1202, order 53/1600, wrong 31/5103 | 1 |
| complete does not compare the pin's ML-DSA key | forged 63/1202, order 206/1600, wrong 32/5103 | 1 |
| of two pins for one key the last counts | forged 37/1202, order 28/1600, wrong 30/5102 | 0 |
| finish looks for the pin after the tag | order 50/1600 | 0 |
| complete looks at the pin's ML-DSA key after the tag and the signatures | forged 63/1202, order 152/1600, wrong 21/5103 | 0 |
| finish looks at the KEM key before it asks for the device's own | order 12/1600 | 0 |
| respond asks the device for its key before it looks for the pin | order 26/1600 | 0 |
| complete sends under the key it should receive with | counters 25636/48000, handshakes 2035/11513 | 2 |
| open takes the last count and starts again | counters 2593/48000 | 1 |
| the counter is little-endian in the nonce | counters 40115/48000, handshakes 1889/11513 | 0 |
| a message that does not open is counted | counters 1799/48000, handshakes 424/11513 | 1 |
| the session id is not bound to a message | counters 40252/48000, handshakes 4022/11513 | 0 |
| a handshake's ML-DSA signature is made under another context | forged 532/800, handshakes 800/2001, order 58/1600, wrong 1804/2400, counters stopped, the pins | 7 |
| the info of the code is that of a key | forged 197/1202, handshakes 1600/4695, order 80/1600, wrong 248/5103 | 0 |
| the secret is drawn before the session id | forged 260/1202, handshakes 800/906, order 141/1600, wrong 1967/4204, counters stopped, the pins | 0 |
| the device is asked for its key before the offer's bytes are drawn | wrong 50/5103 | 0 |
| the ECDSA signature is asked for before the ML-DSA randomness is drawn | order 36/1600, wrong 31/5103 | 0 |
| an offer of version 2 is read | offers 326/48000, order 34/1600, wrong 4/5103 | 1 |
| purpose 7 is read as Cosign | offers 191/48000, order 17/1600 | 1 |
| a colon counts as a hex digit | offers 19/48000 | 0 |
| the http link is not taken off | offers 1027/48000 | 1 |
| only ASCII white space is trimmed | offers 970/48000 | 0 |
| the link alone is taken off too | offers 88/48000 | 0 |
| a roster is hashed in the order its devices were put in | rosters 1064/2400 | 1 |
| a signed end with no DER is split | order 2/1600, wrong 21/5103 | 0 |
| generate takes the first 32 bytes as they are | identities 142/1302 | 0 |
| the code is one digit short of its zeros in front | forged 26/1202, handshakes 180/10715, order 10/1600, wrong 21/5103 | 0 |
| a roster keeps the first pin of an id | rosters 682/2400 | 1 |

18 of the 33 pass all of Blood's own tests: only the comparison with Rust
sees them.

**The gap.** Before `order` existed, a copy that looks for the pin after the
tag passed everything: no test had two things wrong in one message. The port
was right; the tests had not shown it. Three more copies with checks in
another order were added with it.

## Constant time

One build: release, x86-64, Blood 0.0.22, in the harness's release binary.

**Watched** (`tools/taint.py`: valgrind with the secrets marked as undefined
memory, which reports every branch on them and every address made from them).
After the last change for speed. Marked: the random bytes of the ephemeral scalar, the QR's secret and the KEM;
the scalar, x and seed kept between the steps; the session keys; the plaintext.
What is public once made is unmarked where the library makes it
(`tools/public.py`): the ephemeral public key, the KEM key's matrix seed, the
transcript's hash. Both back ends ask the same questions. **No address depends on a secret.** The branches:

| Where | On what |
|---|---|
| `random_scalar` | whether 48 random bytes are a scalar; those that are not are thrown away |
| `ephemeral_pair`, `ecdh384`, `p384.encode` | whether a point is the identity, as Rust asks |
| `finish`, `complete` | whether the tag is right: one bit, after a compare that does not stop early (read in the machine code) |
| `open` | the same of ChaCha20-Poly1305 |
| `digits` | whether the six digits of the code are text; they are shown to the user |
| `to_qr`, `from_qr`, `unlink_qr` | whether the QR's text is ASCII, whether its last character is white space, whether all of it is hex |
| `Initiator.of_state` | only in the harness's seam |

**Read** (objdump, `harness-passkey/notes/ct_x86.py`): the tag compares and
the hex check named above.

**Not checked:** arm64 and other builds; the ML-DSA and ECDSA signing inside a
handshake (their keys and randomness were not marked: `mldsa.md`, `p256.md`);
the Rust side, whose list is long because its public values cannot be
unmarked the same way; the paths where a draw is thrown away; time measured on
hardware.

## What is left

`secrets residue`: a child process does one side of a handshake, wipes the
buffers it was given and got, and stops; its parent searches all its writable
memory for the secrets (8 bytes in a row or more), 3 runs, the same each time.
A child that only handles the keys leaves nothing; one that does not wipe its
input is found.

Places / longest run / different bytes found of how many, all on the stack; both
back ends the same. The device's P-256 key was not looked for before, nor were
the different bytes counted; the old code was measured again for this table.

| Side | What | Blood before the resync | Blood now | Rust |
|---|---|---|---|---|
| initiator | ephemeral scalar, Montgomery form | 2 / 48 / **48 of 48** | **the same** | 1 / 48 / **48** |
| | device's P-256 key | limbs 3 / 8 / 24 of 32 | nothing | nothing |
| | K of the expanded ML-DSA key | nothing | nothing | 1 / 32 / **32** |
| | session keys, each | nothing | nothing | 3 / 32 / **32** |
| | ECDH x; QR's secret | nothing | nothing | 1 / 48 / **48**; 1 / 16 / **16** |
| responder | device's P-256 key | limbs 3 / 8 / 24 of 32 | nothing | nothing |
| | session keys, each | nothing | nothing | 2 / 32 / **32** |
| | ECDH x; KEM seed; QR's secret | nothing | nothing | 1 / 48 / **48**; 4 / 64 / **64**; 1 / 16 / **16** |

Nothing on either heap. The device's key is held by the test identity only; an
app's stays in its hardware.

- **On the way**, with the new p256 but the public key still worked out by the
  general multiplication, the initiator kept the device's key whole in
  Montgomery form (1 / 32 / 32). With the table (`times_base`) it is gone.
  Nothing was done for that: it moves with the code, so measure after each
  change.
- The ephemeral scalar is `p384.Scalar`, passed by value; `blood/shares` and
  `blood/p384` were not resynced. Who has it and the recorded traffic still
  lacks the KEM's secret and the QR's.
- Not searched: registers (`passkey-scrub.md` found secrets there in
  passkey); what a refused handshake or a trap leaves; the nonce and other
  values made while signing.

## Speed against Rust

Cloud machine, 4 cores, load about 2 to 3 (the bench is 1 of it); the median of
five runs of `bench`, each the median of 31. Rust is built with Vulti's release
profile (opt-level 3, LTO). The machine's clock wanders by a third between
runs, so ratios count, not times. Blood's state is read from bytes at each
call, which is the harness's work: timed alone and taken off. "Before" is the
code before the resync, three runs on the same day.

| Operation | Rust µs | Blood µs | Before | Now, built-in LLVM (lowest to highest) | clang |
|---|---|---|---|---|---|
| `SoftwareIdentity::generate` | 39.2 | 0.2 | 0.01 | 0.01 | 0.01 |
| `Pin::from_identity` | 131 | 85.3 | 2.10 | 0.65 (0.64 to 0.65) | 0.64 |
| `Initiator::new` | 470 | 375 | 1.02 | 0.80 (0.80 to 0.81) | 0.80 |
| `Responder::respond` | 1289 | 975 | 1.02 | 0.76 (0.75 to 0.77) | 0.76 |
| `Initiator::finish` | 949 | 707 | 1.12 | 0.70 (0.70 to 0.71) | 0.70 |
| `Responder::complete` | 237 | 192 | 1.53 | 0.67 (0.65 to 0.67) | 0.67 |
| `Session::seal`, `open`, 1 kB | 2.2, 3.0 | 5.9, 7.3 with the harness | 0.27, 0.17 | 0.29, 0.19 | 0.27, 0.20 |
| `Session::seal`, `open`, 1 MiB | 947, 852 | 644, 640 | 0.69, 0.70 | 0.68, 0.68 | 0.66, 0.66 |
| `Offer::from_bytes`, `to_bytes` | 31.9 | 39.1 | 1.30 | **1.22** (1.21 to 1.23) | **1.22** |
| `Offer::from_qr` | 32.5 | 39.4 | 1.32 | **1.22** | **1.22** |
| `Offer::from_bytes`, `to_qr`; `Debug` | 30.7; 31.0 | 37.3; 37.1 | 1.34; 1.32 | **1.22; 1.20** | **1.22; 1.20** |
| `qr_link` | 0.08 | 0.12 with the harness | 0.54 | 0.55 | 0.52 |
| `unlink_qr` | 0.04 | 0.10 with the harness | too short to measure this way | the same | the same |
| `Roster::peers_of` | 38.5 | 21.0 | 0.07 | 0.08 | 0.07 |
| `Roster::id_of` (the key decoded) | 38.4 | 25.4 | 1.07 | 0.62 (0.59 to 0.67) | 0.65 |
| `Roster::fingerprint` (the vault key decoded) | 60.6 | 59.8 | 1.30 | **1.35** (1.32 to 1.37) | **1.33** |
| `Purpose` from JSON and to it | 0.05 | 0.09 | 1.31 | **1.05** (0.86 to 1.21) | **1.72** |

For the rosters the times include the harness's work on both sides (about 21
and 31 µs), the ratios do not.

**Done here.** The device's public key by `blood/p256`'s table
(`times_base`; the resync alone had left `Pin::from_identity` at 1.41). Before
that: one ML-DSA key expansion for a step of the handshake instead of two (Rust
makes two: `public`, then `sign`); no square root to verify with a key that is
a point already; keys compared by their limbs, not encoded.

**What is still over 1.00.** `p384.mmul` alone is 90% of the instructions of
reading an offer (the square root of a compressed point) and 50% of
`Roster::fingerprint`, by callgrind, before `times_base`, which neither uses:
`blood/p384` has not had p256's faster arithmetic when this was written.
`Purpose` takes a tenth of a microsecond with the call; its ratio is not to be
relied on.

**Back ends.** Everything was run with both, Blood's built-in LLVM and
`BLOOD_RELEASE_CC=clang` (18.1.3), but the broken copies, which were run with
the built-in one.

**Rerun after the last change:** both seeds, both back ends, each time the same
6,011,175 comparisons and 1,252,840 refusals, 0 mismatches; the six pins; 33 of
33 broken copies, with the same numbers as in the table; Blood tests 10 of 10,
dev and `--release`; the taint check, no address; residue. The change of
`generate`'s test of a key moved one broken copy's text, and ML-DSA and ML-KEM
brought new names, so `tools/broken.py` and `tools/public.py` were adapted.

## How to rerun

```sh
export PATH="$HOME/.blood/bin:$PATH" BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
harness-pairing/sync-copies.sh --check
(cd blood/pairing && blood test && blood test --release)
harness-pairing/build-blood.sh
cd harness-pairing && export CARGO_TARGET_DIR=$PWD/../target/m-pairing
cargo test --offline --release -- --nocapture --test-threads=1     # about 5 minutes; VPR_SEED, VPR_PERCENT
cargo build --offline --release --bins
$CARGO_TARGET_DIR/release/bench
$CARGO_TARGET_DIR/release/secrets residue
python3 -I tools/taint.py $CARGO_TARGET_DIR/release/secrets blood
python3 -I tools/broken.py <folder outside the repo> 4             # about 12 minutes
```
