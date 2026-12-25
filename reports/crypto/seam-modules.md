# vaults, blob, share and device over the crypto seam: speed against Rust

EXPERIMENT, 2026-12-25, Linux x86-64. Nothing here ships. The port itself is
reports/phase-6/seam.md; this is the work on its speed by owner decision 13.

**State: SLOW**, by a hundredth: nothing is over 1.00 but `vaults`' `derive`, which is **1.01** and
whose excess is in the seam, not in Blood (below). Rows at 1.00 are even: they
fall on either side from run to run.

## What had been measured before was mostly the harness

`vc_kit`'s benchmark looked each Blood function up by its name, asked the seam
for a mark and released what was made since around every single call, and did
none of that for Rust: about 3 us. The ratios of 13 and 6 were that. Now both
sides are called alike, in turn, and handles are checked once a row. What is
under a microsecond is looped inside a library of its own
(`crypto-seam/bench-small.sh`, `harness-{vaults,blob}/bench/bench.blood`), so the
library that is searched for secrets has no benchmark in it.

## Speed against Rust

4-core Xeon 2.10 GHz, a shared cloud machine whose speed changes by up to half
for seconds at a time; load average about 1.1, the benchmark itself. Release, the
Rust with LTO. Medians of 60 or 61 runs, both sides in turn; the ratio of the
fastest runs in brackets. "Old rows": the earlier speed column.
"Before" is the code before this work with the corrected benchmark.

| Operation | Rust | Blood before | after | ratio | again | old row |
|---|---|---|---|---|---|---|
| vaults: normalize, 4 letters | 63 ns | 1.83 of Rust | 21 ns | 0.34 (0.34) | 0.36 | |
| normalize, 2 words | 88 ns | 2.29 | 30 ns | 0.34 (0.34) | 0.42 | 13.5 |
| normalize, 60 letters | 348 ns | 3.07 | 185 ns | 0.53 (0.54) | 0.56 | |
| normalize, not ASCII | 222 ns | 2.12 | 170 ns | 0.76 (0.73) | 0.89 | |
| normalize, refused | 59 ns | 1.53 | 9 ns | 0.15 (0.14) | 0.16 | |
| split_qr | 213 ns | 1.67 | 135 ns | 0.63 (0.60) | 0.78 | |
| split_qr with a route | 288 ns | 1.66 | 258 ns | 0.89 (0.91) | 0.93 | 6.0 |
| qr_with_vault | 214 ns | 1.31 | 70 ns | 0.33 (0.31) | 0.31 | |
| qr_with_route | 474 ns | 0.91 | 214 ns | 0.45 (0.43) | 0.43 | |
| derive | 207 us | 1.06 | 210 us | **1.01** (1.01) | 1.01 (1.01) | 1.06 |
| derive_decoy | 206 us | not measured | 209 us | **1.01** (1.01) | 1.01 (1.02) | |
| decoy | 57 us | not measured | 57 us | 0.94 to 1.01 | 0.95 | |
| derive and seal, 200 KB | 471 us | 0.89 | 411 us | 0.87 (0.87) | 0.87 | 0.64 |
| derive and open, 200 KB | 466 us | 0.92 | 415 us | 0.89 (0.89) | 0.90 | 0.92 |
| blob: folder_path, one name | 65 ns | 0.73 | 38 ns | 0.59 (0.65) | 0.66 | 13 |
| folder_path, long | 366 ns | 0.75 | 274 ns | 0.75 (0.76) | 0.78 | |
| folder_path, not ASCII | 111 ns | 0.88 | 99 ns | 0.89 (0.86) | 0.92 | |
| is_blob_id | 43 ns | 0.80 | 34 ns | 0.81 (0.80) | 0.65 | |
| id, 1 KB | 1.01 us | 0.98 | 0.99 us | 0.98 (0.98) | 1.00 (0.99) | |
| seal, 1 KB | 5.28 us | 0.98 | 5.12 us | 0.97 (0.97) | 0.98 | 1.70 |
| open, 1 KB | 4.55 us | 0.96 | 4.40 us | 0.97 (0.96) | 0.95 | 1.79 |
| seal and open, 1 MB | 3.4, 3.1 ms | 0.55, 0.62 | 1.9, 1.9 ms | 0.52, 0.61 | 0.51, 0.59 | 0.52, 0.57 |
| share: seal, 100 KB | 577 us | 0.88 | 509 us | 0.88 (0.88) | 0.88 | 0.89 |
| open, 100 KB | 470 us | 0.95 | 429 us | 0.91 (0.91) | 0.91 | 0.95 |
| note_seal | 363 us | 0.98 | 362 us | 1.00 (1.00) | 1.00 (1.01) | 1.01 |
| note_open | 249 us | 1.07 | 252 us | 1.01, 1.00 (1.01, 0.99) | 1.03 (1.00) | 1.10 |
| digest of 200 logins | 74.8 us | 1.14 | 63.8 us | 0.85 (0.86) | 0.80 | 1.17 |
| device: seal, 100 KB | 658 us | 0.89 | 639 us | 0.89 to 0.97 (0.89) | 0.89 | 0.91 to 0.95 |
| open, 100 KB | 550 us | 0.95 | 506 us | 0.92 (0.90) | 0.90 | " |
| quick_view, 200 logins | 571 us | 0.90 | 502 us | 0.88 (0.92) | 0.93 | " |
| changed_since, 200 logins | 299 us | 0.90 | 241 us | 0.81 (0.83) | 0.83 | " |
| cryp: hex of 32 bytes | 132 ns | 0.86; clang 1.14 | 18 ns | 0.13 | 0.21 | |

