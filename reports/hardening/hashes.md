# Hash crates: sha1 0.11, sha2 0.11, hkdf 0.13, hmac 0.13

Branch `harden-hashes` (local, not pushed), worktree
`/Users/dev/Dev/Vulti/worktrees/harden-hashes`, from `336499a`:

| Commit | What |
|---|---|
| `a88fdc710045b271a3e415f9c8af99781fd647bc` | Tests only: the pins. Passes on the old crates |
| `917fc4e291e99e1a3f30a28cb418de1b42ba9c65` | The upgrade. The pins pass, unchanged |

**Result: no output byte changed in anything pinned. SHA-256 work is 4 to 6
times faster on this Mac, and binary size is about the same. Two things to do
before a release: regenerate `site/licences.txt`, and change one word if
`harden-totp` is merged too (both at the end).**

## Why

`sha1` 0.10 has no ARM code, and `sha2` 0.10 uses ARM's SHA instructions only
with its `asm` feature, which Vulti did not set. So on every phone and Apple
silicon Mac the core's own hashing ran in software. P-256 and P-384 already
brought `sha2` 0.11, which finds the instructions at run time.

## Downloaded

Exactly two crates, both RustCrypto; the registry cache listing before and
after differs by these two files. Their SHA-256 matches `Cargo.lock`.

| Crate | SHA-256 |
|---|---|
| `sha1` 0.11.0 | `aacc4cc499359472b4abe1bf11d0b12e688af9a805fa5e3016f9a386dc2d0214` |
| `hkdf` 0.13.0 | `4aaa26c720c68b866f2c96ef5c1264b3e6f473fe5d4ce61cd44bbe913e553018` |

## The pins

`crates/vulti-core/tests/hash_pins.rs` (9 tests, 71 pinned outputs) calls
Vulti's public functions with made-up inputs and a fixed random source.
Outputs of up to 64 bytes are pinned whole, longer ones by length and a
128-bit FNV-1a. The outputs were the same in two captures.

| Construct | Pinned through |
|---|---|
| SHA-1 | `breach_prefix`, `breach_count` |
| SHA-256 | `blob_id`, `share::digest`, `ssh::fingerprint`, passkey rpIdHash, accepted ids, log, fingerprint, sketch |
| SHA-256/384/512 to a scalar | dealings on P-256, P-384 and Ed25519, partial unlock, co-signer parts and proof, SSH key tweak |
| HMAC-SHA-1/256/512 | `code_at` (RFC 6238), `piece_for`, record tag, co-sign proof, activity filler and copy ids |
| HKDF | both seals, quick store, vault slots, vault keys and wrap, decoy vault, picture key |
| Transcripts and key schedule | a whole pairing: both messages, the code, sealed messages, roster digits |
| PBKDF2 over `compress256` | emergency keys with passphrases of 28 and 96 bytes |
| Standards | FIPS 180 examples (SHA-1, 256, 384, 512), RFC 2202 (cases 1, 2, 3, 6, 7), RFC 4231 (1, 2, 3, 6), RFC 5869 (1 to 3), RFC 6238 |

Two in-crate tests cover what nothing public shows. Their expected values come
from **separate Python code**, not from the crates:

- `emergency::tests::compression_is_pinned`: the state words after one block,
  a two-block hash, a chain of 200 more compressions, and PBKDF2 for keys of
  8, 64 and 65 bytes. Same function, state layout and byte order.
- `picture::hidden::tests::check_layout_and_scrambles_are_pinned`.

**Not pinned:** the in-memory cache key in `vault.rs` (never leaves the
process). RFC 4231 cases 4, 5 and 7 and RFC 2202 cases 4 and 5 are not in the
test.

## What changed in the code

- `emergency.rs`: `sha2::compress256` is now `sha2::block_api::compress256`,
  which takes `[u8; 64]` blocks.
