# After the freeze (decision 15)

Improvements found or offered after the primitives were frozen. Not applied: each needs the owner to reopen the port.

## blood/p384 (frozen at bcce485)

- **`Scalar.from_bytes` without a returned scalar** (offered by the
  blood/shares session, 2026-12-25): write the number with `scalar_into`
  into a variable `from_bytes` owns and wipes, instead of taking it back
  from `scalar_of`. Its measurement, in a scratch copy of blood/shares,
  built-in back end, static archive: scalar from bytes 1.26 -> 0.98 of
  Rust's time, `Scalar::random` 1.18 -> 1.00; residue whole copies
  unchanged. Not run: the differential, clang. Rows near the call floor.
- **`signed-windows.patch`** (`reports/crypto/p384-offers/`, the ACVP
  session): signed 5-bit windows for k P, 0.52 -> about 0.40 of Rust's
  time, verify 0.59 -> 0.47. Refused before the freeze to keep p384 still
  for its dependants; every row was already under 1.00.

## blood/p256

- **`Scalar.from_bytes` without a returned scalar** (offered by the
  blood/shares session, 2026-12-25, before p256's last push: strike this out
  if that push has it). Not `Scalar { m: scalar_of(b)? }` but the number
  written in place:

      let s = Scalar.zero()
      errdefer s.wipe()
      scalar_into(b, mut s.m)?
      s

  Measured on 205e282 in a scratch copy of blood/shares, built-in back end,
  static archive, Linux x86-64: `Scalar::random` 36 -> 23 ns, 3.27 -> 1.90 of
  Rust's time; scalar from bytes no real gain (2.97 -> 2.92); residue whole
  copies unchanged; Blood's tests of shares pass. Not run: the differential,
  clang. No public operation of blood/shares, unlock or cosign depends on it:
  all are under 1.00 without it.

## blood/sjson (frozen at 5ef0227)