**Correction, and both back ends.** On Linux a `cdylib` is always compiled by clang, whatever
`BLOOD_RELEASE_CC` says. The table above, and what this report first called "both back
ends", was the clang build twice ("again"). Below is Blood's built-in back end for the first
time (`--emit staticlib`, linked by `scripts/builtin-lib.sh`), beside a new clang run, with
the JSON reader and `merge`'s files as they are since. Ratio of medians (of fastest), load 1.4.

| Operation | clang | built-in |
|---|---|---|
| vaults: normalize (5 kinds) | 0.15 to 0.76 (above) | 0.16 to 0.79 |
| split_qr; with a route; linked | 0.63; 0.89; 0.89 (above) | 0.64; 0.82; 0.80 |
| qr_with_vault; qr_with_route | 0.33; 0.45 (above) | 0.33; 0.42 |
| derive; derive_decoy | **1.01** (1.01); **1.01** (1.01) | **1.01** (1.01); **1.01** (1.00) |
| decoy | 0.98 (0.83) | 0.93 (1.04) |
| derive and seal; and open, 200 KB | 0.87; 0.91 | 0.89; 0.92 |
| blob: folder_path, one name; to clean; long | 0.59; 0.84; 0.75 (above) | 0.73; 0.92; 0.90 |
| folder_path, not ASCII | 0.89 (0.86) (above) | **1.06** (1.01), 4 ns |
| is_blob_id | 0.81 (above) | 0.70 |
| id; seal; open, 1 KB | 0.89; 0.95; 0.94 | 0.88; 0.95; 0.94 |
| seal; open, 1 MB | 0.66; 0.71 | 0.65; 0.71 |
| share: seal; open, 100 KB | 0.93; 0.95 | 0.92; 0.94 |
| note_seal; note_open | 0.99; 1.00 | 1.00; 1.00 (1.01) |
| digest of 200 logins | 0.86 | 0.86 |
| device: seal; open, 100 KB | 0.96; 0.95 | 0.95; 0.94 |
| quick_view; changed_since, 200 logins | 0.92; 0.80 | 0.92; 0.80 |
| cryp: hex of 32 bytes | 0.13 | 0.20 |

| Library, sha256 | clang | built-in |
|---|---|---|
| vaults | `0fc8ece6cbe4` | `4be1badec719` |
| blob | `bc1fa640bbd9` | `2e182566f8c2` |
| share | `7d0a51dbf974` | `cd72ddbe13cb` |
| device | `280617a4af97` | `aed3ba18e3ea` |

