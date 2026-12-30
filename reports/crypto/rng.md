# rng.rs in Blood (experiment, 2026-12-25)

## State

**Done.** vulti-core's `rng.rs` (commit 3f6bfc16) is `blood/shares/rng.blood`
(63 lines): the service `Vc` that a module asks for its random bytes, the
layer `System` over getentropy(2), and `fill_bytes`, `next_u32`, `next_u64`.
Same bytes in, same answer and same number of bytes taken as the real
`OsRng`: 625,000 comparisons (500,000 and 125,000, two seeds; 48,242 of them
"no more bytes"), **0 mismatches**. Linux x86-64. Nothing here ships. How to
build on it: `sharing.md`.

Open: `System` on any other platform. Nothing for the owner.

## How it was compared

`OsRng` reads `getrandom`. The harness is built with getrandom's own hook for
a custom source (`harness/shares/.cargo/config.toml`), so the core's
**real, unchanged `OsRng`** is fed the bytes of the case.

| Part (first seed) | Comparisons |
|---|---|
| `fill_bytes`, 1 to 5,000 bytes, around 256 and 512 more often | 99,899 |
| `next_u32` | 50,272 |
| `next_u64` | 49,829 |
| `Scalar::random`, 100,000 a curve, with draws at n - 1, n, all ones, zero | 300,000 |

`System` cannot be compared with anything. 2,840 fills of 1 to 5,000 bytes:
all of the room is written, and no two of 16 bytes or more are alike. That
is a check of the plumbing, not of randomness.

## Where it differs from Rust, on purpose of the language

- When the system has no randomness `OsRng` panics; this fails with
  `NoRandom` and the room is wiped. No other source is tried.
- getentropy gives at most 256 bytes a call, so longer fills are made in
  steps of 256. Modules ask `Vc.entropy` for at most 64 at a time.
