# Handoff: Vulti in Blood, cryptography ports and the compiler fork

Written 2026-12-25 for a session picking this up on another machine with only
the git repositories. Every number below is as the agent that did the work
reported it; none was rerun independently. Each report named here starts with
its own HANDOFF section where the work was stopped mid-task.

## What this is

Vulti is a password manager with a Rust core. The owner wants to keep two
implementations, Rust and Blood (a pre-alpha language, 0.0.22), because the
second one found bugs. Direction given in this session:

1. Port the cryptography itself to Blood and test it byte for byte against the
   Rust libraries Vulti uses. Then port the core's modules on top.
2. Fork the Blood compiler and add what cryptography needs.
3. Later: ship as much as possible in Blood where Blood has a target, keep
   Rust where it does not. Nothing here ships yet; all of it is an experiment.

## Repositories

| Repository | What | State |
|---|---|---|
| `vultisig/vulti-blood` (private) | The Blood ports, harnesses, reports | `main`, everything pushed |
| `vultisig/blood` (public fork of `anomalyco/blood`) | Compiler fork | branches `vulti/*` pushed, all work in progress |
| `vultisig/vulti` (public) | The Rust app. Reference for every harness | branch `align-core` at `3f6bfc16e1a3f8523e2858d2e237a0acfd4f8ab8` |

Another session ("Blood Port") works in `vulti` and in `vulti-blood` at the
same time on a different task (moving app logic into the Rust core). It
commits in `vulti-blood` too: fetch before committing, and commit only your
own folders by name. Never `git add -A` there: an old commit tracks a compiler
cache at `blood/helpers/.blood` that shows as modified.

## Setting up on a new machine

- **Blood 0.0.22.** Install the released toolchain (`blood --version` must say
  0.0.22). The ports were built with it. It is also the seed that builds the
  fork's `dev` branch.
- **Harness paths.** Done: the harnesses that test a core MODULE (pqid, seal,
  quick, passkey) depend on vulti-core by git, `vultisig/vulti` at rev
  `3f6bfc1...`; do the same in a new one. Tests that read the core's fixture
  files find them through `env!("VULTI_CORE_DIR")`, which `build.rs` sets.
  Older harnesses name `file:///Users/dev/Dev/Vulti/vulti` as their git URL:
  on another machine, redirect it with
  `git config --global url."<your clone>".insteadOf file:///Users/dev/Dev/Vulti/vulti`.
  Harnesses that test a PRIMITIVE
  (xchacha, mlkem, mldsa, frost, p256, p384, keys) depend only on crates.io
  crates pinned in their own `Cargo.lock`.
- **Linux x86-64 works.** Setup proved there on 2026-12-25 by rerunning
  `xchacha.md` (2,500,000 comparisons) and `pqid.md` (748,298 comparisons):
  0 mismatches. The Blood version check ignores the build hash, which differs
  per platform. Outputs keep their `.dylib` names there; they are ELF files.
- **Each harness is its own cargo workspace** and is listed in `exclude` in the
  root `Cargo.toml`. Add any new harness there.
- **Build order for a port:** `harness/<name>/build-blood.sh` builds the Blood
  static library into `target/m-<name>`, then `cargo test --release` in the
  harness. Rerun commands are at the end of each report.
- **Copies.** Blood has no cross-package reuse that fits here, so a module
  copies the primitives it needs into its own namespace. Each has a
  `sync-*.sh` whose `--check` detects a stale copy.
- **Compiler fork.** In a worktree: `blood load --stage-only .` then
  `blood build --dev blood.drive.main -o <out>/blood-dev` (about 2 minutes).
  To compile a package OUTSIDE the checkout with that compiler, first run
  `blood-dev build --std-store DIR` and set `BLOOD_STD_STORE=DIR`, or every
  `std.*` name fails as `unbound_name`. Full notes: `reports/fork/emit-ir.md`
  and `reports/fork/staticlib.md`.

## Rules the work followed

In `reports/handoff/briefs/`: `RULES.md` (the standing rules), `CRYPTO-BRIEF.md`
(porting a primitive), `MODULE-BRIEF.md` (porting a core module), `FORK-BRIEF.md`
(compiler work). The ones that matter most:

- Port what the Rust does, exactly, including known limitations. Change no
  cryptographic format, parameter or behaviour. List anything that looks wrong
  for the owner instead of fixing it.
- Nothing stored or sent by released versions may be read differently.
- Randomness is always an input, so both sides can be fed the same bytes.
- Prove each harness can fail with deliberately broken copies.
- Constant time is checked by reading the optimized machine code, and the
  report says what was not checked.