- `activity.rs`, `totp.rs`, `vault.rs`, `emergency.rs`: `new_from_slice` moved
  from `Mac` to `KeyInit`, so that is imported or named.
- `Cargo.toml`: the four versions; `zeroize` on for `sha1`, `sha2`, `hmac`.
- `docs/DEPENDENCIES.md`: versions, and 136 crates, was 137.

`Cargo.lock`: `sha1` 0.10.7 to 0.11.0, `hkdf` 0.12.4 to 0.13.0, `hmac` 0.12.1
gone (0.13.0 was there already); `zeroize` is now a dependency of `digest`
0.11.3 and `block-buffer` 0.12.1. Cargo also wanted to move bindgen's `syn`
from 2 to 3; I put that line back, and `--locked` accepts it.

## Tests

| Run | Result |
|---|---|
| `cargo test --workspace`, before | 400 passed, 0 failed, 6 ignored |
| `cargo test --workspace`, after | 400 passed, 0 failed, 6 ignored; same tests by name |
| `cargo clippy --workspace --all-targets -- -D warnings`, after | clean |
| Pins and known answers with both software backends forced | 10 passed |
| `devices_converge_without_duplicates_over_many_seeds` (ignored by default), after | passed |

The before row already includes the pins. Not run to an end: the other five
ignored tests, all in `picture::hidden`. I started three and stopped them
after several minutes; they test image damage, not hashing.

## SHA instructions

In the release `libvulti_ffi.dylib` on this Mac (aarch64):

| | Before | After |
|---|---|---|
| SHA-1 | software only | `sha1c`, `sha1su0` in `sha1::block_api::compress` |
| SHA-256 | software for the core; instructions only in the 0.11 copy P-256/P-384 use | one copy, with `sha256h` |
| SHA-512/384 | the same split | `sha512h` for the core; software for `frost-ed25519` |

Other systems, **from the crates' source only; nothing was run there**:

| System | SHA-1, SHA-256 | SHA-512 |
|---|---|---|
| macOS, iOS arm64 | always on (Apple ARM64 is taken to have them) | run time (`sysctlbyname`) |
| Android, Linux arm64 | run time (`getauxval`) | run time |
| Windows, Linux, Mac x86-64 | run time (CPUID, SHA-NI) | run time (AVX2, BMI) |
| Android armv7 | software | software |

Where a check fails, the same function goes on to the software rounds. That
path gives the same bytes here (the forced run above). On x86-64 the old
crates already used SHA-NI and AVX2, so expect little gain there.

On Apple systems `cpufeatures` panics if the SHA-512 `sysctl` is missing. The
shipped app already takes that path through P-384, so it is not a new risk.

## Speed

Release build, fastest of all batches in 5 or 6 alternating runs, load
average 14 to 40.

| Operation | Before | After | Gain |
|---|---:|---:|---:|
| HMAC-SHA-256, 64 bytes | 544 ns | 115 ns | 4.8x |
| HMAC-SHA-256, 1 KiB | 2,187 ns | 397 ns | 5.5x |
| HMAC-SHA-1, 8 bytes | 190 ns | 89 ns | 2.1x |
| HMAC-SHA-512, 8 bytes | 548 ns | 299 ns | 1.8x |
| HKDF extract and expand, 32 bytes | 916 ns | 158 ns | 5.8x |
| HKDF expand, 32 bytes | 246 ns | 58 ns | 4.3x |
| `code_at`, SHA-1 | 358 ns | 248 ns | 1.4x |
| `code_at`, SHA-256 | 607 ns | 246 ns | 2.5x |
| `code_at`, SHA-512 | 723 ns | 429 ns | 1.7x |
| Seal 5,000 entries | 2.12 s | 2.09 s | 1.02x |
| Open 5,000 records | 2.20 s | 2.04 s | 1.08x |
| Add 5,000 records to a log | 23.2 ms | 11.1 ms | 2.1x |
| Log fingerprint, 5,000 records | 0.59 ms | 0.11 ms | 5.4x |
| Log sketch, 5,000 records | 1.85 ms | 0.41 ms | 4.5x |
| Seal an emergency key (PBKDF2, 2^20) | 252 ms | 56 ms | 4.5x |

