# unlock.rs in Blood (experiment, 2026-12-25)

## State

**Correct, and under Rust's time in every operation** (0.41 to 0.82;
`decisions.md` 13).

All of vulti-core's `unlock.rs` (commit 3f6bfc16) is in Blood, on
P-384, P-256 and Ed25519: `partial_unlock`, `combine`, and the JSON of a
`PartialUnlock`. Same bytes, or the same error naming the same device, as the
real module in 2,276,150 comparisons over two seeds (1,138,200 and 1,137,950),
870,925 of them refusals, **0 mismatches**. The core's stored partials
(`known_answers.json`) combine to its stored point, and its pin "partial
unlock" (`hash_pins.rs`) comes out of Blood byte for byte. Twelve broken
copies, all caught. All of it was run again on the code as it is now: with
the overwriting mended (below), the new copy of `blood/shares` (08f6e04, the last before the freeze) and
the tables of the base points. Linux x86-64 only.

Nothing here ships and nothing is production ready: no cryptographer has
reviewed it.

**Open:** arm64 not built or read. `overwrite_stack` works for the frames
below it, no more ("What is left behind").

**A fault that was found and mended.** On Ed25519 the optimiser had once left
the CALL of `overwrite_stack` out. (Seen first by the emergency session in its
own port.) The function gives a byte that its caller keeps now, and
`tools/overwrite.py`, run by every build, looks for the calls: it failed on
that library and passes on this one, on Blood's own back end and on clang.

**For the owner:** nothing new in `unlock.rs`. The two notes of `sharing.md`
about JSON reach here too: a too short hex `s` in a stored or sent proof is
read as another number (and then refused, as the proof fails), and writing an
Ed25519 scalar takes a time that depends on it (here `s`, which is public).

## What it is

| File | Lines | |
|---|---|---|
| `blood/unlock/unlock_p384.blood` | 153 | unlock.rs; the copies for the other two curves are generated |
| `blood/unlock/stack.blood` | 20 | `BadPartial`; `overwrite_stack`, the second half of seal3.rs `off_the_stack` |
| `seam.blood`, `seam_curve_p384.blood` | | 3 C functions for the harness |
| `unlock_tests.blood` | | 4 tests |
| `shares_*.blood` | | the copy of `blood/shares` (`harness/unlock/sync-copies.sh --check`) |

**To build on it:** copy `unlock*.blood` (not the tests) and `stack.blood`
beside your copy of `blood/shares`, with `unlock.shares.` turned into your
own name for that copy: one copy of shares for all, or the types differ.
`combine` fails with `shares.Error` or `unlock.BadPartial { device }`.
`partial_unlock` needs `shares.Vc` and draws one scalar.

Kept exactly: the device's own verification share is looked for first, then
the point is made, and only then is a random number drawn; only the first
`threshold` partials are looked at, in the order given; ids are checked
before epochs, a partial's epoch before its proof; a member's verification
share goes before a co-signer's of the same id; a partial whose id is unknown
is `BadPartial`.

## Tests

Blood: 4 of 4, dev and `--release`. No test can be skipped for want of the
Blood library: it is linked statically (`build.rs`), and the older kit's
`VB_REQUIRE_BLOOD` is not used.

Differential (`harness/unlock/results/`), first seed:

| Part | P-384 | P-256 | Ed25519 |
|---|---|---|---|
| Whole unlocks: contributions and sums | 79,450 | 79,175 | 79,575 |
| Something wrong, 21 kinds for `combine`, 6 for a share | 100,000 | 100,000 | 100,000 |
| JSON read and written, half of it changed | 200,000 | 200,000 | 200,000 |

In a whole unlock Blood's partials and Rust's are mixed at random and both
sides combine the mix; about one in four has a co-signer taking part; one in
ten is checked against x·R worked out by the curve's crate.

**Broken copies**, each on 2% of the cases (mismatches of comparisons):

| The one change | Blood tests that fail, of 4 | Differential |
|---|---|---|
| threshold not checked | 1 | tampered-25519 52/2000, tampered-256 66/2000, tampered-384 75/2000 |
| the first equation not checked | 1 | tampered-25519 80/2000, tampered-256 78/2000, tampered-384 82/2000 |
| the second equation not checked | 1 | tampered-25519 77/2000, tampered-256 66/2000, tampered-384 72/2000 |
| epoch not checked | 1 | tampered-25519 181/2000, tampered-256 177/2000, tampered-384 177/2000 |
| epoch looked at after the proof | 1 | tampered-25519 22/2000, tampered-256 24/2000, tampered-384 30/2000 |
| all partials used, not the first few | 1 | tampered-25519 319/2000, tampered-256 340/2000, tampered-384 295/2000, unlock-25519 68/1575, unlock-256 69/1500, unlock-384 61/1525 |
| the same device twice | 0 | tampered-25519 8/2000, tampered-256 14/2000, tampered-384 9/2000 |
| weighted by another set | 1 | tampered-25519 360/2000, tampered-256 367/2000, tampered-384 311/2000, unlock-25519 412/1575, unlock-256 418/1500, unlock-384 399/1525 |
| the id left out of the hash | 0 | tampered-25519 978/2000, tampered-256 988/2000, tampered-384 996/2000 |
| the ephemeral left out of the hash | 0 | tampered-25519 978/2000, tampered-256 988/2000, tampered-384 996/2000 |
| nonce drawn first | 0 | tampered-25519 50/2000, tampered-256 66/2000, tampered-384 42/2000 |
| co-signers not known | 0 | tampered-25519 199/2000, tampered-256 151/2000, tampered-384 159/2000, unlock-25519 133/1575, unlock-256 62/1500, unlock-384 237/1525 |

