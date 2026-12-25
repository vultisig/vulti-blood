# vault3.rs in Blood

EXPERIMENT. Nothing here ships, and no cryptographer has reviewed it.

## State (2026-12-25, Linux x86-64 cloud machine)

**At or below Rust's time in every operation** (0.39 to 0.58, both back ends, inputs changing every call), since the resync to the faster blood/p384 ("Resync to the faster P-384" below). Was SLOW (`reports/decisions.md`, 13).

`blood/vault3` gives the same answer as vulti-core's `vault3.rs` at `3f6bfc16` in every case tried, on two seeds, and reproduces the core's "vault" and "decoy vault" pins.

| | result |
|---|---|
| Differential | seed `0x564b335641554c54`: 196,000 cases, 764,657 comparisons, **0 mismatches**; seed `0x2`: 196,000 cases, 764,495 comparisons, **0 mismatches** |
| Pins of the core | `hash_pins.rs` "vault" and "decoy vault" (6,864 bytes each) reproduced, against the core's own `VaultPublic::create`, `unlock` and `create_decoy`; the same for 200 other vaults |
| Blood's own tests | 5 of 5, dev and `--release`; their 10 pins are what the core's file gives |
| Broken copies | 21 built, **21 caught**; the unbroken control passes |
| Branches on secrets, x86-64 | only accept-or-refuse decisions and the samplers FIPS 203 and 204 prescribe; no address made from a secret; no division |
| Secrets left on the stack | fewer than before the resync: x·R after `wrap` (a whole copy, as Rust); no whole copy of the retire key's scalar or of `r` any more; loose words |
| Speed (shared cloud machine) | times Rust's: Keys::from_m and public 0.68 to 0.73, the same and decoy 0.50 to 0.52, wrap 0.52 to 0.53, challenge 0.59 to 0.60, unwrap 0.58 to 0.59, both back ends (before the resync: 2.62 to 2.69, 1.87 to 1.94, 1.26 to 1.28, 1.32 to 1.35, 1.28 to 1.30) |

Open:

- arm64 has not been built, read or run.
- The added binary size was not measured.
- That the valgrind check can fail was shown for `seal3` (the same tool on the same curve and ML-KEM code), not again here.

For the owner:

1. **Rust's 96 KiB of overwritten stack does not reach everything Blood leaves: a case for `vulti/scrub` (decision 11).** `vault.rs` calls this module under `off_the_stack`, which overwrites 96 KiB. In Blood, making the keys and their public parts reaches 208 KiB down (Rust: 117 KiB). One secret lies below 96 KiB: a whole copy of the retire key's P-384 scalar (as limbs), 115.4 KiB down, after `from_m`, `random` and `decoy`. The other copies Blood leaves (`r` and x·R) lie 11 to 16 KiB down, where Rust's overwrite reaches them. 128 KiB would reach this copy and 208 KiB all the stack that was touched, counted from the harness's call; the depth in `blood/vault` is another. The port keeps Rust's number: nothing was enlarged.
2. A wrapped `m` has more than one encoding: with its form byte changed to 05 it still opens when the point is the same (about half of the cases), on both sides. As with `seal.rs` and unlike `seal3.rs`, R goes into the key as it is written again, not as it was stored. Unchanged.

## Final run (2026-12-25, frozen primitives: blood/shares 08f6e04)

The last run before the freeze (decision 15). All copies from blood/shares
08f6e04, blood/seal3 as on main, blood/mlkem, blood/mldsa, blood/xchacha;
`sync-copies.sh --check` passes. Static archives: built-in back end
`732b596ce3372ed2f01c98a700c80c454baf032c00464416001e4e0a87a4b905`, clang `b7e3521a585431eb5243a006db06f86d17d29107026566bea636e23fe515798f`.

- Blood tests 5 of 5, dev and `--release`.
- Differential 764,657 and 764,495 comparisons, **0 mismatches**; fixtures
  2 of 2; `pins` passes.