- Never touch the user's real vault, keychain or `~/.ssh`; never print secrets.
- Report unfinished work as unfinished.

## Status: primitives (all done, all pushed)

| Package | Covers | Against | Result | Report |
|---|---|---|---|---|
| `blood/xchacha` | XChaCha20-Poly1305, HChaCha20, HKDF wrapper | `chacha20poly1305`, `hkdf` | 0 mismatches / 2,500,000 | `reports/crypto/xchacha.md` |
| `blood/keys` | OS randomness, linear key types, hex, HMAC, PBKDF2 | Rust crates and the old seam | 0 mismatches | `keys.md` |
| `blood/mlkem` | ML-KEM-768 | `libcrux-ml-kem` | 0 / 18,560,000 | `mlkem.md` |
| `blood/mldsa` | ML-DSA-65 | `libcrux-ml-dsa` | 0 mismatches | `mldsa.md` |
| `blood/frost` | Ed25519 field, scalars, points, verify, FROST | `curve25519-dalek`, `frost-ed25519` | 0 / ~2,500,000 | `frost.md` |
| `blood/p256` | P-256 ECDH, ECDSA (RFC 6979), hash-to-curve | `p256` | 0 / 5,757,976 | `p256.md` |
| `blood/p384` | P-384 ECDSA, ECDH (six-limb copy of p256) | `p384` | 0 / 5,838,235 | `p384.md` |