- **`Val.own` checks a text's UTF-8 a second time.** Blood 0.0.22's std makes no
  `str` of bytes without checking them (`Bytes.into_str`, `std.text.from_utf8`,
  `push_utf8`); what is missing is an `into_str` that does not. Cost: about 14%
  of reading a 70 KB item, by profile, before that reader's last speedup; not measured
  since (that row is now 0.68 to 0.78 of Rust's time). The fork session has been told.
- **Only checking a document**, up to 1.20 of Rust's time (many short texts), and
  500 numbers read out by the built-in back end, 1.02. No module does the first alone.

## blood/vault

- **The one-use keys of `seal_local`, `open_local` and `cosign_proof`** stay on
  the stack once each. `derived_key` gives them by value; writing them into a
  variable the caller owns and wipes should end that. Not tried.
- **Both members' shares after `restore`** (Montgomery form). First to find out:
  whether reading them from JSON or `restore` leaves them. Not tried.
- **`pq_share::interpolate`** is the one function the harness still answers in
  Rust; `blood/seal` has it on a P-256 scalar type of its own.

## blood/sshroot

- **The root share (2), the key share and the nonces** stay on the stack after
  `commit` and `sign_share`: signing's products are gone since `6648ead`, these
  are made above it. An overwrite after each call, as `blood/frost`'s, is the
  thing to try. Not tried.
## blood/picture, picture_key, picture_gallery (`picture-offers/picture.patch`)

Made by the older-modules session before it read of the freeze, and taken out again. The same
floating-point operations in the same order, so the same bits:

- the FFT's factors of each length in a row, and no check in its inner loop;
- a blur four taps at a time;
- `resize` and `embed` work out where a column lies once, not on every row;
- the decoder's table is a constant, and its first six steps stop at the states that can
  have been reached;
- the seam reads and writes floats several at a time.

Of Rust's time, both back ends, three runs (`embed` one):

| Operation | Rust | clang: Blood before | now | before | now (three runs) | built-in: before | now (three runs) |
|---|--:|--:|--:|--:|--:|--:|--:|
| blur 2048x2048, sigma 2 | 18.8 ms | 23.3 ms | 17.1 ms | 1.10 | 0.91 (0.91 to 0.92) | 0.89 | 0.88 (0.84 to 0.89) |
| blur 2048x2048, sigma 12 | 43.6 ms | 39.9 ms | 33.4 ms | 0.93 | 0.77 (0.73 to 0.80) | 0.81 | 0.74 (0.72 to 0.75) |
| blur 255x255, sigma 12 (1 thread) | 1.6 ms | 2.4 ms | 1.0 ms | 0.93 | 0.65 (0.60 to 0.67) | 0.74 | 0.59 (0.57 to 0.61) |
| resize 2048x2048 to 1000x1000 | 21.9 ms | 25.5 ms | 17.5 ms | 1.12 | 0.80 (0.76 to 0.82) | 1.04 | 0.79 (0.75 to 0.83) |
| resize 255x255 to 1024x1024 (1 thread) | 8.7 ms | 8.5 ms | 2.7 ms | 1.08 | 0.31 (0.30 to 0.34) | 0.97 | 0.32 (0.29 to 0.35) |
| whiten 2048x2048, 3 and 0.7 | 163.8 ms | 181.3 ms | 165.3 ms | 1.07 | 1.01 (1.00 to 1.02) | 1.04 | 0.99 (0.98 to 1.00) |
| fft2 1024x1024 | 19.5 ms | 21.6 ms | 19.2 ms | 1.15 | 0.99 (0.98 to 1.00) | 1.16 | 1.00 (0.99 to 1.02) |
| fft2 16384x1 (1 thread) | 482.00 µs | 818.00 µs | 500.00 µs | 1.16 | 1.04 (1.04 to 1.05) | 1.26 | 1.10 (1.09 to 1.11) |
| xcorr 512x512 | 10.8 ms | 12.5 ms | 10.4 ms | 1.10 | 0.97 (0.96 to 0.98) | 1.09 | 0.96 (0.95 to 0.97) |
| noise 1024x1024 (1 thread) | 11.2 ms | 8.9 ms | 10.4 ms | 0.92 | 0.93 (0.92 to 0.93) | 0.89 | 0.90 (0.90 to 0.91) |
| fbm 1024x1024, 5 octaves (1 thread) | 50.4 ms | 46.9 ms | 50.3 ms | 0.99 | 1.00 (0.97 to 1.03) | 0.97 | 0.95 (0.94 to 1.02) |
| from_rgba 2048x2048 (1 thread) | 19.0 ms | 12.2 ms | 13.7 ms | 0.70 | 0.72 (0.71 to 0.74) | 0.66 | 0.67 (0.65 to 0.67) |
| to_rgba 2048x2048 (1 thread) | 21.0 ms | 20.1 ms | 16.9 ms | 0.87 | 0.80 (0.68 to 0.81) | 0.81 | 0.83 (0.72 to 0.84) |
| conv_encode 160 bits (1 thread) | 0.48 µs | 0.43 µs | 0.47 µs | 0.93 | 0.97 (0.86 to 1.07) | 0.83 | 0.83 (0.83 to 1.10) |
| conv_decode 0 bits: the call alone | 0.81 µs | 1.46 µs | 0.57 µs | 1.78 | 0.70 (0.58 to 0.72) | 1.75 | 0.69 (0.64 to 0.81) |
| conv_decode 160 bits (1 thread) | 62.45 µs | 34.93 µs | 34.05 µs | 0.53 | 0.55 (0.41 to 0.59) | 0.56 | 0.53 (0.47 to 0.58) |
| conv_decode 16,000 bits (1 thread) | 6.5 ms | 2.6 ms | 2.1 ms | 0.36 | 0.32 (0.31 to 0.42) | 0.44 | 0.41 (0.37 to 0.49) |

`embed` 1.03 and 1.04 to 0.83 and 0.85 with clang, to 0.83 and 0.81 built-in. The slow row,
looking for a key where there is none (1.29 and 1.33), is NOT helped: 1.33 built-in.

**Run:** picture 40,480 random cases with clang and 20,240 built-in, the 1,754 vectors on each;
picture_key 14,365 comparisons with clang and 7,244 built-in, the 1,062 vectors with clang;
picture_gallery 3,219 and 1,610, the 2,859 vectors on each: 0 mismatches. Seam and wipe tests
pass. 12 of 12 broken copies of `picture` caught (`broken.txt`, in the patch). **Not run:**
picture_key's vectors on the built-in back end and its four broken copies; a Mac.

## blood/idscan (`picture-offers/idscan.patch`)

By the same session, taken out for the same reason. Words are cut at visible ASCII first; a
label is looked for from its first letter; the letters taken for digits are a table.

| Operation | Rust | clang: Blood before | now | before | now (three runs) | built-in: before | now (three runs) |
|---|--:|--:|--:|--:|--:|--:|--:|
| mrz: a passport page, 31 lines | 8.97 µs | 7.26 µs | 8.14 µs | 1.04 | 0.91 (0.90 to 0.92) | 1.10 | 0.94 (0.92 to 0.95) |
| aamva: a US licence barcode, 24 elements | 2.89 µs | 2.75 µs | 2.51 µs | 1.00 | 0.88 (0.87 to 0.90) | 1.15 | 0.94 (0.93 to 0.98) |
| printed: a licence's two sides, 23 lines | 10.54 µs | 11.04 µs | 8.98 µs | 1.04 | 0.87 (0.84 to 0.87) | 1.11 | 0.86 (0.85 to 0.86) |

**Run:** 3,000,000 random cases over two seeds with clang, 1,500,000 built-in, every character,
the 720 vectors, hostile input, wipes: 0 mismatches; 7 of 7 broken copies caught.

## blood/behind

- **`of_devices` on the built-in back end**, 1.12 to 1.14 of Rust's time: the loop without a
  branch (`newer_than`) gains from clang's vector code (0.60) and loses there. The loop before
  it was at 0.87 to 0.89 built-in and 0.78 to 0.93 with clang.
