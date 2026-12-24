# Phases

The plan for a full port of Vulti to Blood, assuming Blood holds up.
Easy things first; a stop and a comparison after every phase.

## The rule

- After every phase, stop and run the gate.
- Continue only when the result is promising and nothing has regressed.
- A failed gate keeps that module in Rust. The build switch makes that a
  one-line revert.

## The gate

Module is compared with module: the Blood module against the Rust module
it replaces. A mixed build ships two runtimes and the seam's glue, so the
totals rise at first by construction. That fixed overhead is recorded
separately at every phase and is not gated until phase 6.

| Measure | How it is measured | What passes |
|---|---|---|
| Lines | The Blood module against the Rust module it replaces (`scripts/loc.sh`). Seam glue is counted separately. | The Blood module is no larger. Glue per module is falling. |
| Safety | Vulti's own tests and the parity harness against both versions; differential fuzzing of anything that parses input; a count of `std.Unsafe` and FFI uses; every case of the ownership checker accepting an unsafe program, logged. | Every answer agrees. No unexplained difference. No new unsafe code outside the seam. |
| Speed | Fixed benchmarks (`baseline`) on Mac arm64, Linux x64 and one Android phone. | No benchmark slower than Rust beyond run-to-run noise. |
| Binary size | Per shipped slice: `VultiFFI` per Apple slice, the `.so` per Android ABI, the desktop library (`scripts/sizes.sh`). | The module's own contribution is no larger. The fixed runtime overhead is recorded, and gated against the baseline total from phase 6. |
| Upkeep | Hours lost in the phase to Blood breaking or being upgraded. | Recorded. A judgement, not a threshold. |

Each phase ends with a report in `reports/`, naming the pin and the Blood
version.

## The phases

| # | Scope | Size | What it proves | What it needs from Blood |
|---|---|---|---|---|
| 0 | The baseline and the seam: pin a Blood version, link a Blood library beside the Rust one behind a build switch, record every gate number for today's Rust. | No port | The mixed build works on every target Vulti ships. | A static or shared library per target. |
| 1 | `usage` | 294 lines | The seam, the parity method, the real fixed overhead. | Nothing new. |
| 2 | Logic that sees no secret: `idscan`, `login_page`, `error`, then the picture key's code. | 1.8k + 4.8k lines | Parsing; speed and exact numeric output on heavy computation. | Deterministic floating point; threads. |
| 3 | Logic that sees plaintext: `item`, `merge`, `csv`, `code_import`, `health`, `genpass`, `totp`. | 3.7k lines | Secrets can live in Blood's memory safely. Shared types (`Entry`) defined once. | A sound ownership checker; a wipe that always runs; HMAC with SHA-1 and SHA-512. |
| 4 | A binding generator, then the shared app logic: the screens' state machines, the stores, the parts of the Swift, Android and desktop apps that do not draw. | Replaces much of about 135k lines of Swift and Kotlin | One copy of the app logic. | A stable C export; Android 32-bit and x86-64; the watch targets, or the watches left out. |
| 5 | Screens drawn by Blood on the desktop: the Mac first, then Windows and Linux in place of Compose Desktop. | About 40k lines of Kotlin | Blood's `ui` can ship a real app. | A screen reader and input methods on Linux; secure fields; menus, a tray, right-click; localisation. |
| 6 | Storage and protocol: `sync`, `quick`, `activity`, `passkey`, `ssh`, `backup`, `vaults`, `device`, `share`, `blob`. | 6.0k lines | The seam turns round: Blood is the core and calls Rust only for cryptography. | Nothing beyond phase 3. |
| 7 | The cryptography: `vault`, `sharing`, `unlock`, `pairing`, `emergency`, `frost`, the sealing. | 4.7k lines | Rust can leave the core. | Audited primitives, or a binding to an audited C library; constant-time testing on arm64; ML-KEM, ML-DSA, FROST. |
| 8 | Device sync (iroh), the phones' screens, the watch apps. | The rest | A full port. | A QUIC and relay stack; a mature `ui` on phones; a `ui` on watches. |

