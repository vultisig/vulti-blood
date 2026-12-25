# group.rs in Blood (experiment, 2026-12-25)

## State

**Done.** Every function of vulti-core's `group.rs` (commit 3f6bfc16) is in
Blood, on P-256, P-384 and Ed25519, and gave the same answer as the Rust file
in 3,279,800 comparisons (2,655,286 on the first seed, 624,514 on the
second), 868,396 of them refusals, **0 mismatches**. Linux x86-64. Nothing
here ships; no cryptographer has reviewed it. How to build on it, the broken
copies, the machine code and what is left on the stack are in `sharing.md`:
the three modules are one package.

Open: arm64 was not built. For the owner: items 1 and 2 of `sharing.md`.

## What it is

Package `blood/shares`:

| File | Rust |
|---|---|
| `error.blood` (`shares`) | the errors these modules raise; `check_ids`, `contains` |
| `group_p384.blood` (`shares.c384`) | `VaultCurve for NistP384`: `public`, `point`, `encode`, `hash_to_scalar`, random scalars, and the JSON forms of a scalar and a point |
| `group_p256.blood` (`shares.c256`) | the same for P-256, and `pk`, `enc`, `dec`. Generated from the one above |
| `group_ed.blood` (`shares.ced`) | the same for `Ed25519`, and `EdPublic` |
| `lagrange_p384.blood` and two generated copies | `id_scalar`, `lagrange_at_zero`, `lagrange_at` |

Rust's trait is a set of namespaces with the same names here, and the generic
code is one source file with generated copies: Blood takes no array size as a
parameter.

## How it was compared

`group` is a private module of the core. The harness compiles **the file
itself**, unchanged, from the pinned git checkout into its own crate
(`harness-shares/build.rs`), with the crates of the core's lock.

| Part (first seed) | Comparisons, all curves | What is in it |
|---|---|---|
| `check_ids` | 200,000 | 0 to 255 ids, one zero, one twice |
| `id_scalar` | 768 | every id |
| `lagrange_at_zero`, every ordered pair of the 255 ids | 194,310 | every 2-of-n there is |
| `lagrange_at`, every pair of ids to 15, at 0 to 16 | 10,710 | |
| Lagrange over random sets | 300,000 | the id not in the set, `at` zero or in it |
| `hash_to_scalar` | 300,000 | 0 to 4 parts, 0 to 2,000 bytes |
| points decoded and encoded | 300,000 | every SEC1 form, the identity, a bit off; on Ed25519 small order, mixed order, y not below p, sign of zero |
| `public` of k G; scalars | 149,498 | 0, n - 1, n, all ones |
| JSON of a scalar and a point, written and read | 1,200,000 | texts changed in 17 ways, other points inside the DER, other lengths |

## Found on the way

- **A short hex scalar is accepted** when a NIST scalar is read from JSON:
  see `sharing.md`, for the owner. The port does the same.
- A NIST public key in JSON is upper-case hex of its DER with the point
  uncompressed; what is read may have it compressed or in the crate's
  "compact" form (05), and the DER's lengths must then match. An Ed25519
  scalar is an array of 32 numbers; `EdPublic` is lower-case hex.
- `Scalar::random` is rejection on both NIST curves and 64 bytes reduced mod
  l on Ed25519 (curve25519-dalek 5.1.0, `scalar.rs` 1252): the open question
  of `shares.md` is settled.