Public-key work dominates sealing and opening, so a user will not notice the
hashes there; those two gains are within what a busy machine can cause.

**The emergency key** has as many iterations as before, so guessing a
passphrase costs an attacker the same. The app now spends 56 ms where it spent
252 ms on this Mac, which leaves room to raise the count: the count is stored
in the key, and readers accept up to 2^24. I did not change it.

## Blood against Rust, `harness-totp`

In a scratch copy, with this upgrade applied to `harden-totp`'s tree. The
committed harness is untouched. Best "fastest" value of 3 runs, in ns:

| Operation | Rust, old crates | Blood | Blood / Rust | Rust, new crates | Blood | Blood / Rust |
|---|---:|---:|---:|---:|---:|---:|
| `code_at`, SHA-1 | 584 | 548 | 0.94x | 444 | 544 | 1.23x |
| `code_at`, SHA-256 | 843 | 520 | 0.62x | 465 | 537 | 1.15x |
| `code_at`, SHA-512 | 974 | 720 | 0.74x | 684 | 735 | 1.07x |
| `piece_for` | 1,094 | 694 | 0.63x | 666 | 683 | 1.03x |

**Blood's lead on codes came from the hash crates.** With the new ones Rust is
faster at `code_at`. The harness's parity and wipe tests pass against the
upgraded Rust.

## Size

Release build, bytes:

| File | Before | After |
|---|---:|---:|
| `libvulti_ffi.dylib` | 7,739,136 | 7,738,720 |
| the same, `strip -x` | 6,272,752 | 6,272,800 |
| its `__text` section | 4,947,432 | 4,947,560 |
| `libvulti_ffi.a` | 74,750,496 | 74,721,984 |
| `vulti-host` | 2,446,976 | 2,429,968 |
| `vulti-relay` | 497,744 | 497,744 |

`sha2` 0.10 stays for `frost-ed25519`: 10,340 bytes, its software SHA-512
(symbols that carry the crate's name; code inlined elsewhere is not counted).
Its SHA-256 (7,776 bytes) and the old SHA-1 (4,192 bytes, now 500) are gone.

## Rust version, wiping, licences

- **Rust version:** `sha1`, `hkdf` and `hmac` need 1.85, `sha2` 0.11 needs
  1.88. The repo sets no minimum; the lock file already had crates that need
  1.91. Here: 1.100.0. CI uses stable.
- **Wiped now when dropped:** the hash state and length, the unread block
  buffer, and HMAC's result object, for SHA-1, SHA-2, HMAC and HKDF. Before,
  none of these were.
- **Still not wiped:** HMAC's padded copy of the key on the stack
  (`get_der_key`), HKDF's extracted key and previous block, and the plain
  arrays a hash returns.
- **Licences:** still MIT or Apache-2.0. The MIT text of `sha1` has a new
  first copyright line (RustCrypto).

## Build scripts

Read only, no cross build run. `scripts/` and the workflows pin no Rust
version, CPU feature, `RUSTFLAGS` or hash crate, so I found nothing this
breaks. **Not compiled here:** Android, iOS, watchOS (including `arm64_32`),
Windows, Linux.

## To do if this is taken

1. Run `scripts/build-licences.py`. `site/licences.txt` still names the old
   versions, so `scripts/release-check.py` will refuse a release. It downloads
   from many places, which was outside my permission.
2. Merging with `harden-totp`: `totp.rs` conflicts on the `use hmac` line.
   Keep `harden-totp`'s line, and in its `hmac` helper change
   `<M as Mac>::new_from_slice` to `<M as KeyInit>::new_from_slice`.
3. Let CI build the other systems before a release.
