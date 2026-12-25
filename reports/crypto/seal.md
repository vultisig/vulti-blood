# seal.rs and pq_share.rs in Blood, on the Blood primitives

EXPERIMENT. Nothing here ships.

## State (2026-12-25, Linux x86-64 cloud machine)

Work in progress; this section is kept current.

- **Done: the full differential rerun on Linux x86-64.** 575,000 cases, 2,201,576 comparisons, 0 mismatches, plus the 4 fixture tests. The count of every kind of case is the same as in the arm64 run below. Raw: `harness-seal/results/differential-linux-x86_64.txt`.
- **Done: Blood's own tests**, 14 of 14 in the dev build and in `--release`, rerun on Linux.
- **Open**: constant-time and wipe review of the x86-64 code, broken copies, speed.

Everything under "HANDOFF" below is the previous session's, on arm64 macOS.

## HANDOFF (work in progress)

Stopped on the owner's wind-down, with the port and its differential testing done and the review half not done. Nothing is committed (the coordinator commits).

### Finished and tested

- **The port**: `blood/seal/` holds `seal.rs` (all five public functions), `pq_share.rs` (all public functions and `Poly`), the part of `rng.rs` they use (`Scalar::random`: 32 bytes at a time, rejection, never reduction, zero accepted), and share.rs's `open_with_key` as `open_with_device`. No new primitive was written.
- **Blood tests**: 14 tests pass, in the dev build and in `--release` (`ok listed=0 picked=14 executed=14 passed=14 failed=0`). They include pq_share.rs's own unit test, the pinned seal of `hash_pins.rs` reproduced byte for byte, and `known_answers.json` `sealed1` opened three ways.
- **Differential against the real vulti-core modules**: 10 tests, 0 mismatches, one full run (406 s). The raw output is `harness-seal/results/differential-full.txt`.

| test | cases | comparisons | mismatches |
|---|---|---|---|
| seal_open_round_trips | 100,000 | 1,070,822 | 0 |
| mutated_blobs | 100,000 | 518,495 | 0 |
| opening_with_the_device | 20,000 | 66,668 | 0 |
| random_scalars | 50,000 | 50,000 | 0 |
| pq_deal | 50,000 | 139,151 | 0 |
| pq_reshare_part | 50,000 | 50,000 | 0 |
| pq_poly (half `new`, half `reshare`, with `share_for` and `constant`) | 100,000 | 142,654 | 0 |
| pq_sum | 50,000 | 50,000 | 0 |
| pq_interpolate | 50,000 | 50,000 | 0 |
| pq_reshare_across | 5,000 | 63,786 | 0 |

  - Round trips: both sides seal from the same random bytes and give the same blob (96,758 sealed, 1,590 refused for the scalar zero, 1,652 for a generator that ran dry; 39,379 thrown-away blocks were in the streams). Each side then opens the other's blob by secret, by x or by shared point.
  - Mutated blobs: 22 kinds of change (every field, cuts, extensions, wrong recipient, wrong aad, wrong or negated shared point, bad keys). Each is run through `ephemeral_of` and all three openers on both sides, and must give the same bytes or the same error.
  - Device: the key belongs to the host and both sides ask it through the same callback. Both asked it equally often, and never for a blob that is cut before the ephemeral point.
- **Fixtures** (`tests/vectors.rs`, 4 tests pass):
  - `known_answers.json` `sealed1` is opened by Blood.
  - The `hash_pins.rs` seal pin is reproduced.
  - `vectors/share.tsv`: 92 seal lines reproduced from their seeds, 107 open lines opened or refused alike.
  - `vectors/device.tsv`: 47 seal lines and 96 open lines likewise.

### Written but not run

- `harness-seal/src/bin/bench.rs` (speed table) has never been compiled or run.
- `harness-seal/tools/ct.py` (counts branches, divisions and indexed loads per function in the disassembly) has never been run.

### Not started

- **Constant-time review of the arm64 code.** Nothing was disassembled and read. The claims in the source comments are from reading the Blood source only. The first thing to check: `seal.seal`, `open_with_secret`, `sum` and `interpolate` were inlined into their exports, and `p256.mul`, `madd`, `msub` and `to_affine` into `seal.times`. That is the situation in which the P-256 port found a branch on a secret (`reports/crypto/p256.md`, "The finding that matters most"). `p256.lt` is still a separate symbol.
- **Proof the harness can fail.** No broken copies were built. Planned recipe: copy `blood/seal` elsewhere, apply one change, build with `VS_PKG=<copy> VS_OUT=<dir> harness-seal/build-blood.sh`, then run the tests with `VS_BLOOD_LIB_DIR=<dir>`. The five changes:
  1. `INFO` becomes `"vulti/seal/v2"`.
  2. `random_scalar` reduces instead of rejecting.
  3. `deal` writes shares in member order instead of ascending by id.
  4. `open_with_x` tries only sign 2.
  5. In `open_with_shared`, `body < TAG_LEN` fails with `.Malformed` instead of `.Decrypt`.
- **Speed table and added binary size.**
- **Wipe review** beyond what the source says. The Blood tests do not check that memory is zero after a call.

### Next steps, in order

1. Build the five broken copies and show each is caught.
2. Run `ct.py`, then read every conditional branch in the functions that handle secrets: `times`, `mmul`, `add`, `double`, `lt`, `eval`, `cipher`, `PublicKey.put`, `random_scalar`, `Poly.new`, `deal`, and the `vs_seal`, `vs_open_secret`, `vs_sum` and `vs_interpolate` exports.
3. Run the bench and measure the size.
4. Complete this report.

### Rebuild and rerun