5 of the 12 pass all of Blood's own tests. `harness/unlock/tools/broken.py` makes them.

**Two of them passed at first.** With either of the proof's two equations
left out, nothing differed: every forgery tried broke both, as the challenge
is a hash of everything. The harness and the Blood tests now make forgeries
with the challenge worked out again, that satisfy exactly one equation (and a
test that they do). The counts above are of the runs after that.

## Constant time

**Read** (release, x86-64, `objdump`, Blood's own back end): `contribution` for P-384 branches on:
whether the share's own id is known, room for the random bytes, whether a
draw is below n, whether each of three points is the identity, and runtime
flags. No division, no load by a register index. The other two curves are the
same source: counted, not read line by line. `combine` has only public
values and was not read.

**Watched** (valgrind, the random bytes marked secret, 3 curves): 14 places
in Blood, all of them those answers, or whether A1 and A2, which are public,
are the identity, or the digits of the public `s`. No address depends on a
marked value; in Rust some do, in writing JSON. The share itself could not be
marked: it comes in as JSON, and a text reader looks at every character.

**`times_public`** is used for the products of `combine`. On Ed25519 it takes
a time that depends on the NUMBER, which is `s`, a challenge or a Lagrange
coefficient, all public. The points make the vault's secret point: read in
the source (`sum_vartime` of blood/frost), it branches and picks from its
table by the number's digits only, never by the point. `combine` was not
watched, nor its machine code read.

Both back ends were watched: 14 places each, no address.

**Not checked:** arm64; the watching with the share marked.

## What is left behind

Rust overwrites 96 KiB of stack after a contribution, and so does this, by
the same number. What is on the stack after a call: whole copies, the longest
run in one place, and how many different bytes of the secret can be put
together from every run of 8 or more. Ten sets of secrets, the same on both of
Blood's back ends (`results/residue-linux-x86_64.txt`, with every form):

| Curve | Secret (bytes) | Blood: copies, longest, different | Rust: copies, longest, different |
|---|---|---|---|
| P-384 | the key share (48) | 2, 48, 48 | 1, 48, 48 |
| P-256 | the key share (32) | 2, 32, 32 | 0, 25, 32 |
| Ed25519 | the key share (32) | 2, 32, 32 | none |
| all three | the proof's nonce | none | none |
| all three | challenge x key share | none | none |

The last row is there because `prove_holds` of `cosign.md`, which does not
overwrite its stack, leaves that product, and the challenge is public. It is
the only product or sum of a scalar secret with a public value here (the sum
s and the point are the answer). For Ed25519 the 52-bit words curve25519-dalek
multiplies in were looked for too, and the nonce's 64 random bytes. Products
before their reduction mod n were not, nor what `combine` leaves of the
point it makes.

No nonce is found on either side. That alone does not show the overwriting
works: none was found on Ed25519 before the fault was mended either. The
copies of the share are in the frames ABOVE it, where the harness's exported
function reads the share from JSON and releases it; `KeyShare.release` wipes
the variable and not the slots it was moved through (`seal.md`,
`decisions.md` 11). A caller that holds a `KeyShare` in Blood has them too.

## Speed against Rust

Intel Xeon 2.10 GHz (4 cores, a cloud machine, load 1.3 when it started),
release, Rust with LTO, through the same byte-level wrappers: reading and
writing JSON is in it. 20 sets of keys, ephemeral points and random bytes,
another one each call; median of 31 rounds, the sides in turn. "Before" is the
ratio of the first version, timed with one fixed input.

| Operation | Rust µs | Blood µs | Before | Blood / Rust | with clang |
|---|---|---|---|---|---|
| P-384 partial_unlock | 1588.9 | 646.0 | 0.78 | **0.41** | 0.41 |
| P-384 combine | 4123.9 | 1892.2 | 0.73 | **0.46** | 0.46 |
| P-384 partial read, written | 7.0 | 2.9 | not timed | **0.42** | 0.41 |
| P-256 partial_unlock | 410.8 | 171.0 | 1.05 | **0.42** | 0.41 |
| P-256 combine | 1401.9 | 651.6 | 0.97 | **0.46** | 0.46 |
| P-256 partial read, written | 5.4 | 2.3 | not timed | **0.43** | 0.43 |
| Ed25519 partial_unlock | 429.0 | 353.7 | 2.15 | **0.82** | 0.81 |
| Ed25519 combine | 877.4 | 646.4 | 2.15 | **0.74** | 0.76 |
| Ed25519 partial read, written | 134.6 | 110.9 | not timed | **0.82** | 0.82 |

## Which library

Every result of the present code is of `libvun_unlock.a`, `--emit staticlib`. SHA-256,
first 16 digits: Blood's built-in LLVM `9f42eef8af38564b`, `BLOOD_RELEASE_CC=clang`
`5982572a76ec58d8`. Two different files, and each came out the same when built again.
The differential and the broken copies ran on the built-in one only; speed,
residue and the watching on both.

## How to rerun

```sh
export PATH="$HOME/.blood/bin:$PATH" BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
(cd blood/unlock && blood test && blood test --release)
harness/unlock/build-blood.sh
harness/unlock/run-full.sh <folder> [seed] [percent]     # about 15 minutes on 4 cores
python3 -I harness/unlock/tools/broken.py <scratch folder> 0/1
cd harness/unlock && export CARGO_TARGET_DIR=$PWD/../target/m-unlock
cargo build --offline --release --bins
$CARGO_TARGET_DIR/release/bench
$CARGO_TARGET_DIR/release/secrets residue
python3 -I tools/taint.py $CARGO_TARGET_DIR/release/secrets both
```

One case alone: `VUN_SEED=<seed> VUN_FIRST=<case> VUN_CASES=1 cargo test
--offline --release --test unlock <test>`.
