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
