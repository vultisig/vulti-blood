# cosign.rs in Blood (experiment, 2026-12-25)

## State

**Correct, and under Rust's time in every operation** (0.12 to 0.90;
`decisions.md` 13).

All of vulti-core's `cosign.rs` (commit 3f6bfc16) is in Blood:
enrollment, the public shares with and without a co-signer, parts sealed to
its device key, and the proof of holding a share. Same bytes, or the same
error naming the same device, as the real module in 2,249,163
comparisons over two seeds (1,125,496 and 1,123,667), 578,610 of them
refusals, **0 mismatches**. The two pins the core has of it ("co-signer's
parts" and "holds a share", `hash_pins.rs`) come out of Blood byte for byte.
Fourteen broken copies, all caught. All of it was run again on the code as it
is now, with the new copies of `blood/shares` (08f6e04, the last before the freeze) and `blood/seal`
(8c2c6ee). Linux x86-64 only.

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

`harness/cosign/sync-copies.sh --check` tells a stale copy.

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

Differential (`harness/cosign/results/`), first seed:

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
| k not masked (for the lower id) | 1 | tampered 198/6271 |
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

7 of the 14 pass all of Blood's own tests. `harness/cosign/tools/broken.py` makes them.

**A fault of the harness, found and mended.** The first full run read its
slice from the wrong variable, so each of 12 slices ran all the cases: it
would have been counted 12 times. It was stopped and thrown away. `sum.py`
now refuses slices that overlap or leave a gap, here and for shares and
unlock, whose totals were checked again and were right.

## Constant time

**Read** (release, x86-64, `objdump`): `enroll_part`, and `prove_holds`
in the export it is inlined into, branch on ids, counts, room, runtime
flags, whether there is a `k`, whether a draw is below n and whether R is the
identity. Which mask is subtracted depends on the ids. No division; the loads
by a register index are of the participants' ids, the bits kept of them, and
lengths in the hash's buffer. `enroll_finish`,
`seal_part` and `open_part` were counted (no division), not read line by line.

Read again on the code as it is now, for Blood's own back end; with clang the
functions were counted (no division).

**Watched** (valgrind, on both back ends; the masks' seed and the random bytes marked secret):
`enroll_part` 0 places, `seal_part` 3, `prove_holds` 4, all of them a draw
below n or a point the identity. No address depends on a marked value. The
shares could not be marked: they come in as JSON.

**Not checked:** arm64; `enroll_finish` and `open_part` under valgrind;
`blood/seal` beyond its own report.

## What is left behind

What is on the stack after a call, in any form the side holds the secret in:
whole copies, the longest run in one place, and how many different bytes of the
secret can be put together from every run of 8 or more. Ten sets of secrets;
the row given is the form that shows most. Every form, and the clang back end,
are in `results/residue-linux-x86_64.txt`. Only the stack is searched, not the
heap or registers.

| Call | Secret (bytes) | Blood: copies, longest, different | Rust: copies, longest, different |
|---|---|---|---|
| `enroll_part` | the key share (48) | 2, 48, 48 | 1, 48, 48 |
| `enroll_part` | its share of k (32) | 2, 32, 32 | 1, 32, 32 |
| `enroll_part` | Lagrange coefficient x key share (48) | 1, 48, 48 | 0, 33, 33 |
| `enroll_part` | Lagrange coefficient x share of k (32) | 1, 32, 32 | 0, 8, 8 |
| `enroll_part` | the answer: x of the part (48) | 4, 48, 48 | 2, 48, 48 |
| `enroll_part` | the answer: k of the part (32) | 3, 32, 32 | 1, 32, 32 |
| `enroll_part` | the masks, minus the masks, their seed | none | none |
| `enroll_finish` | the new share (48) | 3, 48, 48 | 2, 48, 48 |
| `enroll_finish` | its share of k (32) | 3, 32, 32 | 0, 8, 32 |
| `enroll_finish` | x and k of the two parts | none | none |
| `seal_part` | x of the part (48) | 2, 48, 48 | none |
| `seal_part` | k of the part (32) | 2, 32, 32 | none |
| `seal_part` | the ephemeral scalar (32) | none | 0, 16, 16 |
| `seal_part` | the x agreed with the device key (32) | 1, 32, 32 | none |
| `open_part` | x of the part (48) | 1, 48, 48 | 0, 40, 48 |
| `open_part` | k of the part (32) | 3, 32, 32 | 0, 24, 32 |
| `open_part` | the x agreed with the device key (32) | none | 0, 17, 17 |

**Products and sums of a secret with a public value** were added after the
fork session found one here on stock Blood (`reports/fork/scrub.md`). Each
gives the secret by itself. Lagrange coefficients are worked out from public
ids, so the first two products above give the member's shares; the agreed x
opens the sealed part. `enroll_part` was run for the lower id and the higher
(whose masks are subtracted): the same
counts, but that no Lagrange x share of k was found for the higher. Products before their reduction mod n were
not looked for.

**Since the first version** the counts of secrets went down or stayed. What
went up is `enroll_part`'s answer, x from 2 to 4 and k from 1 to 3 with the
last `blood/shares`: the function is no longer put inline. The answer is
masked and gives nothing without the seed or the other part. Forcing it inline
was tried: x falls back to 2, but one more copy of the member's share of k
stays, which is worse. `enroll_part` subtracts the higher id's
masks where Rust negates them and adds: the same number, and the negated mask
does not stay on the stack, as it did with the new shares until then: with
the part, which is the answer, it gives the share. `enroll_part` took 0.53 of
Rust's time before and after (`decisions.md` 14).

**Blood leaves more whole copies than Rust here.** The cause is taken to be the
known one: a value returned or moved by value stays in the slot it came
through, and the wipe clears another (`decisions.md` 11). It was not traced
slot by slot. Rust's fragments of 32 out of 32 or 48 out of 48 bytes are the
whole secret too, in pieces.

## The nonce that `prove_holds` leaves

**The port leaves it where the Rust clears it.** Both sources wipe `w` before
they return (`w.zeroize()` in Rust, `defer w.wipe()` here); in Rust nothing of
it was found, in Blood a whole copy stays.

| Secret, form (48 bytes) | Blood: copies, longest, different | Rust: copies, longest, different |
|---|---|---|
| the nonce w, Montgomery | **1, 48, 48** | 0, 0, 0 |
| the nonce w, plain limbs | 0, 0, 0 | 0, 0, 0 |
| the nonce w, big-endian bytes | 0, 0, 0 | 0, 0, 0 |
| the key share, Montgomery | **2, 48, 48** | 0, 0, 0 |
| challenge x key share, Montgomery | **1, 48, 48** | 0, 24, 24 |

The same counts in all ten sets, and on both of Blood's back ends (its
built-in LLVM and `BLOOD_RELEASE_CC=clang`). Linux x86-64, release.

What it is worth to someone who reads that stack: the proof is s = w + c x
with s and c public, so w gives the key share x = (s - w) / c. The same call
also leaves x itself twice, and c x once, which gives x because c is public:
wiping the nonce alone would not be enough. **Of c x the Rust leaves half too**
(24 bytes in a row): `c * share.secret` is a temporary that `w.zeroize()` does
not reach. For the owner; nothing was changed.

The port is not reshaped for it (`decisions.md` 11): these rows are a test
case for the compiler's scrub, which has to bring all five to 0, 0, 0. The
search can see it: its controls find 1, 48, 48 for a secret left, 0, 24, 24
for one half wiped and nothing for one wiped.

## Speed against Rust

Intel Xeon 2.10 GHz (4 cores, a cloud machine, load 0.9 when it started),
release, Rust with LTO, through the same byte-level wrappers: reading and
writing JSON is in it. 20 sets of keys, seeds and random bytes, another one
each call; median of 31 rounds, the sides in turn. "Before" is the ratio of
the first version, timed with one fixed input.

| Operation | Rust µs | Blood µs | Before | Blood / Rust | with clang |
|---|---|---|---|---|---|
| enroll_part | 18.5 | 9.8 | 3.19 | **0.53** | 0.52 |
| enroll_finish | 1524.3 | 621.4 | 0.79 | **0.41** | 0.41 |
| with_cosigner | 1089.0 | 576.3 | 0.79 | **0.53** | 0.54 |
| without_cosigner | 10.5 | 4.4 | not timed | **0.41** | 0.39 |
| next_id | 6.4 | 2.7 | not timed | **0.43** | 0.47 |
| seal_part | 292.4 | 186.8 | 0.96 | **0.64** | 0.64 |
| open_part (with the key) | 186.7 | 167.5 | 0.98 | **0.90** | 0.90 |
| prove_holds | 575.4 | 71.1 | 0.77 | **0.12** | 0.13 |
| verify_holds | 1036.9 | 344.2 | 0.71 | **0.33** | 0.34 |

`enroll_part` was slow for its two inversions, which were plain powers;
blood/p256 and blood/p384 have a faster one now. `is_cosigner`, one
comparison of the id with two numbers, was not timed.

## Which library

Every result of the present code is of `libvco_cosign.a`, `--emit staticlib`. SHA-256,
first 16 digits: Blood's built-in LLVM `b57dc69dc9a63bdd`, `BLOOD_RELEASE_CC=clang`
`f7a28cb21c61a2c4`. Two different files, and each came out the same when built again.
The differential and the broken copies ran on the built-in one only; speed,
residue and the watching on both.

## How to rerun

```sh
export PATH="$HOME/.blood/bin:$PATH" BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
(cd blood/cosign && blood test && blood test --release)
harness/cosign/build-blood.sh
harness/cosign/run-full.sh <folder> [seed] [percent]     # about 15 minutes on 4 cores
python3 -I harness/cosign/tools/broken.py <scratch folder> 0/1
cd harness/cosign && export CARGO_TARGET_DIR=$PWD/../target/m-cosign
cargo build --offline --release --bins
$CARGO_TARGET_DIR/release/bench
$CARGO_TARGET_DIR/release/secrets residue
python3 -I tools/taint.py $CARGO_TARGET_DIR/release/secrets both
```

One case alone: `VCO_SEED=<seed> VCO_FIRST=<case> VCO_CASES=1 cargo test
--offline --release --test cosign <test>`.
