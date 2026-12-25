# unlock.rs in Blood (experiment, 2026-12-25)

## State

**Correct, but SLOW on Ed25519** (2.15 times Rust's time, `decisions.md` 13;
it waits for `blood/shares` to take the faster `blood/frost`).

**One fault found after the full runs, mended.** On Ed25519 the optimiser had
left the CALL of `overwrite_stack` out, so nothing was overwritten there; on
P-384 and P-256 it was there. (Seen first by the emergency session in its own
port.) The function now gives a byte that its caller keeps, and
`tools/overwrite.py`, run by every build, looks for the calls: it fails on the
old library and passes on the new one, built by Blood's own back end and by
clang. The full counts below are of the library BEFORE that change; after it
only 5% was run (56,775 comparisons, a third seed, 0 mismatches). Both seeds
will be run again with the next copy of `blood/shares`.

All of vulti-core's `unlock.rs` (commit 3f6bfc16) is in Blood, on
P-384, P-256 and Ed25519: `partial_unlock`, `combine`, and the JSON of a
`PartialUnlock`. Same bytes, or the same error naming the same device, as the
real module in 2,276,150 comparisons over two seeds (1,138,200 and 1,137,950),
870,925 of them refusals, **0 mismatches**. The core's stored partials
(`known_answers.json`) combine to its stored point, and its pin "partial
unlock" (`hash_pins.rs`) comes out of Blood byte for byte. Twelve broken
copies, all caught. Linux x86-64 only.

Nothing here ships and nothing is production ready: no cryptographer has
reviewed it.

**Open:** arm64 not built or read. `overwrite_stack` works for the frames
below it, no more ("What is left behind").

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
| `shares_*.blood` | | the copy of `blood/shares` (`harness-unlock/sync-copies.sh --check`) |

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

Differential (`harness-unlock/results/`), first seed:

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

5 of the 12 pass all of Blood's own tests. `harness-unlock/tools/broken.py` makes them.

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
| P-256 | the key share (32) | 3, 32, 32 | 0, 25, 32 |
| Ed25519 | the key share (32) | 2, 32, 32 | none |
| all three | the proof's nonce | none | none |
| all three | challenge x key share | none | none |

The last row is there because `prove_holds` of `cosign.md`, which does not
overwrite its stack, leaves that product, and the challenge is public. It is
the only product or sum of a scalar secret with a public value here (the sum
s and the point are the answer). For Ed25519 the 52-bit words curve25519-dalek
multiplies in were looked for too, and the nonce's 64 random bytes. Products
before their reduction mod n were not.

No nonce is found on either side. That alone does not show the overwriting
works: none was found on Ed25519 before the fault was mended either. The
copies of the share are in the frames ABOVE it, where the harness's exported
function reads the share from JSON and releases it; `KeyShare.release` wipes
the variable and not the slots it was moved through (`seal.md`,
`decisions.md` 11). A caller that holds a `KeyShare` in Blood has them too.

## Speed

Intel Xeon 2.10 GHz (cloud machine, load 1.4 when it started), release, Rust
with LTO, median of 31 runs of 20 calls, through the same byte-level wrappers:
reading and writing JSON is in it.

| Step | Blood µs | Rust µs | Blood / Rust |
|---|---|---|---|
| 384 partial_unlock | 1263.9 | 1627.9 | 0.78 |
| 384 combine | 3921.0 | 5359.7 | 0.73 |
| 256 partial_unlock | 475.4 | 451.4 | 1.05 |
| 256 combine | 1375.5 | 1421.7 | 0.97 |
| 25519 partial_unlock | 918.6 | 427.2 | 2.15 |
| 25519 combine | 1856.8 | 864.9 | 2.15 |

## How to rerun

```sh
export PATH="$HOME/.blood/bin:$PATH" BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
(cd blood/unlock && blood test && blood test --release)
harness-unlock/build-blood.sh
harness-unlock/run-full.sh <folder> [seed] [percent]     # about 15 minutes on 4 cores
python3 -I harness-unlock/tools/broken.py <scratch folder> 0/1
cd harness-unlock && export CARGO_TARGET_DIR=$PWD/../target/m-unlock
cargo build --offline --release --bins
$CARGO_TARGET_DIR/release/bench
$CARGO_TARGET_DIR/release/secrets residue
python3 -I tools/taint.py $CARGO_TARGET_DIR/release/secrets both
```

One case alone: `VUN_SEED=<seed> VUN_FIRST=<case> VUN_CASES=1 cargo test
--offline --release --test unlock <test>`.