- Broken copies 21 of 21 caught, control passes.
- Taint 96 places, 45 addresses, all in the ML-KEM and ML-DSA samplers, as
  in the run before.
- Residue: every row the same as in the run before.
- Branch budget passes, both back ends.
- Speed, inputs changing every call, Rust with LTO: 0.42 to 0.61 built-in,
  0.41 to 0.61 clang. **Done**: every operation at or below Rust's time.

## Final resync (2026-12-25, blood/shares 3743bdb)

Libraries measured and read: `--emit staticlib` both; sha256 of
libvk3_vault3.a, built-in back end
`2b11bdab9848c47c5434ab32d419e58023711de6004f560fea4bfd8b3c6ee127`, clang
`ff83172e13725ec5c215fc024720bf9fd7d44e411a2201b4ac4f5fefd2367a9f`.

All copies resynced, nothing skipped: blood/shares at 3743bdb, blood/seal3
at 30ac985, blood/mlkem, blood/mldsa and blood/xchacha as on main;
`sync-copies.sh --check` passes. `vault3.blood` unchanged since 38725f5.

- Blood tests 5 of 5, dev and `--release`.
- Differential: 764,657 comparisons (seed `0x564b335641554c54`) and
  764,495 (seed `0x2`), 196,000 cases each, **0 mismatches**, the counts
  of before; fixtures 2 of 2; `pins` passes.
- Broken copies 21 of 21 caught; the control passes.
- Taint: 96 places, 45 of them addresses, every address in the samplers of
  the copies: ML-KEM's `sample_ntt4` (16, the public matrix), ML-DSA's
  `sample_uniform4` (8, the public matrix) and `eta_block` (21: how many
  half-bytes were kept so far, which `mldsa.md` reports and leaves to the
  owner and a cryptographer). Branches: those samplers and `expand_s` (31
  more), and 20 accept-or-refuse answers as before. Nothing in vault3's own
  code, the P-384 copy or seal3's makes an address from a secret.
- Residue counted three ways (see seal3.md): no row has more on the Blood
  side than on Rust's but x·R after `wrap`, where both leave its x whole and
  its y twice whole; the retire key's limbs give 24 of 48 bytes in runs
  (Rust: 16, and a whole Montgomery copy), `k` 16 of 32 (Rust: 16), r 24 of
  48 (Rust: a whole copy). Nothing found more than 96 KiB down.
- `harness-ct/tools/branch_budget.py vault3`: passes, both back ends.
- Speed, **inputs that change every call** (64 sets), Rust with LTO as
  vultisig/vulti's workspace release profile; Blood time / Rust time,
  fastest and median:

| operation | built-in back end | clang back end |
|---|---|---|
| Keys::from_m and public | 0.54, 0.54 | 0.58, 0.54 |
| the same and decoy | 0.39, 0.40 | 0.40, 0.39 |
| wrap | 0.48, 0.47 | 0.49, 0.47 |
| challenge | 0.43, 0.43 | 0.45, 0.46 |
| unwrap | 0.43, 0.43 | 0.53, 0.44 |

With changing inputs Rust's times grow more than Blood's (Keys::from_m
560 µs against 355 with one input).

## Resync to the faster P-384 (2026-12-25)

**What changed.** The P-384 copies (`shares_p384_*.blood`) follow
blood/shares at 5beed0c (blood/p384 at 06de23b), and `seal3.blood` is
blood/seal3 at 30ac985 (`times_base` for its own s G; `scalar` and
`draw` inlined). In `vault3.blood`: `times_g(s)`, s G by the table of
multiples of G (`shares.p384.times_base`), for the retire key and for R in
`wrap`; the same bytes. The ML-KEM, ML-DSA and xchacha copies were left
as they were (their sources changed on main for their owners' speed
work): `sync-copies.sh --check` fails on those alone, and the library was
built with the check skipped (`VK3_PKG`).

