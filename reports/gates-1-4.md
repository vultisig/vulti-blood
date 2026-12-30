# Gate report: phases 1 to 4

2026-12-24. Blood 0.0.22. Mac arm64 only. Each module is compared with
the Rust at its own hardened pin (`reports/loc.md` names every revision).

Sources: `reports/archive/early/verify.md` (an independent re-run of 14 modules,
18:15 to 19:10, one-minute load under 8), `reports/loc.md`,
`reports/phase-5/slice.md`, and each module's `HARDENING.md`. The two
picture modules hardened after the verification (`picture_gallery`,
`picture_key`), the re-based `password_import` and `list_model`, and the
later wipe fixes in `merge` and `health` are as their agents reported
them and have not had an independent re-run.

## Verdict

By the gate as written in `PHASES.md`, **phases 1 to 4 do not pass**:
lines fail for 9 of 14 modules, speed fails on at least five operations,
and speed and size were measured on one platform of the three the gate
names. Safety passes on answers and fails on its own entry condition.

What the work did show:

- Every ported module gives the same answers as Rust (0 mismatches in
  50,000 new random cases per module, vectors reproduced byte for byte,
  a planted fault caught in every module).
- Blood is faster than Rust on most operations measured.
- A real app (the Mac app) builds with Blood inside behind a switch and
  matches the existing paths on about 100,000 cases.
- The port found and fixed about 160 defects in Vulti itself, one of
  them a credential leak in the released extension.

The plan said phase 4 is where the port pays off or does not. On lines
it has not yet: the Mac slice adds 384 hand-written Swift lines and
2,151 generated ones and removes none, because the old path stays as the
fallback and for Intel.

## Lines (gate: the Blood module is no larger)

| | Modules |
|---|---|
| Pass (ratio 1.00 or less) | `picture_gallery` 0.91, `picture_key` 0.91, `behind` 0.95, `csv` 0.95, `picture` 0.99 |
| Fail | `genpass` 1.05, `code_import` 1.13, `idscan` 1.23, `merge` 1.23, `health` 1.26, `login_page` 1.30, `totp` 1.33, `item` 1.45, `usage` 1.54 |

The failures are the modules that read JSON or text: Rust takes that
from serde and other crates, and Blood writes it out. `csv` passes only
because 637 copied lines are counted elsewhere. Glue per module is not
yet tracked for any module but `usage`.

## Safety (gate: every answer agrees; no new unsafe code)

- **Answers:** pass, for the 13 Rust-referenced modules verified.
  `password_import` had 1 mismatch in 50,000 and `list_model` matched a
  rule of its porter's own; both are since re-based on the two real apps
  as the oracle (reported: 0 mismatches in 500,000 import cases; no case
  where both apps agree and Blood differs).
- **`std.Unsafe`:** none in any port. FFI: the seam exports, the libm
  calls in the picture modules.
- **Entry condition not met.** Phase 3 required a sound ownership
  checker and a wipe that always runs. Neither exists in 0.0.22. Wipe
  tests added after verification found real leaks in the Blood `merge`
  and `health` ports that their hardening passes had called done. Open
  now: `std.json.Doc` leaves any escaped string in freed memory
  (affects every module reading secrets as JSON; a reader of our own is
  being written); Blood cannot wipe its stack (6 copies of the picture
  key remain there).
- **Checker:** one false refusal logged
  (`blood/usage/tools/checker-false-refusal.blood`); no case found of
  it accepting an unsafe program, which was not searched for
  systematically.
- A pass here means the answers agree. It does not mean a Blood module
  is safe to ship with secrets in it.

## Speed (gate: no benchmark slower than Rust beyond noise)

Blood's time as a multiple of Rust's, fastest of three, from the
verification:

| Module | Range | |
|---|---|---|
| `usage` | 0.36–0.40 | pass |
| `login_page` | 0.59–0.81 | pass |
| `code_import` | 0.61–0.84 | pass |
| `idscan` | 0.58–0.97 | pass |
| `behind` | 0.39–1.06 | within noise |
| `genpass` | 0.51–1.16 | fail on one operation |
| `merge` | 0.99–1.18 | fail |
| `csv` | 1.18 | fail |
| `item` | 0.48–1.20 | fail on one operation |
| `totp` | 0.62–1.42 | fail on one operation |
| `picture` | 0.24–1.54 | fail on one operation |
| `health` | 0.67–3.33 | fail (`estimate_bits`) |

Reported under load, not verified: `picture_gallery` 0.90–1.11,
`picture_key` 1.03–1.46 (worst with 8 threads).

The comparison flatters Blood where Rust's hash crates lack ARM
hardware SHA at the pins; with the hash upgrade on `harden-hashes`
Blood is 1.07–1.23 times slower on `totp` codes.

Not measured: Linux x64 and an Android phone, both named in the gate.

## Binary size

Per-module Blood libraries are 200 to 580 KB each because each carries
its own runtime. The meaningful figure is the combined Apple library:
seven modules in one archive add 1.98 MB (3.3%) to the Mac app with the
Rust still present. The module's own contribution against the Rust it
would replace cannot be read until Rust code is actually removed from a
slice. Recorded, not gated before phase 6.

## Upkeep

No Blood upgrade happened; everything is on 0.0.22. Time lost to Blood
itself was not logged in hours. The recurring costs: no path
dependencies without a workspace (files are copied between packages),
missing std (collation, normalisation, case tables, a wiping JSON
reader), duplicate runtime symbols across static libraries, a compiler
crash on the Intel shared library, and docs that disagreed with the
compiler in about a dozen logged places.

## Blood blockers carried forward

- No Intel Mac static library, no Android x86_64, no 32-bit Android, no
  watch `arm64_32`: Rust stays for those slices (owner's policy in
  `PORTING.md`).
- macOS 14 builds but is unsupported by Blood and was not run.
- The library calls `__ulock_wait` and `__ulock_wake`, undocumented
  system functions, which may matter for App Store review.
- Kotlin bindings exist for four of nine schemas; no Android or desktop
  app calls Blood yet.

## Not done in phases 1 to 4

- `error` (75 lines) was not ported as a module; each seam carries its
  own result codes.
- `Entry` is still defined in each module that reads it, not once.
- The hardening branches (about 160 commits on 19 local branches) are
  unreviewed and unmerged; the Mac switch must stay off until they are
  merged, because the Blood modules are ports of the hardened code.
- Nothing was run on iOS, Android, Windows or Linux.
