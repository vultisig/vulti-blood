# vulti-blood

An experiment: porting Vulti to the [Blood](https://github.com/anomalyco/blood)
language in phases, one module at a time, with a stop and a comparison
after each phase. It lives beside the shipping repo and never modifies it.

Nothing here ships. A module moves into Vulti's own repo only after its
phase has passed the gate (see [PHASES.md](PHASES.md)).

**Status: phase 0** (the baseline and the seam; no module ported yet).

## The pin

Every Blood module is compared with Vulti's Rust at one commit:

- `vulti-core` from the local clone `/Users/dev/Dev/Vulti/vulti-new`
- commit `e11f4134de84a6659061831409026c0c61bca185` (Vulti's `origin/main`)
- set in [harness/Cargo.toml](harness/Cargo.toml)

To bump it: change `rev` there, run `cargo run --release --bin vectors`
to regenerate the golden answers, review what changed in `vectors/`, then
run `cargo test`. Bump on purpose, never in passing: a gate's numbers are
only comparable at one pin.

## Layout

| Folder | What it holds |
|---|---|
| `harness/` | The Rust parity harness, and the Rust reference behind each seam. Also built as a C library, so it can be compared for size with the Blood one. |
| `seam/` | The C headers both sides export: a few bytes-in, bytes-out functions per module. |
| `blood/` | The Blood modules, one folder per ported module, named as in `vulti-core/src`. |
| `vectors/` | Golden answers generated from the Rust reference. |
| `scripts/` | The measurements the gate needs. |
| `reports/` | One gate report per phase. |

## Running it

```bash
cargo test
```

```bash
cargo run --release --bin vectors
```

```bash
cargo run --release --bin baseline
```

```bash
scripts/loc.sh
```

```bash
scripts/sizes.sh
```

`cargo test` checks the Rust reference against the vectors, and the Blood
modules against both once they exist. `vectors` regenerates the golden
answers, `baseline` times the reference, `loc.sh` counts lines per module
at the pin and `sizes.sh` reports library sizes.

## Blood itself

This repo does not install Blood. Install it yourself, from its own
instructions. Once a version is chosen it is pinned in a file
`BLOOD_VERSION` at the root, and every gate report names it: Blood makes
no compatibility promise before 1.0.
