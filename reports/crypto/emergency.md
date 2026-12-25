# emergency.rs in Blood (experiment, 2026-12-25)

## State

**Done.** vulti-core's `emergency.rs` (`3f6bfc16`) is in `blood/emergency`, all
of it but its calls into `picture.rs`. It gives the same answer as the Rust,
and takes the same random bytes, in **15,974,157 comparisons over two seeds, 0
mismatches**. The five values the core's `hash_pins.rs` pins in
`emergency_keys` are reproduced byte for byte; the RFC 7914 vector and the
three PBKDF2 pins of the module's own tests too. All 25 deliberately broken
copies are caught. 6 Blood tests pass. Linux x86-64, Blood 0.0.22.

An experiment: nothing here ships, none of it is production ready, and no
cryptographer has read it.

**Open**
- `HiddenKey::find` and `hide`, `gallery_picture`, `gallery_style` and
  `GALLERY` are one-line calls into `picture.rs`, whose ports are
  `blood/picture_key` and `blood/picture_gallery`. They are left to the caller,
  who makes a key of what `find` gives with `HiddenKey.from_bytes`. This
  harness does not run them.
- Copies of the shares and of the hidden key stay on the stack (below); the
  port is not reshaped for that (`reports/decisions.md`, 11).
- Only x86-64 was built, run and read.

**For the owner** (nothing was changed; the port does what Rust does)
1. **The optimiser can remove a wipe whole.** The port of
   `seal3::off_the_stack` first lost its overwrite: in the release build
   nothing called the function that zeroes 96 KiB, since `volatile_zero` on its
   own local array looked like no effect at all. Found by the residue check,
   confirmed in the machine code, fixed here by giving a byte back that the
   compiler cannot know. A case for the compiler fork (`vulti/scrub`): any
   Blood function that does nothing but wipe its own locals is at risk.
2. **Rust leaves secrets too.** On this machine, after the real module's
   calls: the stretched passphrase key once (`off_the_stack` gives it back by
   value), the hidden key's cipher key once, and copies of the shares.
3. A scanned text may ask for up to 2^24 rounds, 16 times what is ever written:
   about 1.6 s here, worked out from the time of 2^20, before a wrong
   passphrase is told. By design as far as I can see.

## What is where

| Path | Lines | |
|---|---|---|
| `blood/emergency/emergency.blood` | 630 | the module |
| `parts_p384.blood`, `parts_ed.blood` | 39 | see below |
| `seam.blood` | 364 | two C functions, 16 operations |
| `emergency_tests.blood` | 185 | 6 tests |
| `shares_*.blood` | | copies of `blood/shares` (`da995c2`), by `harness-emergency/sync-copies.sh`; the build runs its `--check` |
| `harness-emergency/` | about 1,700 | both sides, tests, `broken.py`, residue, taint, bench |

No new primitive: PBKDF2, HKDF and ChaCha20-Poly1305 are `std.crypto`'s, the
curves are in `blood/shares`.

`KeyShare`'s fields are private to `shares.s384` and `shares.sed`, and Rust's
`emergency.rs` builds one from parts. The copies are not edited: the two
`parts_*` files add a constructor and three readers in the copies' own
namespaces. `blood/shares` could offer them itself.

`OpenedKey`, `HiddenKey` and `Pair` are linear and must be given to `release`.
Rust's private generic `pair_shares` is only ever used on P-384 and is written
for it.

## Against the Rust

Both sides get the same inputs and random bytes; key shares cross as serde's
JSON. Every case replays from its seed and number
(`harness-emergency/src/run.rs`).

| Test | Cases a seed | Comparisons, both seeds | Mismatches | What |
|---|---|---|---|---|
| opens | 60,000 | 480,000 | 0 | `HiddenKey::open`, `share_for` (both): formats 3 and 4, scalars at and past their ends, wrong ids, keys, epochs, devices with and without a signing root |
| pairs | 30,000 | 120,000 | 0 | `restore_pair`: either order, two epochs, another vault, and lines whose point at 1, 4 or 5 is none |
| small | 100,000 | 3,236,125 | 0 | `HiddenKey` random, equality, bytes, `seal`, `decoy_sealed`; `export_members`, `is_key_id`; random bytes running out |
| every character | 1,114,112 | 9,175,994 | 0 | `trim` on each side of a text, and the count of 8, for every character there is |
| not sealed | 60,000 | 1,440,000 | 0 | every refusal of the four sealing calls, and the random bytes taken first |
| opened | 40,000 | 320,000 | 0 | `open_emergency_key`, `share_for`, `spare_from`: versions 0 to 7, 2^10 to 2^12 rounds, damaged, wrong passphrases |
| parsed | 300,000 | 1,200,000 | 0 | `is_emergency_key`: damaged texts, every count of rounds from 2^8 to 2^26 |
| sealed | 400 | 2,038 | 0 | the four sealing calls at their real 2^20 rounds: the whole text |

