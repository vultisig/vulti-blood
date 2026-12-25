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