Blood 0.0.22 is at `~/.blood/bin`. The reference is the vulti-core crate of the Vulti repository, branch align-core; `harness-seal/Cargo.toml` and `tests/vectors.rs` name it by the absolute path `/Users/dev/Dev/Vulti/worktrees/align-core/crates/vulti-core`, which must be changed on another machine.

```
harness-seal/sync-copies.sh --check            # the copies still match blood/p256 and blood/xchacha
(cd blood/seal && blood test && blood test --release)
harness-seal/build-blood.sh                    # target/m-seal/blood/libvs_seal.a
cd harness-seal
CARGO_TARGET_DIR=../target/m-seal cargo test --offline --release -j 6 -- --nocapture
CARGO_TARGET_DIR=../target/m-seal cargo run --offline --release --bin bench
```

- `VS_PERCENT=1` scales the case counts down.
- `VS_SEED=<seed> VS_FIRST=<case> VS_CASES=1` replays one case.
- Build with `--offline`, not `--locked`: `Cargo.lock` is align-core's with this crate's own entry added.

## What was written

| file | lines | what |
|---|---|---|
| blood/seal/rng.blood | 112 | `Error`, the services `Vc` (random bytes) and `Device` (the hardware key), `Scalar`, `random_scalar` |
| blood/seal/seal.blood | 211 | `PublicKey`, `seal`, `ephemeral_of`, `open_with_shared`, `open_with_x`, `open_with_secret`, `open_with_device` |
| blood/seal/pq_share.blood | 203 | `deal`, `reshare_part`, `Poly` (linear), `sum`, `interpolate`, and group.rs's three helpers |
| blood/seal/seam.blood | 314 | C exports `vs_*` for the harness |
| blood/seal/seal_tests.blood | 434 | 14 tests and their test-only layers |
| blood/seal/p256_mont.blood, p256_params.blood, p256_point.blood | 595 | copies of blood/p256 at commit 3cac255, namespace `seal.p256` |
| blood/seal/xchacha.blood | 162 | copy of blood/xchacha at commit 6117630, namespace `seal.xchacha` (only `hkdf32` is used) |
| harness-seal/src/lib.rs | 583 | both sides of every operation, and the host's device keys |
| harness-seal/tests/differential.rs | 857 | the 10 differential tests |
| harness-seal/tests/vectors.rs | 156 | the fixtures |
| harness-seal/src/bin/bench.rs | 67 | not run |

Other changes:

- The copies are made by `harness-seal/sync-copies.sh`, which only changes the namespace line.
- `"harness-seal"` was added to `exclude` in the root `Cargo.toml`, the one edit to an existing file.
- `blood/seal/.gitignore` ignores `.blood/`.

## How it differs from the task as given, and from Rust

- **The cipher is ChaCha20-Poly1305 (RFC 8439) with a 12-byte zero nonce, not XChaCha.** That is what seal.rs does. The port calls `std.crypto.chacha20_poly1305_*_into` directly, as blood/xchacha does underneath.
- **Random bytes are a service** (`seal.Vc`, the shape of blood/keys' `Vc`). The package has no source of its own. The exports take the bytes as an argument and report how many were taken, and that count is compared with Rust's.
- **The device key is a service** (`seal.Device`, the shape of crypto-seam's `VcEcdh`: 65-byte uncompressed peer in, 32-byte x out). In the exports it is the extern C function `vs_host_ecdh`, which the harness supplies. A software key exists only in `seal_tests.blood` and in the harness's host.
- **Three errors are Blood's only**:
  - `Room`: the caller's buffer is too small. It is checked before any random byte is asked for.
  - `NoRandom`: the generator failed. Rust's panics.
  - `BadScalar`: bytes that are not a scalar. In Rust such a `Scalar` cannot be built.
- **Extra wipes.** Blood zeroes `out` on a failed open, and also wipes the shared point and rejected random blocks, which Rust does not.
- **`deal` output.** It writes shares ascending by id (the `BTreeMap`'s order) into the caller's room.
- **Namespace.** pq_share lives in namespace `seal`, not `seal.pq_share`, because `priv` fields are private to a namespace and it needs `Scalar`'s limbs.
- **`Scalar` is `Copy`** with a `wipe`, as Rust's is, not linear. `Poly` is linear, and the compiler refused a `?` while one was held.

## Found on the way (same on both sides; for the owner)

- **A sealed blob's first byte can be changed and it still opens.** `ephemeral_of` reads the point with `PublicKey::from_sec1_bytes`, which also accepts the crate's compact form (tag 05), and the key is derived from the re-encoded point. In `mutated_blobs`, 2,306 of 4,546 blobs whose first byte was set to 05 opened to the right plaintext on both sides. Nothing is forged, but the blob has more than one encoding. Left as it is.
- **`open_with_x` leaks one bit by timing.** It tries the even point first, so the time tells the parity of the shared point's y. Same in Rust.

## Blood notes

- `try { ...; Option.None } catch { e => Option.Some(e) }` needs the binding's type written out (`type_argument` refusal).
- A layer cannot be handed state it shares with its caller except through `std.sync.Shared<Mutex<..>>`, which is linear and must be released by hand.
- `blood test` linked although the package declares an extern (`vs_host_ecdh`) that nothing defines.

## Not verified

- Constant time in the compiled code.
- Wipes in the compiled code.
- Speed and size.
- That the harness catches a broken port (see the handoff above).

## Fitness

Byte-exact against the Rust modules on everything tried, including the core's own fixtures. Not yet fit to stand in even inside the experiment where secrets matter, because the compiled code has not been read for branches on secrets.