Rust keeps an opened key's scalars to itself, so an opened key is compared by
its epoch, its spare and the share (or refusal) `share_for` makes of it. Vaults
are dealt by the harness in the open. Texts and sealed shares that no honest
device writes are made by the harness (`craft`, the same crates).

`VB_REQUIRE_BLOOD=1` was set, though it changes nothing: the library is linked
statically, so no test can skip Blood.

**Broken copies** (`harness-emergency/broken.py`):

| Broken | Caught by | Mismatches / cases |
|---|---|---|
| nonce-before-salt | sealed | 17 / 20 |
| small-hex | sealed | 20 / 20 |
| decoy-checks-first | not_sealed | 3,000 / 3,000 |
| seven-will-do | every_character | 1,390 / 11,142 |
| bytes-not-characters | every_character | 1,378 / 11,142 |
| one-space-unknown | every_character | 2 / 11,142 |
| code-of-five | not_sealed | 328 / 3,000 |
| no-k-is-zero | small | 684 / 5,000 |
| rounds-to-25 | parsed | 303 / 15,000 |
| old-version-refused | parsed | 1,160 / 15,000 |
| passphrase-not-trimmed | opened | 932 / 2,000 |
| spare-not-given | opened | 852 / 2,000 |
| zero-root-is-a-root | opens | 73 / 3,000 |
| root-not-checked | opens | 131 / 3,000 |
| epoch-not-checked | opens | 234 / 3,000 |
| five-first | opens | 42 / 3,000 |
| only-four-tried | opens | 1,219 / 3,000 |
| why-is-told | opens | 1,309 / 3,000 |
| one-order-only | pairs | 464 / 1,500 |
| lagrange-sign | pairs | 927 / 1,500 |
| device-share-not-made | pairs | 835 / 1,500 |
| pair-of-two-epochs | pairs | 114 / 1,500 |
| half-a-key-compared | small | 1,257 / 5,000 |
| decoy-of-another-format | small | 4,774 / 5,000 |
| a-member-twice | small | 2,603 / 5,000 |

**Not tested:** opening texts of 2^13 to 2^19 and 2^21 to 2^24 rounds (their
parsing is); `random_scalar` past its first refused draw; the picture calls.

## Constant time (x86-64)

**Watched** with valgrind (`tools/taint.py`, raw output in `results/`): the
hidden key, the passphrase and the random bytes marked secret, 7 operations.
Each place it named was then looked up in the machine code:

- whether a text or a sealed share opens (`open_into`);
- `opened_of`: whether the root's 32 bytes are all zero, and whether each
  scalar is in range; `decoy_body`: whether a draw is;
- `share_for`: the epoch, whether the point is the device's for 4 or 5, whether
  there is a root and it matches;
- `restore_pair`: the epochs, which order fits, whether a point is none, and
  which of the two keys is number 4;
- `trim` and the count of characters: a passphrase's length and the white
  space at its ends, as in Rust;
- table lookups in `seal_body`: hex digits of the finished text, which is
  what the QR code shows;
- in the JSON the harness asks for: digits of the epoch and of the signing
  root's share (`sharing.md`, item 3).

No other branch or address depended on a secret. The Rust, watched the same
way on three of these operations, branches in the corresponding places, and its
JSON writer looks characters up in a table.

**Not checked:** arm64; reading a key share's JSON; a share given to a sealing
call was not marked (it arrives as JSON), so `body_of` was only read in the
source; `std.crypto` other than by this watching, on a CPU with SHA-NI.

## What is left on the stack

`secrets residue`, whole copies / 8-byte words found below the caller. (Blood
holds NIST scalars in Montgomery form.) Whatever is not listed was not found;
the heap and registers were not searched.

