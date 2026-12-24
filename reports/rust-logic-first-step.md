# Moving app logic into the Rust core: scope of the first step

2026-12-24. A plan, not work done. Sizes are from the Vulti branch
`harden-apps` at `0b6c407` (`wc -l`, whole files including comments).
Effort is given in relative size, not time: nothing here was built.

## What moves

The list model, the password importer and the site rules they share.

| Logic | Swift today | Kotlin today |
|---|---|---|
| List model | `apple/Shared/Core/EntryList.swift`, 692 lines | `android/…/engine/ListModel.kt`, 633 lines |
| Password import | `apple/Shared/Core/PasswordImport.swift`, 279 lines | `engine/PasswordImport.kt`, 306 lines (holds `Sites`, 42 lines) |
| Site rules | `enum Sites` in `QuickTier.swift`, 156 lines | in `PasswordImport.kt` |
| Total | about 1,130 lines | about 940 lines |

About 2,070 lines in two languages become one Rust copy. The Blood ports
of the same logic are 1,018 lines (list model) and 546 (import) without
tests, so expect about 1,400 to 1,800 lines of Rust before tests: Rust
gets collation-free ordering, JSON and case tables from crates Blood
lacked.

Not in this step: the file explorer's ordering (it depends on the open
sorting decision), `QuickTier` beyond `Sites`, and anything that calls
the platform.

## Where it goes

- `crates/vulti-core/src/list_model.rs` and `password_import.rs`, with
  `sites.rs` shared by both and by `login_page` and `quick`
  (`normalize_host` should end up with one rule; see the open decision
  below).
- Exposed from `crates/vulti-ffi` (7,407 lines in `lib.rs`, 161 exports
  today): a new file each, as `health.rs` and `behind.rs` already are.

## The interface

The Blood seams are the starting design: five list calls (`view`,
`site`, `files`, `used`, `text`) and four import calls (`read`, `ask`,
`plan`, `not_in`). Both are "bytes in, answer out" with no state, which
suits UniFFI too.

One thing to measure before choosing the shape: UniFFI copies every
record across the boundary. A 5,000-row answer on each keystroke as
UniFFI records may be slow on a phone. Two options:

1. Plain UniFFI records. Simplest; measure on a 5,000-entry vault on the
   slowest supported phone and watch.
2. Return row indexes and section boundaries only (the apps already hold
   the entries), or the framed bytes the Blood seam uses. More work in
   the adapters, far less copying.

Try 1, keep 2 ready. The list call must not take the vault's secrets
across: it needs titles, usernames, sites, labels, kinds and dates only.

## Tests that already exist

| What | Where | Use |
|---|---|---|
| Golden answers | `vulti-blood/vectors/list_model.bin` (720 cases), `vectors/password_import.tsv` (710) | Load as Rust tests unchanged |
| Three-way harnesses | `harness-list_model`, `harness-password_import`: run the real Kotlin and Swift | Add Rust as the fourth runner; fail when Rust differs from an agreement of the two apps |
| Awkward-text generators | same harnesses: case mapping, combining marks, surrogates, 1,499 case-only sets | Same |
| In-app equality mode | `VultiHarness --blood` on branch `blood-mac-slice` | Reuse as `--core`: both paths in the app, same corpus |
| The rules, written down | `blood/list_model/DIFFERENCES.md`, `blood/password_import/DIFFERENCES.md` | The specification |

So the Rust can be proven against both shipping apps before any app code
is deleted.

## Call sites to change

| | Swift | Kotlin |
|---|---|---|
| List model | 80 | 4 |
| Password import | 5 | 10 |
| Site rules | 136 | 36 |

Counted by `grep` for the type names outside tests, so approximate.
Swift is the larger job: `Sites.` is used in 136 places, including the
AutoFill, passkey and agent checks. Keep thin Swift and Kotlin wrappers
with the old names that call the core, so call sites change little and
the wrappers can go later.

## Order of work

1. Merge the hardening branches the logic depends on (`harden-apps`,
   `harden-login_page`, `harden-item`, `harden-quick` when it lands), or
   branch from a merge of them.
2. `sites.rs` first: smallest, most used, and the place where a mistake
   exposes credentials. Prove against both apps and against the
   extension's matcher (`harden-extension-site`).
3. `password_import.rs`: the apps agree on every case tested today
   (0 of 500,000), so equality should be exact.
4. `list_model.rs`: the apps still disagree on 1,462 of 11,675 cases,
   nearly all file and folder order. Needs the decision below first.
5. Bindings regenerated with `scripts/build-bindings.sh`; adapters; the
   in-app equality mode on Mac, the desktop test suite, Android unit
   tests.
6. Delete `EntryList.swift`, `ListModel.kt`, both `PasswordImport`
   files and both `Sites` once the equality mode has run clean in a
   release on each platform.

## Decisions needed before step 4

1. **Sort order.** The system's language order (Swift today) or one
   fixed order everywhere (Kotlin and the Blood port today). Language
   order in Rust needs a collation crate (`icu_collator` or similar):
   a new dependency, larger binaries, and results that still differ
   from Apple's own collation in places. A fixed order needs nothing new
   and is identical on every device, but "École" sorts after "Taxes".
2. **Usernames that only look the same** (é as one character or two):
   Apple treats them as equal when saving, Kotlin does not.
3. **Hosts in Unicode.** Lower-case ASCII only and add IDNA in the core
   (the `idna` crate is not in `Cargo.lock` today), or keep the present
   rule.
4. **Search**: Swift's search finds by visible character, Kotlin's by
   code unit (a thumbs-up finds every skin tone in one and not the
   other).

## Risks

- UniFFI copying on large lists (measure first, above).
- Apple's text comparison is not reproducible exactly outside Apple's
  libraries; a fixed rule avoids the problem, a language-order rule
  inherits it.
- New crates need the licence page regenerated
  (`scripts/build-licences.py`, which downloads).
- The watch app links a smaller core today; check the new modules do
  not pull the list code into the watch's co-signer build if it does not
  need it.
- The Swift `Sites` change touches credential-filling paths: review as
  security code, not as a refactor.

## What this step buys

- About 2,070 lines of Swift and Kotlin deleted for about 1,400 to
  1,800 of Rust, plus wrappers: a small net saving in lines.
- The list, importer and site rules can no longer differ between
  platforms.
- The pattern for the larger moves (browser bridge, session flows), and
  a measured answer on UniFFI cost for them.