Not run anywhere: official NIST ACVP vectors for ML-KEM and ML-DSA (not on the
original machine's disk). Worth fetching and running.

## Status: core modules

| Module(s) | Package | State |
|---|---|---|
| `pq_identity` | `blood/pqid` | Done. 0 mismatches vs the Rust module |
| `seal`, `pq_share` | `blood/seal` | Matches Rust (100,000 round trips, 100,000 mutated blobs). NOT done: constant-time review, broken copies, speed |
| `passkey` | `blood/passkey` | Ported; 50,000 creations and 50,000 assertions match. ONE open mismatch in 100,000 malformed inputs (case 85670: Rust reads a damaged passkey JSON, Blood refuses). NOT done: broken copies, speed, part of constant-time review |
| `quick` | `blood/quick` | All written, library builds. Harness has 9 compile errors listed in the report. Nothing run against Rust |
| `ssh`, core `frost.rs` | `blood/sshroot` | Written, type-checks. No tests, no harness. `seal_kept`/`open_kept` not ported (blood/seal now exists for them) |
| `activity`, `backup` | `blood/actlog` | `activity` written (928 lines), type-checks, never run. `backup` designed, not written. No tests or harness. Functions that go through `seal3`/`vault`/`sync` are split into a Blood part and named caller steps |
| `sync` | `blood/sync` | Skeleton and copies only. Needs internal parts of `vault.rs`; plan is a three-call seam |
| `group`, `rng`, `sharing` | none yet | Design note only: `reports/crypto/shares.md`, eight ordered steps |
| `seal3`, `emergency` | `blood/seal3`, `blood/emergency` | Done on Linux x86-64 by cloud sessions (2026-12-25): `reports/crypto/seal3.md`, `emergency.md` |
| `vault`, `vault3`, `unlock`, `cosign`, `pairing` | `blood/vault`, ... | In progress in cloud sessions (brief: `cloud/BLOOD-WAVE-2.md`); see each `reports/crypto/<name>.md` |
| `group`, `rng`, `sharing` | `blood/shares` | Done: `reports/crypto/sharing.md` ("Building on it") |

Suggested order: finish seal's review; fix quick's harness; write sshroot's
harness; then group and sharing (p256/p384 first need point equality and a
scalar type with add, multiply, invert); then pairing, seal3, vault3, vault,
unlock, cosign, emergency; sync last.

## Status: compiler fork (`vultisig/blood`, all unfinished)

| Branch | Goal | State | Report |
|---|---|---|---|
| `vulti/secret-lint` | Mark data secret; compiler rejects branches, indexing, division and overflow-checked arithmetic on it | Attribute, pass, std helpers and 30 tests written; type-checks; the pass's tests have never run | `reports/fork/secret-lint.md` |
| `vulti/trap-wipe` | Wipe registered secret regions when code traps | Written, type-checks, never run | `trap-wipe.md` |
| `vulti/scrub` | Zero stack frame and registers on return; wipe source of a move | `@scrub` written with tests, never built. A test pin needs `BIR_FN_COST` 103→104. Move-wipe not started. Blood's `volatile_zero` is NOT enough for a local nobody reads afterwards: in release builds the optimiser removed whole wipe calls (seen by the seal3 and emergency sessions, 2026-12-25; a surviving form is `overwrite` in `blood/seal3/seal3.blood`) | `scrub.md` |
| `vulti/emit-ir` | Optimized IR and assembly for library packages | Written, never compiled as a whole. The compiler already has `--emit cdylib --emit-ir` | `emit-ir.md` |
| `vulti/staticlib` | Static libraries for Intel Mac, Linux, Android, Windows | Notes only. Gates located; design is an `ar` writer in `pkg/binfmt` | `staticlib.md` |
| (not pushed, no commits) `arm64-32` | watchOS arm64_32 target | Notes only: ABI facts from clang, 14-item inventory of 64-bit assumptions, three areas unread | `arm64-32.md` |
| (not pushed, no commits) `ct-test` | Constant-time check of compiled code in `blood test` | Design only: taint check on optimized IR, same marker names as secret-lint | `ct-test.md` |

Branches with a `HANDOFF-*.md`, `WIP-HANDOFF-*.md` or `wip-*/` folder carry
notes that must be removed before any upstream use.

Why these features, with evidence, is in `reports/archive/early/fork-targets.md`. The
strongest cases: the optimiser turned a branch-free compare on a P-256 secret
key into a branch (`p256.md`); default overflow checks put trap branches on a
secret sum in ML-DSA signing (`mldsa.md`); moved linear values leave copies on
the stack (`frost.md`).

## Blood-drawn UI: investigated, nothing built

`reports/fork/ui-gaps.md` lists what Blood's UI toolkit lacks on Mac, iPhone,
Apple Watch, Android and Wear OS against what the apps use today, from reading
source only. Short version: worth trying for the main app on Mac, iPhone and
Android inside a native shell; not on either watch; extensions stay native.
The first fork item is a secure password field. No UI work has been started
on the fork.

## Upstream issues: drafted, NOT posted

`reports/fork/upstream-issues.md` has eight drafts for `anomalyco/blood`. The
owner said to wait until the fork code works, then post each with a link to
its branch. Do not post without the owner's go-ahead. Draft 5 needs editing:
the IR capability exists under a hidden spelling, only `--emit ir` refuses.
Upstream takes no outside pull requests. Upstream already has `tools/ctgrind`
and `tools/binsec` (Linux x86-64 only).

## Findings for the owner (in the Rust core; nothing was changed)

From agents reading or testing the Rust at `3f6bfc1`; unverified by anyone else.

1. `passkey.rs` `check_rp_id` accepts `10.0.0.1 .` as rpId `10.0.0.1 ` (trailing
   space), past the no-IP-address rule; `example.com .` is stored with its space.
2. A stored passkey private key of 24–31 bytes is accepted and zero-padded.
3. `UnlockedVault::cached_version` takes the maximum `updated_at` over a
   `HashMap`; with equal seconds the result may depend on map order.
4. A sealed blob has more than one encoding: with its first byte changed to 05
   it still opened in 2,306 of 4,546 cases (same on both sides).
5. `seal.rs` uses ChaCha20-Poly1305 with a zero nonce (each key is used once);
   noted because the task text assumed XChaCha.
6. Quick tier: decoy slots can be told from real ones (always 296 bytes; only
   real slots keep stable tags across rebuilds). Already an open question for
   a cryptographer.
7. The `chacha20` crate appears to use non-vectorised code on Apple Silicon
   unless built with `chacha20_force_neon`; Blood was about 3.7x faster on
   large messages. Unconfirmed.

Items 1–3 were also sent to the "Blood Port" session.

## Open decisions

- When to post the upstream issues.
- Whether Blood crypto may ever ship. The blockers are not correctness but
  assurance: no cryptographer has reviewed any of it, constant time rests on
  reading one build's machine code for one target, wipes are not guaranteed,
  and libcrux's formal verification does not carry over.
- Whether the fork carries arm64_32 (older Apple Watches) or those keep a Rust
  slice. See `reports/archive/early/fork-targets.md`.

## What could not be checked on the original machine

- Any target but macOS arm64. Rosetta was not installed, so Intel code could
  not run; no Android NDK, no Windows or Linux linker.
- Speed on a quiet machine: later reports were measured under load averages
  of 40 to 160 and say so.
- arm64_32 needs a real Series 4–8 watch; the simulator is arm64.