| Operation | Secret | Blood: whole copies / words | Rust: whole copies / words |
|---|---|---|---|
| hidden_random | the hidden key | 1 / 3 | 0 / 0 |
| hidden_seal | the hidden key | 1 / 2 | 0 / 0 |
| hidden_seal | its cipher key | 0 / 0 | 1 / 4 |
| hidden_seal | x, bytes | 0 / 0 | 0 / 2 |
| hidden_seal | x, Montgomery | 2 / 17 | 0 / 0 |
| hidden_seal | k, bytes | 0 / 0 | 1 / 4 |
| hidden_seal | k, limbs | 0 / 3 | 0 / 0 |
| hidden_seal | k, Montgomery | 1 / 4 | 0 / 0 |
| hidden_seal | root, bytes | 3 / 12 | 5 / 27 |
| hidden_open | the hidden key | 1 / 2 | 0 / 0 |
| hidden_open | x, Montgomery | 5 / 30 | 2 / 17 |
| hidden_open | k, limbs | 0 / 0 | 3 / 12 |
| hidden_open | k, Montgomery | 5 / 20 | 0 / 0 |
| hidden_open | root, bytes | 2 / 8 | 2 / 8 |
| hidden_share_for | the hidden key | 1 / 2 | 0 / 0 |
| hidden_share_for | x, Montgomery | 3 / 18 | 3 / 18 |
| hidden_share_for | k, limbs | 0 / 0 | 2 / 9 |
| hidden_share_for | k, Montgomery | 3 / 12 | 0 / 0 |
| hidden_share_for | root, bytes | 1 / 4 | 2 / 8 |
| restore_pair | the hidden key | 1 / 2 | 0 / 0 |
| restore_pair | x, Montgomery | 6 / 36 | 3 / 18 |
| restore_pair | k, bytes | 0 / 0 | 0 / 2 |
| restore_pair | k, limbs | 0 / 0 | 3 / 13 |
| restore_pair | k, Montgomery | 6 / 24 | 0 / 0 |
| restore_pair | root, bytes | 2 / 8 | 1 / 4 |
| open | x, Montgomery | 5 / 30 | 2 / 22 |
| open | k, limbs | 0 / 0 | 4 / 16 |
| open | k, Montgomery | 5 / 20 | 0 / 0 |
| open | root, bytes | 2 / 8 | 3 / 12 |
| decoy_key | the stretched key | 0 / 0 | 1 / 4 |

The passphrase and its two HMAC states were not found on either side. Blood's
copies are the known ones: a value returned or moved by value stays in the
slot it came in. The hidden key's is one register spill in `from_bytes`, read
in the machine code.

## Speed against Rust

One thread, a shared cloud machine (Intel Xeon 2.30 GHz, 4 cores), load about
1, nothing else of mine running. Blood and Rust alternate, 31 of each; the
ratio is the median of the 31. Three such runs: the middle one, and the range.
Inputs are read once, outside the loop; random bytes are the system's.

