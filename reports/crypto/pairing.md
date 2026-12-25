# pairing.rs in Blood (experiment, 2026-12-25)

## State

**SLOW (decision 13): correct and checked, but 11 of 20 operations take longer
than the Rust, up to 2.1 times. What is left is in shared primitives ("Speed
against Rust").** All of vulti-core's `pairing.rs` (vultisig/vulti 3f6bfc16) is in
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
- Speed: waits for `blood/p256`, `p384` and `mldsa`; then resync and measure.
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
  `blood/shares` (`pairing.shares`), `blood/pqid` with its ML-DSA
  (`pairing.pqid`) and `blood/mlkem` (`pairing.mlkem`): use those, a second
  copy beside them would be other types. `blood/p256/ecdsa.blood` is put into
  the P-256 of `blood/shares` (`pairing.shares.p256`), so there is one P-256.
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
transcript's hash. **No address depends on a secret.** The branches:

| Where | On what |
|---|---|
| `random_scalar` | whether 48 random bytes are a scalar; those that are not are thrown away |
| `public`, `ephemeral_pair`, `ecdh384`, `p384.encode` | whether a point is the identity, as Rust asks |
| `finish`, `complete` | whether the tag is right: one bit, after a compare that does not stop early (read in the machine code) |
| `open` | the same of ChaCha20-Poly1305 |
| `digits` | whether the six digits of the code are text; they are shown to the user |
| `to_qr`, `from_qr`, `unlink_qr` | whether the QR's text is ASCII, whether its last character is white space, whether all of it is hex |
| `Scalar.from_bytes` | only in the harness's seam |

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

| Side | Blood leaves | Rust leaves |
|---|---|---|
| initiator | the ephemeral scalar (Montgomery form), whole, 2 places | the same, 1 place; the secret K of its expanded ML-DSA key; both session keys, 3 places each; the ECDH x; the QR's secret |
| responder | nothing found | both session keys, 2 places each; the ECDH x; the KEM seed, 4 places; the QR's secret |

All of it on the stack; nothing on either heap. Blood's is the scalar type of
`blood/shares`, passed by value (`sharing.md`); keys, shared secrets and seeds
are kept in blocks on the heap here, which are wiped. Who has the ephemeral
scalar and the recorded traffic still lacks the KEM's secret and the QR's.
Not searched: registers; what a refused handshake or a trap leaves; ECDSA and
ML-DSA values made while signing.

## Speed against Rust

Cloud machine, 4 cores, load 0.8 to 0.9; the median of five runs of
`bench`, each the median of 31. The machine's clock wanders by a third
between runs, so ratios count, not times. Blood's state is read from bytes at
each call, which is the harness's work: timed alone and taken off.

| Operation | Rust µs | Blood µs | Ratio before | Ratio now (lowest to highest of five) |
|---|---|---|---|---|
| `SoftwareIdentity::generate` | 38.1 | 0.2 | not measured | 0.01 |
| `Pin::from_identity` | 128.8 | 266.4 | not measured | **2.07** (2.00 to 2.26) |
| `Initiator::new` | 563.9 | 580.6 | 1.03 | **1.03** (1.02 to 1.03) |
| `Responder::respond` | 1419.7 | 1468.0 | 1.10 | **1.04** (1.03 to 1.13) |
| `Initiator::finish` | 1238.4 | 1357.9 | 1.23 (state not taken off) | **1.11** (1.08 to 1.21) |
| `Responder::complete` | 300.6 | 446.3 | 1.70 (state not taken off) | **1.51** (1.48 to 1.66) |
| `Session::seal`, `open`, 1 kB | 2.4, 2.9 | 0.9, 0.3 | not measured | 0.32, 0.16 |
| `Session::seal`, `open`, 1 MiB | 976, 837 | 658, 593 | 0.69 (seal) | 0.68, 0.67 |
| `Offer::from_bytes`, `to_bytes` | 32.2 | 43.3 | not measured | **1.34** (1.15 to 1.35) |
| `Offer::from_qr` | 34.2 | 44.0 | 1.35 | **1.33** (1.14 to 1.34) |
| `Offer::from_bytes`, `to_qr`; `Debug` | 37.1; 34.0 | 47.5; 44.5 | not measured | **1.33; 1.31** |
| `qr_link` | 0.06 | 0.03 | not measured | 0.52 |
| `unlink_qr` | under 0.01 | about 0.01 | not measured | too short to measure this way |
| `Roster::peers_of` | 8.9 | 0.8 | not measured | 0.08 |
| `Roster::id_of` (the key decoded) | 9.4 | 10.7 | not measured | 1.12 (0.98 to 1.37) |
| `Roster::fingerprint` (the vault key decoded) | 35.0 | 46.9 | not measured | **1.31** (1.20 to 1.37) |
| `Purpose` from JSON and to it | 0.02 | 0.03 | not measured | 0.91 (0.84 to 1.20) |

**Done here.** One ML-DSA key expansion for a step of the handshake instead
of two (Rust makes two: `public`, then `sign`); no square root to verify with
a key that is a point already; keys compared by their limbs, not encoded.

**What is left over 1.00 is in the shared primitives.** Share of the
instructions of an operation (callgrind, harness included):

| Operation | P-384 | P-256 | ML-DSA | Keccak (std) | this module |
|---|---|---|---|---|---|
| `Pin::from_identity` | | 57% | 17% | 24% | under 1% |
| `Initiator::new` | 72% | 26% | | | under 1% |
| `Responder::respond` | 50% | 19% | 19% | 10% | under 1% |
| `Initiator::finish` | 33% | 32% | 17% | 14% | under 1% |
| `Responder::complete` | 7% | 58% | 8% | 17% | under 1% |
| `Offer::from_qr` | 82% | 18% | | | under 1% |

ML-KEM and SHA-256 take the few percent left. By function:

- `p256.mul` (with `double`, `add`, `mmul`): 51% of `Pin::from_identity`, 52%
  of `complete`. It multiplies the base point like any other, where the Rust
  uses a table (`BasepointTable`), and `verify` does two whole multiplications
  one after the other, where the Rust does both in one (wNAF).
- `p384.mul`: 66% of `Initiator::new`, 44% of `respond`, 26% of `finish`.
- `p384.mpow` and `p256.mpow`, the square root of a compressed point: 81% and
  17% of reading an offer.
- ML-DSA's `inv_ntt` and Keccak one state at a time (`expand_a`), where libcrux
  does four at once with AVX2.

**Back end** (note of 09:52 in BLOOD-SPEED.md). Everything in this report,
earlier numbers too, was built with Blood's built-in LLVM
(`BLOOD_RELEASE_CC` not set). The package was also built with
`BLOOD_RELEASE_CC=clang` (18.1.3), which gives other code:
the first seed's differential is the same (3,005,971 comparisons, 0
mismatches), the pins too; ratios within 0.03 for the handshake and the
offers, 0.72 and 0.74 for 1 MiB sealed and opened, `Purpose` 1.66 (0.85; both
under 0.1 µs); residue the same; the taint check finds the same questions in
the same functions, and no address. The second seed and the broken copies were
run with the built-in one only.

**Rerun after the last change:** both seeds, the same 6,011,175 comparisons
and refusals in every test, 0 mismatches; the six pins; 33 of 33 broken
copies; the taint check (the same answers, no address); residue (the
initiator's scalar in 2 places, was 3; nothing of the expanded ML-DSA key).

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