The whole harness ran with each of the four builds' libraries and each of seeds 1 and 20261225:
0 mismatches, and the residue below is the same on both. (`device` was resynced to `merge`'s entry and quick,
`share` and `device` to a new JSON reader, before this. The reader changed once more after it, at 16:00 UTC; with
that one, `share` `67bbd3838890` and `3ea2795e3a85`, `device` `6919ee72779d` and `c3ba48f9d3e7`, the harness was
run again, both back ends, both seeds, 0 mismatches; the speeds were not taken again.)

What was done:

1. **A vault's name in one pass** into a fixed buffer, where three strings were
   made and read again; a QR's name is compared with what normalising it gives
   without making a string of it.
2. **Points cross the seam whole.** `vc_p256_point`, `vc_p256_hash_to_point` and
   `vc_seal_ephemeral` gave 33 bytes, and the next call took a square root
   (10.7 us) to read them. Into room for 65 bytes they now give 65; reading that
   costs 0.3 us, the check that the point is on the curve included. Room for less
   still gets the 33. No stored or sent byte changed: a sealed box and what is
   hashed for its key are made on the Rust side as before.
3. **`digest` hands the hash short parts together**, up to 4096 bytes: each of the
   401 calls was 25 ns. The buffer holds logins and is wiped.
4. `cryp.hex` is std's. (`blob`'s `id` is then 0.84 to 0.86.)

**Why `derive` stays at 1.01** (2 to 3 us of 207). It is five calls of the seam.
Timed from C: hashing to the curve 49.5 us, the device's answer 169 us (the
machine in its slower state), the two labels 0.6 and 0.7 us. Rust reads no point
back (0.3 us) and extracts from the key's answer once where two calls do so twice.
The rest was not traced; Blood's own part is one hex string and the checks of five
results. One call for all of it would close the gap by moving `blind_slot` into
Rust, which is what the port is there not to do.

## Checks

- Seeds 1 and 20261225: 5,000 random cases of each module with each, 0
  mismatches; the vectors (333, 432, 532, 423); every character in six places,
  6,672,384 names, 0 differ; 40,000 ill-formed entries and 5,000 ill-formed notes,
  0 differ. Again on both back ends with both seeds (above).
- New: 90,000 names, QR texts and scanned QRs with 60 to 68 characters or with
  names that are not normal, 0 differ; 2,520 digests at every edge of the 4096
  bytes, 0 differ.
- `blood test`: vaults 4, blob 3, share 4, device 5, cryp 3, all pass. The seam's
  own tests pass, one of them now for the 65 bytes.
- Broken copies are a script now, `crypto-seam/tools/broken.py`: 14 of vaults, 7 of
  share, 4 of device, 4 of blob, and an unchanged control of each. Two of vaults
  were **not** caught at first (a space at the 64-character limit, a scanned name
  that is not normal): the harness never made such names. The 90,000 cases above
  are for that, and all 29 are caught.
- Residue (pieces of eight bytes, the check's own count), both back ends: off the
  stack nothing of a file, package, note, state or key after any call; on the stack
  one piece of a new file's 64 digits after `seal`, as before this work. Two things
  came up, both in the Rust side of the seam (`crypto-seam/src/lib.rs`), both cured:
  - `digest` had no such check. It has one now, which found 30 places with pieces of
    a login after the old code: the finished hash was moved out of its slot, and its
    last block stayed there. It is wiped in place now: 0.
  - Step 4 alone left 9 or 10 pieces of a file's key on the stack after blob `open`,
    where the old code showed none. The cipher made of the key is handed from place
    to place and wipes only the last; the old code happened to write over the rest.
    The two XChaCha20 calls now clear 4 KB of stack below them: 0 in four runs.
    Within the noise it costs nothing.

Constant time: no operation on a key is in Blood in these modules. The vault's
name and the logins' lengths were branched on before and are now, as in Rust. The
machine code was not read.

## Reproduce

```
crypto-seam/build.sh; scripts/build-blood.sh vaults blob share device
cargo run --release -p vb-vaults --bin baseline          # and vb-blob, vb-share, vb-device
crypto-seam/bench-small.sh vaults <folder>               # and blob; VB_BACK_END=builtin
VB_LINK=target/crypto/libvulti_crypto.so scripts/builtin-lib.sh blood/vaults vaults <out.so>
cargo test --release -p vb-vaults -p vb-blob -p vb-share -p vb-device
python3 -I crypto-seam/tools/broken.py <folder>
```