| Operation | Rust µs | Blood before µs | Blood now µs | Ratio before | Ratio now | Ratio now, clang |
|---|---|---|---|---|---|---|
| `seal_emergency_key` | 119430.851 | 112612.811 | 118309.856 | 0.98 | 0.97 (0.94 to 1.03) | 1.01 (1.00 to 1.03) |
| `decoy_emergency_key` | 118001.813 | 114875.045 | 113696.572 | 1.00 | 0.97 (0.96 to 0.99) | 1.01 (1.00 to 1.20) |
| `seal_emergency_code` | 115308.826 | 112624.605 | 118120.223 | 0.98 | 0.99 (0.97 to 1.02) | 1.01 (1.00 to 1.03) |
| `decoy_emergency_code` | 115071.181 | 112777.763 | 113697.711 | 0.98 | 0.97 (0.96 to 1.19) | 1.01 (1.00 to 1.03) |
| `open_emergency_key`, 2^20 rounds | 111866.507 | 113230.650 | 110567.837 | 0.97 | 0.99 (0.99 to 1.11) | 1.00 (0.99 to 1.03) |
| `open_emergency_key`, 2^10 rounds | 113.215 | 111.268 | 109.998 | 0.95 | 0.97 (0.97 to 1.09) | 0.98 (0.98 to 1.01) |
| `is_emergency_key` | 0.630 | 0.242 | 0.241 | 0.36 | 0.38 (0.38 to 0.39) | 0.38 (0.37 to 0.38) |
| `OpenedKey::share_for` | 433.804 | 420.231 | 387.076 | 0.88 | 0.89 (0.89 to 0.89) | 0.89 (0.85 to 0.89) |
| `restore_pair` | 3394.052 | 2824.886 | 2786.418 | 0.81 | 0.82 (0.81 to 0.82) | 0.82 (0.81 to 0.82) |
| `HiddenKey::random`, `to_bytes` | 0.224 | 0.216 | 0.223 | 0.98 | 0.98 (0.97 to 0.98) | 0.97 (0.96 to 0.97) |
| `HiddenKey` equality | 0.001 | 0.003 | 0.001 | 4.19 | 0.72 (0.71 to 0.72) | 0.72 (0.72 to 0.72) |
| `HiddenKey::seal` | 2.316 | 0.840 | 0.842 | 0.36 | 0.37 (0.36 to 0.37) | 0.36 (0.36 to 0.37) |
| `HiddenKey::decoy_sealed` | 0.545 | 0.540 | 0.541 | 1.00 | 0.99 (0.97 to 0.99) | 0.99 (0.97 to 0.99) |
| `HiddenKey::open` | 3.468 | 0.761 | 0.787 | 0.22 | 0.22 (0.22 to 0.23) | 0.22 (0.22 to 0.23) |
| `HiddenKey::spare_from` | 3.500 | 0.796 | 0.790 | 0.23 | 0.23 (0.23 to 0.25) | 0.23 (0.23 to 0.25) |
| `export_members` | 0.018 | 0.085 | 0.014 | 4.59 | 0.79 (0.78 to 0.94) | 0.74 (0.73 to 0.77) |

**No operation is over 1.00** in a release build; with clang the 2^20-round
rows are 1.00 to 1.01. The PBKDF2 rows are all std's PBKDF2 against the
core's loop and lie close to it: single runs came out as high as 1.19 and as
low as 0.93 on this shared machine, but five more runs in a row of
`open_emergency_key` gave 0.98 to 1.00, and Blood runs 17 % fewer instructions
there (callgrind, 20 openings: 130.8 against 158.2 thousand million).

**Which back end.** "Ratio now" and everything else in this report is Blood's
built-in LLVM, what a release build uses. The last column is the same source
built with `BLOOD_RELEASE_CC=clang` (18), three runs. Taint on both names the
same 18 places. Residue with clang: one or two copies more in a few rows
(`hidden_share_for`, the root: 2 instead of 0; `hidden_open` and `open`: one
more of x, k and the root). Also with clang, one seed: 7,987,129
comparisons, 0 mismatches, the five pins; 25 of 25 broken copies caught.

**The 2.08 reported before was not `HiddenKey::seal`.** That bench read a key
share's JSON at every call. Reading one with a signing root takes about 280 µs,
88 % of it `shares.ced.decode` and 77 % the torsion check of its Ed25519 points
(`frost.edwards.is_torsion_free`): `blood/shares` and `blood/frost`, to be
optimised there. The operation itself takes 0.37 of Rust's time.

**What was done:** `export_members` puts the ids in place as they come instead
of going through a table of 256; two hidden keys are compared as two 64-bit
words each, still without a branch (read in the machine code: one `vptest`).

**Rerun after the change:** both seeds, 15,974,157 comparisons, 0 mismatches; 25
of 25 broken copies (two rewritten for the new code); the five pins; taint: the
same answers; residue: within one copy of the table above, up and down, on
both sides (the bench's own export changes what is inlined).

The static library is 2,581,330 bytes with its runtime and all copies.

## Commands

```
export PATH="$HOME/.blood/bin:$PATH" BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
(cd blood/emergency && blood check && blood test)
harness-emergency/build-blood.sh
cd harness-emergency
cargo test --profile diff -- --nocapture --test-threads=1     # VE_SEED, VE_PERCENT, VE_FIRST, VE_CASES; about 4 minutes on 4 cores
python3 -I broken.py <scratch folder outside the repo>
cargo build --release --bins
target/release/bench
target/release/secrets residue
python3 -I tools/taint.py target/release/secrets blood
```