**Reruns** (built-in back end unless said):

- Blood tests 5 of 5, dev and `--release`.
- Differential: seed `0x564b335641554c54` 196,000 cases, 764,657
  comparisons; seed `0x2` 196,000 cases, 764,495; **0 mismatches**, the
  very counts of before. Fixtures 2 of 2; `pins` passes (the core's
  "vault" and "decoy vault").
- Broken copies: 21 of 21 caught; the control passes.
- Taint: 27 places (32 before), 0 addresses. Each read: 20
  accept-or-refuse answers (a scalar or x in range or zero, a point the
  identity, the tag, a drawn r thrown away), 4 in the sampling of the
  public matrices (ML-KEM `sample_ntt` 3, ML-DSA 1), 3 in `sample_eta`.
  Fewer places because the compiler now inlines differently (the matrix
  sampling shows in fewer distinct branches).
- Residue: no row with more whole copies than before; the whole copies of
  the retire key's limbs (after making keys, and in `decoy`) and of r's
  limbs (after `wrap`) are gone.
- `harness-ct/tools/branch_budget.py vault3`: passes, both back ends.
  `mul` is inlined into the harness's `vk3_wrap` (`wrap`'s x·R); its 27
  branches (30 with clang: three more tests of the runtime's flag word)
  were read.
- Speed (load 0.9; Rust with `lto = true`, opt-level 3, as vultisig/vulti's
  workspace release profile), Blood time / Rust time, fastest and median:

| operation | built-in back end | clang back end | before |
|---|---|---|---|
| Keys::from_m and public | 0.68, 0.70 | 0.73, 0.71 | 2.62–2.69 |
| the same and decoy | 0.50, 0.52 | 0.52, 0.51 | 1.87–1.94 |
| wrap | 0.52, 0.52 | 0.52, 0.53 | 1.26–1.28 |
| challenge | 0.60, 0.60 | 0.59, 0.60 | 1.32–1.35 |
| unwrap | 0.59, 0.59 | 0.58, 0.59 | 1.28–1.30 |

## What was written

| file | lines | what |
|---|---|---|
| `blood/vault3/vault3.blood` | 264 | `Keys` (`from_m`, `random`, `decoy`, `with_k`, `public`, `release` for `Drop`, and a reader for each field), `PublicParts` (`same` for `==`), `wrap`, `challenge`, `unwrap`, `RETIRE_CONTEXT` |
| `blood/vault3/seam.blood` | 180 | five C functions `vk3_*` for the harness |
| `blood/vault3/vault3_tests.blood` | 171 | 5 tests |
| the other files there | | copies, by `harness-vault3/sync-copies.sh`: all of `blood/shares`, `blood/seal3` standing on that same copy, `blood/mlkem`, `blood/xchacha` (only HKDF is used), `blood/pqid`, `blood/mldsa` |
| `harness-vault3/` | | the two sides, 3 differential tests, 2 tests through the core, the pins of the Blood tests, `bench`, `secrets`, `tools/` |

No primitive was written.

Different from Rust:

- `Keys` is linear and holds its secrets in heap buffers that are never moved. `retire_ec`, a `SigningKey` in Rust, is held as its scalar's 48 bytes (`Keys.retire_ec()`): signing with it is `vault.rs`'s, and `blood/vault` has its own copy of P-384 ECDSA.
- `NoRandom` is Blood's own error. A refused `unwrap` leaves the room zero.
- Rust's derived `Debug` of `PublicParts` was not ported; nothing uses it.
- Three refusals of the Rust cannot be reached and so were not compared: a hash of `m` that is the scalar zero, and a product that is the identity in `wrap`, on either curve point.

## The reference

`vault3.rs` is `pub(crate)` inside, so the harness cannot call it in the core. Two ways round, both used:

- The FILE of the pinned checkout is compiled into the harness unchanged, with `group.rs` (as `harness-shares` does); `error`, `pq_identity` and `seal3` are the core's own.
- `tests/vectors.rs` goes through the core itself: it tapes the random bytes `VaultPublic::create` and `create_decoy` take, gives them to Blood, and compares the stored JSON. The core also unlocks a vault that Blood wrapped.

Blood cannot be skipped: the library is linked statically, and `build.rs` fails without it.

## Tests

| test | cases, each seed | comparisons, first / second seed | refused by both | mismatches |
|---|---|---|---|---|
| `keys` | 40,000 | 150,098 / 149,788 | 5,378 / 5,519 | 0 / 0 |
| `wrap_and_unwrap` | 60,000 | 422,559 / 422,707 | 1,988 / 1,967 | 0 / 0 |
| `changed_wraps` | 96,000 | 192,000 / 192,000 | 115,411 / 115,476 | 0 / 0 |

- `keys` compares every field and the public parts. The entry key's own parts are private in Rust; they are compared by the public key they make.
- `wrap_and_unwrap`: each side unwraps the other's, with x·R worked out from the challenge and x, as devices do, not from r.
- `changed_wraps`: 24 kinds of change to the blob, the points, `k` or the group's key, through `challenge` and `unwrap`.

**Broken copies** (`harness-vault3/tools/broken.py`; 5% of the cases; raw: `results/broken-linux-x86_64.txt`):

| copy | what is broken | mismatches of 38,166 | tests through the core failed, of 2 | Blood's tests failed, of 5 |
|---|---|---|---|---|
| `intact` | nothing (control) | 0 | 0 | 0 |
| `entry_kem` | the label of the entry key's ML-KEM seed is another | 1,720 | 2 | 1 |
| `retire_pq` | the label of the retire key's ML-DSA seed is another | 3,440 | 2 | 1 |
| `codes` | the label of codes is another | 3,440 | 0 | 1 |
| `decoy_k` | the decoy does not get k | 620 | 0 | 1 |
| `no_aad` | the label is not authenticated, in wrap and unwrap | 9,179 | 2 | 1 |
| `no_k` | k is left out of the wrapping key | 8,958 | 2 | 1 |
| `no_r` | R is not bound | 9,179 | 2 | 1 |
| `compact` | challenge refuses R in the compact form, which Rust reads | 402 | 0 | 0 |
| `version` | any version is taken | 1,028 | 0 | 1 |
| `zero_scalar` | a drawn zero is not drawn again | 358 | 0 | 0 |
| `entry_ec` | the label of the entry key's scalar is another | 1,720 | 2 | 1 |
| `retire_ec` | the label of the retire key's scalar is another | 3,440 | 2 | 1 |
| `author` | the label of author is another | 3,440 | 0 | 1 |
| `decoy` | the label of the decoy's m is another | 1,144 | 2 | 1 |
| `wrap_label` | the label of the wrapping is another | 9,179 | 2 | 1 |
| `k_first` | k before x·R in the HKDF input | 9,179 | 2 | 1 |
| `no_group` | the group's key is not bound | 9,179 | 2 | 1 |
| `r_negated` | wrap sends the other point with R's x | 8,682 | 2 | 1 |
| `longer` | bytes after the wrapped m are not refused | 400 | 0 | 0 |
| `point_first` | the point is looked at before the version | 576 | 0 | 1 |
| `same` | any two sets of public parts are the same | 70 | 0 | 1 |

## Constant time on x86-64

**Read** (`objdump`, `harness-shares/tools/ct_x86.py`, raw `results/ct-linux-x86_64.txt`): every conditional branch of `p384_scalar`, `hkdf`, `Keys.from_m`, `Keys.public`, `Keys.release`, `wrap_key`, `wrap` and `unwrap` (the last two inlined in the seam). They test lengths, counters, whether a step failed, runtime flags, and the answers below. No division anywhere in the library.

**Watched** (valgrind, `tools/taint.py`, raw `results/taint-linux-x86_64.txt`): `m`, `k`, the random bytes and x·R marked secret, 5 operations. Blood makes no address from one, and branches on one in 32 places:

| places | on what |
|---|---|
| 19 | whether a scalar or an x is in range, whether a scalar is zero, whether a point is on the curve or the identity, whether the tag was right |
| 10 | the sampling of ML-KEM's and ML-DSA's public matrix: its seed is made from `m` and then published |
| 3 | `sample_eta` of ML-DSA's key generation, which keeps or rejects a half-byte: FIPS 204's own sampler, see `mldsa.md` |

**Not checked:** arm64; `std.crypto` other than by watching; the processor's SHA instructions, which valgrind does not offer; inputs other than one per operation; timing itself; the seam's `vk3_keys`; what memcheck says of the Rust side, which is in the raw file.

## What is left on the stack

Neither side wipes everything, and in this module Rust does not try: its callers in `vault.rs` do, with `off_the_stack`. In Blood the cause is the known one (`reports/decisions.md`, 11). `secrets residue` looks through 512 KiB of stack after one call. Whole copies / 8-byte words found:

| operation | secret | Blood: whole copies / words | Rust: whole copies / words |
|---|---|---|---|
| from_m | k, bytes | 0 / 0 | 0 / 2 |
| from_m | k, limbs | 0 / 4 | 0 / 0 |
| from_m | retire key, P-384, limbs | 1 / 10 | 0 / 2 |
| from_m | retire key, P-384, Montgomery | 0 / 0 | 1 / 6 |
| from_m | ML-DSA private key, 32 bytes of K | 0 / 0 | 2 / 8 |
| from_m | ML-DSA private key, 32 bytes of s1 | 0 / 0 | 2 / 8 |
| from_m | ML-DSA private key, 32 bytes of s2 | 0 / 0 | 2 / 8 |
| from_m | ML-DSA private key, 32 bytes of t0 | 0 / 0 | 2 / 8 |
| from_m | 19 secrets looked for; found, Blood and Rust | 2 | 7 |
| decoy | k, bytes | 0 / 0 | 0 / 2 |
| decoy | k, limbs | 0 / 3 | 0 / 1 |
| decoy | retire key, P-384, limbs | 1 / 10 | 0 / 2 |
| decoy | retire key, P-384, Montgomery | 0 / 0 | 1 / 6 |
| decoy | retire key, ML-DSA seed | 0 / 0 | 1 / 4 |
| decoy | author | 0 / 0 | 1 / 4 |
| decoy | codes | 0 / 0 | 1 / 4 |
| decoy | ML-KEM seed z | 0 / 0 | 1 / 4 |
| decoy | ML-KEM seed d | 0 / 0 | 1 / 4 |
| decoy | entry key's scalar, bytes | 0 / 0 | 1 / 6 |
| decoy | ML-DSA private key, 32 bytes of K | 0 / 0 | 2 / 8 |
| decoy | ML-DSA private key, 32 bytes of s1 | 0 / 0 | 2 / 8 |
| decoy | ML-DSA private key, 32 bytes of s2 | 0 / 0 | 2 / 8 |
| decoy | ML-DSA private key, 32 bytes of t0 | 0 / 0 | 2 / 8 |
| decoy | the decoy's m | 0 / 0 | 1 / 4 |
| decoy | 20 secrets looked for; found, Blood and Rust | 2 | 15 |
| wrap | k, limbs | 0 / 3 | 1 / 4 |
| wrap | r, limbs | 1 / 10 | 0 / 0 |
| wrap | r, Montgomery | 0 / 4 | 1 / 7 |
| wrap | x·R's x, Montgomery | 1 / 10 | 1 / 11 |
| wrap | x·R's y, Montgomery | 2 / 12 | 2 / 18 |
| wrap | the wrapping key | 0 / 0 | 0 / 4 |
| wrap | 14 secrets looked for; found, Blood and Rust | 5 | 5 |
| unwrap | m | 0 / 0 | 0 / 1 |
| unwrap | k, limbs | 0 / 0 | 1 / 7 |
| unwrap | x·R's x, Montgomery | 1 / 6 | 1 / 12 |
| unwrap | x·R's y, Montgomery | 1 / 6 | 2 / 12 |
| unwrap | the wrapping key | 0 / 0 | 0 / 8 |
| unwrap | 11 secrets looked for; found, Blood and Rust | 2 | 5 |

`random` gives the same as `from_m`. Stack touched: blood from_m: 208 KiB, rust from_m: 117 KiB, blood random: 208 KiB, rust random: 117 KiB, blood decoy: 208 KiB, rust decoy: 117 KiB, blood wrap: 18 KiB, rust wrap: 18 KiB, blood unwrap: 12 KiB, rust unwrap: 14 KiB. The depth of every whole copy is in the raw file. Found more than 96 KiB down: blood from_m: retire key, P-384, limbs, 1 / 10; blood random: retire key, P-384, limbs, 1 / 10; blood decoy: retire key, P-384, limbs, 1 / 10.

`from_m`, `random` and `decoy` include `public`. Blood leaves less than Rust here: ML-DSA's private key is not found, nor `m`. The harness's own wrappers run on the same stack, and Rust's take some secrets by value. Not searched: heap, registers.

## Speed

Shared cloud machine (Xeon, 4 virtual cores), release, Rust with LTO, both sides through the same byte-level wrappers, 41 batches of each in turns. Times are the fastest batch of the first run; the range is over three runs, fastest and median. Raw: `results/bench-linux-x86_64.txt`.

| operation | Blood µs | Rust µs | Blood time / Rust time | range |
|---|---|---|---|---|
| Keys::from_m and public | 929.35 | 350.77 | 2.65 | 2.62–2.69 |
| the same and decoy | 929.52 | 483.69 | 1.92 | 1.87–1.94 |
| wrap | 848.30 | 671.89 | 1.26 | 1.26–1.28 |
| challenge | 37.92 | 28.52 | 1.33 | 1.32–1.35 |
| unwrap | 114.98 | 88.68 | 1.30 | 1.28–1.30 |

**Where the time goes** (callgrind, one call, instructions): `p384.mmul` of the P-384 copy is 96% of `unwrap` and 71% of `from_m` with `public`; Keccak is 8% and `p384.double` 6% of the latter. The rest of a first call is mostly `std.rt.pool_env_*`, the runtime reading its environment once per process, which the timings above do not see. So the gain has to come from `blood/p384` (see `seal3.md`), and after it from `blood/mldsa`. Nothing in `vault3.blood` itself is worth changing for speed.

## Building on it

- Copy `vault3.blood` and the files `sync-copies.sh` makes, under your own namespace, as that script does for `seal3`. Its `shares`, `seal3` and `pqid` are the only copies you need: a second one would be other types.
- Give `Keys` to `release`. `Keys.random` and `wrap` need `shares.Vc`.
- `vault.rs` calls this under `off_the_stack`, 96 KiB. Port that number as it is (decision 11), and report what lies below it: item 1.

## Rerun

```sh
harness-vault3/build-blood.sh
(cd blood/vault3 && blood test && blood test --release)
cd harness-vault3 && export CARGO_TARGET_DIR=$PWD/../target/m-vault3
python3 -I tools/run.py            # all cases, first seed
python3 -I tools/run.py 0x2        # second seed
cargo test --offline --release --test pins
cargo build --offline --release --bins
$CARGO_TARGET_DIR/release/secrets residue
python3 tools/taint.py $CARGO_TARGET_DIR/release/secrets both      # needs valgrind
python3 -I tools/broken.py <scratch folder>
$CARGO_TARGET_DIR/release/bench
```
