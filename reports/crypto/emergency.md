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
| `blood/emergency/emergency.blood` | 615 | the module |
| `parts_p384.blood`, `parts_ed.blood` | 39 | see below |
| `seam.blood` | 240 | one C function, 16 operations |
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
| members-as-given | small | 3,345 / 5,000 |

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

## Speed

One thread, median of 15 runs, Intel Xeon 2.30 GHz (shared cloud machine), Rust
with LTO. Reading and writing the shares' JSON is in both columns.

| Work | Blood | Rust | Blood / Rust |
|---|---|---|---|
| seal_emergency_key (2^20 rounds) | 100577.8 µs | 106744.5 µs | 0.94 |
| open_emergency_key (2^20), share_for | 101318.5 µs | 106522.7 µs | 0.95 |
| open_emergency_key (2^10), share_for | 758.7 µs | 667.9 µs | 1.14 |
| is_emergency_key | 0.5 µs | 0.7 µs | 0.80 |
| HiddenKey seal | 280.2 µs | 134.9 µs | 2.08 |
| HiddenKey open, share_for | 695.4 µs | 593.9 µs | 1.17 |
| HiddenKey open twice, restore_pair | 2705.2 µs | 3353.7 µs | 0.81 |

The static library is 2,455,880 bytes with its runtime and all copies.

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
