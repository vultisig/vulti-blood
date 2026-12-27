# vulti-blood

[![Written in Blood 0.0.22](https://img.shields.io/badge/written%20in-Blood%200.0.22-dc1f3a?style=flat-square)](https://blood-lang.org)
[![License: Apache 2.0](https://img.shields.io/badge/license-Apache%202.0-blue?style=flat-square)](LICENSE)

An experiment: porting [Vulti](https://github.com/vultisig/vulti), a
password manager, to the [Blood](https://github.com/anomalyco/blood)
language. Each ported module is tested against Vulti's Rust core. This
repo lives beside the shipping one and never modifies it.

**Nothing here ships. Do not use it to protect real passwords.** The
cryptography is unaudited, in these ports and in Blood itself.

## Status

- **Core:** most modules of the Rust core have a Blood port under
  `blood/`, with a harness that compares the two.
- **First gate:** phases 1 to 4 did not pass on 2026-12-24. The answers
  agreed with Rust, but line counts, speed and some memory wipes fell
  short. See the [gate report](reports/gates-1-4.md).
- **Apps:** the Mac app is furthest along. iOS, Android, Linux, Windows
  and the web demo are at earlier stages. No feature is fully evidenced
  on any platform yet. The [ledger](reports/ledger.md) tracks each one.

[PHASES.md](PHASES.md) has the original plan and the gates, and
[PORTING.md](PORTING.md) says how a module is ported.

## The pin

Every Blood module is compared with Vulti's Rust at one commit:

- `vulti-core` from the local clone `/Users/dev/Dev/Vulti/vulti`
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
modules against both. `vectors` regenerates the golden
answers, `baseline` times the reference, `loc.sh` counts lines per module
at the pin and `sizes.sh` reports library sizes.

## Blood itself

This repo does not install Blood. Install it yourself, from its own
instructions. The version is pinned in [BLOOD_VERSION](BLOOD_VERSION):
Blood makes no compatibility promise before 1.0. Some work needs
[our fork of the compiler](https://github.com/vultisig/blood).

## Licence

Apache 2.0, see [LICENSE](LICENSE). Some files come from other projects
under their own licences, listed in [NOTICE](NOTICE).