Phases 1 and 2 need nothing Blood does not claim today. Everything from
phase 3 depends on changes to Blood that are outside this project.

## Notes

- **Phase 3 is the first real safety decision.** Phases 1 and 2 cannot
  leak a vault even if Blood misbehaves. From phase 3 they can. A sound
  ownership checker is a condition for *entering* phase 3, not a result
  of its gate.
- **Phase 4 is where it pays off, or does not.** Phases 1 to 3 move about
  10k lines and mostly add overhead. If the numbers after phase 2 are
  only neutral, the case for going on rests on phase 4.
- **Size should turn at phase 6.** Once Rust is down to cryptography and
  networking, its standard library's share shrinks, and the size gate
  becomes the total against the baseline.
- **What stays native at the end.** The AutoFill providers, the browser
  and Safari extension shells, the share actions, and the calls to
  biometrics and the keystores remain thin Swift, Kotlin and JavaScript.
- **Watches stay on Rust** until Blood supports `arm64_32` (Apple Watch)
  and `armeabi-v7a` (Wear OS). The build switch allows that per target.

## The module map

`vulti-core/src`, counted at the `two-vaults` branch on 2026-12-24;
`scripts/loc.sh` gives the counts at the pin. Lines include each file's
own tests. The separate `tests/` folder (11.4k lines) stays in Rust as
the parity suite.

### Tier 1: plain logic, no cryptography library (4.1k lines)

| Module | Lines | What it does | Note |
|---|---|---|---|
| `usage` | 294 | Use counts per entry | No dependency inside the core, no secrets |
| `idscan` | 1,308 | Scanned passport and licence text into fields | Depends only on `item` |
| `login_page` | 412 | Trims sign-in addresses | No secrets |
| `item` | 834 | The fields of cards, IDs, Wi-Fi networks, notes | Sees item contents |
| `code_import` | 643 | Imports from authenticator apps | Sees one-time code secrets |
| `merge` | 258 | Field-by-field merge of an entry | Sees whole entries |
| `csv` | 234 | Plain-text export of logins | Sees passwords |
| `error` | 75 | Error types | |

### Tier 1b: the picture key's signal processing (4.8k lines)

`picture/hidden/*`: the FFT, the convolutional code and its Viterbi
decoder, embedding, reading, simulated damage, and the generated gallery
(1,829 lines). It uses only SHA-256 and depends on nothing outside
itself. Each gallery picture must always be the same picture, so a port
has to reproduce the floating-point output exactly.

### Tier 2: needs only hashes or randomness (1.7k lines)

| Module | Lines | Note |
|---|---|---|
| `health` | 847 | SHA-1 for the breach check; sees passwords |
| `totp` | 555 | HMAC with SHA-1 and SHA-2 |
| `genpass` | 339 | Rests entirely on the system's random source |

### Tier 3: storage and protocol over cryptography (6.0k lines)

`sync` (1,793), `quick` (1,166), `activity` (838), `passkey` (627),
`ssh` (613), `backup` (323), `vaults` (231), `device` (159),
`share` (153), `blob` (130). Mostly record handling, but each calls
sealing, ECDH or signatures directly, so they move only when tier 4 can.

### Tier 4: the cryptography (4.7k lines)

`vault` (932), `emergency` (759), `pairing` (747), `sharing` (463),
`frost` (325), `cosign` (287), `group` (235), `seal3` (230),
`vault3` (207), `pq_share` (156), `unlock` (124), `pq_identity` (121),
`seal` (118), `rng` (31). The threshold key, the hybrid post-quantum
sealing, the handshake and FROST signing.

### The other crates

| Crate | Lines | Where it goes |
|---|---|---|
| `vulti-ffi` | 7.4k in `lib.rs`, plus helpers | The UniFFI glue. Stays Rust while UniFFI makes the Swift and Kotlin bindings; replaced in phase 4. |
| `vulti-net` | 577 | The iroh wrapper. Phase 8. |
| `vulti-relay` | 474 | A small program; portable, but uses Windows sockets, where Blood is experimental. |
| `vulti-host` | 226 | A small program over the core. |

