# cosign.rs in Blood (experiment, 2026-12-25)

## State

**Correct, but SLOW in one step:** `enroll_part` takes 3.2 times Rust's time
(59 µs; `decisions.md` 13). The rest is at 0.71 to 0.98.

All of vulti-core's `cosign.rs` (commit 3f6bfc16) is in Blood:
enrollment, the public shares with and without a co-signer, parts sealed to
its device key, and the proof of holding a share. Same bytes, or the same
error naming the same device, as the real module in 2,249,163
comparisons over two seeds (1,125,496 and 1,123,667), 578,610 of them
refusals, **0 mismatches**. The two pins the core has of it ("co-signer's
parts" and "holds a share", `hash_pins.rs`) come out of Blood byte for byte.
Fourteen broken copies, all caught. Linux x86-64 only.

Nothing here ships and nothing is production ready: no cryptographer has
reviewed it.

**Open:** arm64 not built or read. Copies of secrets are left on the stack
("What is left behind"). The co-signer's pieces of one-time codes
(`cosigner_pieces`, `cosign_proof`) are `vault.rs`'s and not here.

**For the owner and a cryptographer** (nothing was changed; the port does
what Rust does)
1. **Only the unlock overwrites its stack.** `unlock.rs` runs under
   `off_the_stack`; `enroll_part`, `enroll_finish`, `prove_holds` and
   `open_part` handle the same shares and do not. In Rust 0 to 2 whole copies
   of a share were found on the stack after each (table below).
2. **A part's `from` is only a label**, as the Rust's own fuzz test says: a
   part can name another member and still be accepted if the two names are
   those of two members. And a wrong `k` is not noticed until the first
   unlock, which the source says too.
3. The note of `sharing.md` on short hex scalars reaches a part's `x` and
   `k`: a part with digits missing is read as other numbers. For `x` the
   check against the members' shares then fails; for `k` nothing notices.

## What it is

| File | Lines | |
|---|---|---|
| `blood/cosign/cosign.blood` | 295 | cosign.rs |
| `seam.blood` | | 10 C functions for the harness, one it calls (the device's key) |
| `cosign_tests.blood` | | 5 tests |
| `shares_*.blood` | | the copy of `blood/shares` |
| `seal_*.blood` | | copies of `blood/seal` (seal, rng, xchacha), using the P-256 inside the copy of shares |

`harness-cosign/sync-copies.sh --check` tells a stale copy.

**To build on it:** copy `cosign.blood`, turn `cosign.shares.` and
`cosign.seal.` into your own names for those copies. `EnrollPart` is linear
(`release`). `seal_part` needs `shares.Vc`; `open_part` needs `seal.Device`
and asks it once. Errors: `shares.Error`, or `cosign.Refused` for the four it
has not.

Kept exactly: the order of the checks (the new id, the threshold, the two
members, the device's own id, its `k`); two times the same participant is
refused by the Lagrange coefficient, after the masks are made;
`with_cosigner` of one that is there works it out again; a part's text that is
no part is `Malformed`, one that does not open `Decrypt`.

## Tests

Blood: 5 of 5, dev and `--release`: the core's `tests/cosign.rs` as far as it
needs no vault. No test can be skipped for want of the Blood library: it is
linked statically (`build.rs`), and the older kit's `VB_REQUIRE_BLOOD` is not
used.

Differential (`harness-cosign/results/`), first seed:

| Part | Comparisons |
|---|---|
| 40,000 enrollments, from `next_id` to the co-signer's share, half the parts sealed and opened, then a proof of holding | 415,816 |
| Something wrong, every function | 309,680 |
| JSON of a part and of a proof, half of it changed | 400,000 |

The members and the co-signer are Blood's or Rust's at random. In one
enrollment in ten the new share and a member's are put together: they make
the vault's x and its k. The device key is asked exactly once for each part
opened. All 10 errors these functions can give came up.

**Broken copies**, each on 2% of the cases (mismatches of comparisons):

| The one change | Blood tests that fail, of 5 | Differential |
|---|---|---|
| the mask added by both | 3 | tampered 205/6271, enrollment 747/6811 |
| the higher id adds | 0 | tampered 403/6271, enrollment 1494/6978 |
| k not masked | 0 | tampered 403/6271 |
| both masks under one label | 0 | tampered 403/6271 |
| the share not checked against the members | 1 | tampered 339/6271 |
| epoch of a part not checked | 1 | tampered 115/6271 |
| a taken co-signer id allowed | 0 | tampered 26/6271 |
| id 16 a co-signer | 2 | tampered 182/6271 |
| a threshold of three allowed | 0 | tampered 1/6271 |
| a non-member participant allowed | 0 | tampered 117/6271 |
| a co-signer may prove it holds | 1 | tampered 54/6271 |
| context left out of the proof | 1 | tampered 738/6271 |
| epoch of a proof not checked | 1 | tampered 81/6271 |
| another label on a sealed part | 0 | tampered 431/6271 |

7 of the 14 pass all of Blood's own tests. `harness-cosign/tools/broken.py` makes them.

**A fault of the harness, found and mended.** The first full run read its
slice from the wrong variable, so each of 12 slices ran all the cases: it
would have been counted 12 times. It was stopped and thrown away. `sum.py`
now refuses slices that overlap or leave a gap, here and for shares and
unlock, whose totals were checked again and were right.

## Constant time

**Read** (release, x86-64, `objdump`): `enroll_part` and `prove_holds`, in
the exports they are inlined into, branch on ids, counts, room, runtime
flags, whether there is a `k`, whether a draw is below n and whether R is the
identity. Which mask is subtracted depends on the ids. No division; the loads
by a register index are of the participants' ids. `enroll_finish`,
`seal_part` and `open_part` were counted (no division), not read line by line.

**Watched** (valgrind; the masks' seed and the random bytes marked secret):
`enroll_part` 0 places, `seal_part` 3, `prove_holds` 4, all of them a draw
below n or a point the identity. No address depends on a marked value. The
shares could not be marked: they come in as JSON.

**Not checked:** arm64; `enroll_finish` and `open_part` under valgrind;
`blood/seal` beyond its own report.

## What is left behind

Whole copies found on the stack after a call, in any form the side holds them
in (`results/residue-linux-x86_64.txt`):

| Call | Secret | Blood | Rust |
|---|---|---|---|
| `enroll_part` | the key share | 2 | 1 |
| `enroll_part` | its share of k | 4 | 1 |
| `enroll_part` | the masks, their seed | none | none |
| `enroll_finish` | the new share | 4 | 2 |
| `enroll_finish` | its share of k | 3 | 0 |
| `seal_part` | x, k of the part | 2, 2 | 0, 0 |
| `seal_part` | the ephemeral scalar | 1 | 0 |
| `open_part` | x, k of the part | 2, 5 | 0, 1 |
| `prove_holds` | the key share | 2 | 0 |
| `prove_holds` | the proof's nonce | 1 | 0 |

**Blood leaves more than Rust here.** The cause is the known one: a value
returned or moved by value stays in the slot it came through, and the wipe
clears another (`decisions.md` 11). The nonce left by `prove_holds` is the
worst of them: with the public proof it gives the share.

## Speed

Intel Xeon 2.10 GHz (cloud machine, load 1.4 when it started), release, Rust
with LTO, median of 31 runs of 20 calls, through the same byte-level wrappers:
reading and writing JSON is in it.

| Step | Blood µs | Rust µs | Blood / Rust |
|---|---|---|---|
| enroll_part | 59.1 | 18.5 | 3.19 |
| enroll_finish | 1249.9 | 1576.4 | 0.79 |
| with_cosigner | 908.2 | 1144.7 | 0.79 |
| seal_part | 409.5 | 427.0 | 0.96 |
| open_part (with the key) | 288.6 | 294.9 | 0.98 |
| prove_holds | 619.5 | 807.2 | 0.77 |
| verify_holds | 1088.9 | 1528.2 | 0.71 |

`enroll_part` has no point in it: it is hashing, JSON and two inversions, and
these are plain powers here (`p384.md`).

## How to rerun

```sh
export PATH="$HOME/.blood/bin:$PATH" BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
(cd blood/cosign && blood test && blood test --release)
harness-cosign/build-blood.sh
harness-cosign/run-full.sh <folder> [seed] [percent]     # about 15 minutes on 4 cores
python3 -I harness-cosign/tools/broken.py <scratch folder> 0/1
cd harness-cosign && export CARGO_TARGET_DIR=$PWD/../target/m-cosign
cargo build --offline --release --bins
$CARGO_TARGET_DIR/release/bench
$CARGO_TARGET_DIR/release/secrets residue
python3 -I tools/taint.py $CARGO_TARGET_DIR/release/secrets both
```

One case alone: `VCO_SEED=<seed> VCO_FIRST=<case> VCO_CASES=1 cargo test
--offline --release --test cosign <test>`.