### What the map shows

- **Secrets cross the seam before tier 4.** `csv`, `merge`, `item`,
  `code_import` and `health` use no cryptography but handle decrypted
  entries. Only `usage`, `idscan`, `login_page` and the picture gallery
  are free of that.
- **The shared types live in tier 4.** Most tier 1 modules take `Entry`
  from `vault.rs`. Across a C boundary an entry passes as serialised
  bytes, and its type is defined twice until phase 3 settles it.
- **Watches probably need none of tiers 1 and 2.** They are co-signers,
  which is tier 4 code. Not yet checked against what the watch builds
  link.

## Known facts about Blood at the start

Each as read in Blood's own repository on the date given. Check again
before relying on any of them.

| Fact | Read |
|---|---|
| "Early pre-alpha"; no backward compatibility before 1.0; only the latest release and `dev` get fixes. | 2026-12-24 |
| Its cryptography and TLS are unaudited: "Do not use them in production." | 2026-12-24 |
| The ownership checker "still accepts some unsafe programs". | 2026-12-24 |
| No dynamic constant-time test on arm64; Argon2, PBKDF2 and scrypt are outside the constant-time checks. | 2026-12-24 |
| Runtime traps skip `defer`, so a wipe in a `defer` may not run. | 2026-12-24 |
| Android: arm64 only, no static library. No `armeabi-v7a`, no `x86_64`. | 2026-12-24 |
| Apple: `arm64_32` unsupported; watchOS 26.0 and later only. iOS and watchOS are cross-compiled and not tested in CI. | 2026-12-24 |
| Windows is "experimental throughout `0.x`"; Windows on arm64 has never run on real hardware. | 2026-12-24 |
| No central package registry; packages are Git tags. | 2026-12-24 |
| The only foreign interface is the C ABI, with Objective-C interop and an early JNI package. Nothing for Swift, Kotlin, COM or WinRT. | 2026-12-24 |
| `ui` draws its own windows. On Linux: no screen reader support, no input method under Wayland. Nothing for watches or browser extension popups. | 2026-12-24 |
| No outside pull requests are accepted. | 2026-12-24 |

## Revisions, 2026-12-24

The table above is the plan as first written. What has changed since:

- **Phases 1 to 4 are done; the gate did not pass as written.** See
  `reports/gates-1-4.md`. The owner chose to continue.
- **Phase 5 is a hybrid, not Blood-drawn screens.** Blood's `ui` has no
  secure field, no right-click, a fixed menu bar and thin accessibility
  (`reports/phase-5/scout.md`). Native shims can fill those gaps on the
  Mac but not on Windows or Wayland (`reports/phase-5/native-in-blood.md`).
  So: native widgets (SwiftUI; Compose on desktop and Android) over
  Blood logic, behind a build switch that is off by default
  (`reports/phase-5/slice.md`). "The Mac first" was also wrong: the Mac
  app is SwiftUI already, and Compose ships on Windows and Linux.
- **The watch keeps SwiftUI** and no device is dropped: Rust stays for
  every target Blood cannot build (`PORTING.md`).
- **The gallery need not be the same picture everywhere.** Nothing
  stores or sends a gallery index.
- **Phase 6 starts with a reverse seam** (`seam/crypto.h`, `vc_*`):
  Blood modules call Rust for every cryptographic operation.
- **Phase 7 does not move primitives.** Blood's `std.crypto` is
  unaudited by its own account. Phase 7 moves the logic around the
  cryptography (record layout, versions, state machines) and leaves
  primitives and constructions in the audited Rust crates behind the
  reverse seam, with secret state held on the Rust side. No agent may
  write or change a primitive, a format, a derivation or a parameter.
  "Rust can leave the core" is therefore not the outcome of phase 7
  until Blood has audited primitives.
- **Every module is hardened in Rust before it is ported**, on a local
  `harden-<name>` branch of Vulti. None of those branches is reviewed or
  merged.
