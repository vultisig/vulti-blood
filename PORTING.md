# Porting a module

How one module of `vulti-core` is ported to Blood here. Read this, then
`blood/usage` and `harness/` (the first port) as the worked example.
Several people or agents port different modules at once: stay inside the
files that are yours.

## The reference

Vulti's Rust at the pin: commit `336499a3f89d4d6bc3a84789e0e01a0dee2b19cf`
of the local clone `/Users/dev/Dev/Vulti/vulti` (branch
`usage-overflow`: Vulti's main plus the `usage.rs` overflow fix). Read it
in the worktree `/Users/dev/Dev/Vulti/worktrees/usage-overflow` (read
only; never edit or build there). A harness crate depends on it as

    vulti-core = { git = "file:///Users/dev/Dev/Vulti/vulti", rev = "336499a3f89d4d6bc3a84789e0e01a0dee2b19cf" }

If what you need from `vulti-core` is not `pub`, do not patch Vulti: copy
the needed Rust into your harness crate under `src/reference/`, unchanged
apart from visibility and paths, and say so in your report.

## What a port consists of (module `m`)

| Path | What |
|---|---|
| `seam/m.h` | The C functions both sides export, `vb_m_<op>`. |
| `blood/m/` | The Blood package: the port in files named after the Rust files, their tests in `*_tests.blood`, and the exports in `seam.blood`. Built to `target/blood/libvb_m.dylib` by `scripts/build-blood.sh m`. |
| `harness-m/` | A Rust crate `vb-m` (`crate-type = ["lib", "cdylib"]`): the Rust reference behind the same C symbols, an input generator, the vectors writer, the tests and a timing binary. |
| `vectors/m.*` | Golden answers written by the Rust reference. Deterministic. |

Keep the port and the glue in separate files: the gate counts the Blood
module against the Rust module, and the seam glue separately
(`scripts/loc.sh`: `seam*.blood` and `tools/` are glue, `*_tests.blood`
are tests, everything else in `blood/m/` is the module).

A faithful port: same functions, same names, same order, same comments
where they still apply. Do not improve the algorithm. Where Blood forces
a different shape, say where and why.

## The seam

- `int32_t vb_m_op(<inputs>, uint8_t *out, size_t out_cap)`. Inputs are
  byte slices (pointer and `size_t`) and `uint64_t` scalars. Blood:
  `@export("vb_m_op") pub fn vb_m_op(a: [u8], n: u64, mut out: [u8]) -> i32`.
- Result: the number of bytes written (always at least 1), `-1` no result
  (`VB_NONE`: invalid input, or the operation's own "none"), `-2` `out`
  too small (`VB_TOO_SMALL`; nothing written). A result is never 0 bytes:
  a Blood export returns 0 when it traps, so 0 always means a trap. Give
  an output a leading tag byte if it could be empty.
- No JSON across the seam unless JSON is the module's own format.
  Structured data is framed: integers little-endian fixed width, a byte
  string as `u32` length then bytes, a list as `u32` count then items,
  `f32`/`f64` as their bits. Text is UTF-8. The header documents each
  layout exactly.
- Nothing is allocated across the boundary and no pointer is kept. The
  caller must not pass `out` overlapping an input, nor a null pointer
  with a length: Blood's entry wrapper traps on both.
- After every call into a Blood library the caller reads
  `blood_last_trap_code()` on the same thread (0 is success). A trap is
  always a failure of the port, never an answer.

## The harness crate

`harness-kit/` (crate `vb-kit`) has the shared pieces: loading a Blood
library and finding symbols, the trap check, the growing output buffer,
a deterministic generator, the mismatch tally and timing. Read its
`src/lib.rs` for exact signatures. If it is not there yet when you reach
this step, do the Blood side first and check again.

Your crate has:

- the operations as a trait, with three implementations: the Rust
  reference directly, the reference through its own C exports, and the
  Blood library through the same symbols (skipped with a printed note
  when the library is not built, failing when `VB_REQUIRE_BLOOD=1`);
- `src/bin/vectors.rs`: writes `vectors/m.*` from the reference, the
  same bytes every run, a few hundred cases including every edge the
  Rust code branches on and malformed input;
- tests: the reference reproduces the vectors; the Blood library
  reproduces them; a differential test on fresh random cases
  (`VB_DIFF_CASES`, default 5,000; `VB_DIFF_SEED`);
- `src/bin/baseline.rs`: median and fastest of at least 30 runs after a
  warm-up, release build, for a realistic large input, Rust through the
  C seam and Blood through the C seam, with the ratio.

Build and test only your crate: `cargo build --release -p vb-m`,
`cargo test -p vb-m`. Another crate in the workspace may be mid-edit;
if the workspace fails to load because of someone else's file, wait and
retry, never edit it.

## Blood

`export PATH="$HOME/.blood/bin:$PATH"`. The version is pinned in
`BLOOD_VERSION` (0.0.22). Never update, install or add external
packages. Documentation is local: `blood guide`, `blood guide list`,
`blood guide <topic>` (language, ownership, effects, bytes, ffi, traps,
testing, perf, concurrency), `blood map --sig std/<file>.blood`,
`blood show <symbol>`. Workflow: `blood new`, `blood check`,
`blood test`, `blood lint`, `scripts/build-blood.sh m`.

Learned on the first port:

- A package that exports C symbols lists them:
  `ffi: Ffi { symbols: ["vb_m_op", ...] }` in `package.blood`.
  `blood check` does not notice a missing list; `blood test` does.
- Arithmetic traps on overflow. Use `@overflow(wrap)` only where the
  Rust wraps on purpose, saturate where the Rust saturates, and list
  every use. Integer conversions (`.to_u32()`) wrap silently.
- No `as`, no imports, no `Vec.iter()`, closures only as literals at the
  call; `let` is mutable; dot paths; `.Some(x)`/`.None`.
- `std.Map` is unseeded: not for keys an attacker chooses
  (`std.SecureMap`). Sort before writing anything whose order shows.
- No `std.Unsafe` in a port. If you think you need it, stop and report.
- `blood new` writes `AGENTS.md`, `.gitignore`, `.gitattributes` into
  the package: leave them. `.blood/` is the compiler's store, ignored.

## Floating point

Compare bit for bit first. If the Blood result differs, do not loosen
the test quietly: measure (how many values, the largest difference in
units in the last place and in absolute terms, which operation
introduces it), try to remove the cause, and report what remains.

## Report

What ran and its exact result lines; lines per file; every place the
compiler or checker refused valid-looking code, accepted something it
should not have, or crashed (exact message); every `@overflow(wrap)`;
anything not ported and why; anything in the Rust that looked wrong
(do not fix it: report it). Do not claim a match you did not run.

Never: commit, push, install, edit Vulti, edit another module's files.

## Found since the first port

- **JSON.** Never `std.json.Doc` for a document that can hold a secret: it
  frees an unwiped copy of every text with an escape. Use the reader in
  `blood/sjson` (add the module to `scripts/sync-sjson.sh`, which writes
  `<module>/sjson.blood`, namespace `<module>.sjson`; never edit a copy). It
  also takes exactly what serde_json takes: `Doc.parse(bytes, Limits {})`
  and `fields(NAMES)` for a struct, `Limits { depth: 127 }` and
  `is_value()` for a `Value`. How: `blood/item/SERDE.md`. Texts come as
  `own()` (wipe it) or `text(mut room)` (wipe the room). `std.json.Doc` is
  fine for what is no secret, with the differences below. Strings out:
  `std.json.push_str(mut out, s)` escapes exactly as serde_json does; give
  `out` its full room first (at most 6 bytes for one, and 2), as one that
  grows leaves its old copy behind.
- **Saturating and checked arithmetic:** `std.u32.saturating_add(a, b)`,
  `saturating_sub`, `saturating_mul`, `checked_add(a, b) fails
  { Overflow }`, `wrapping_add`; the same on `std.u64`.
- **Ordered containers:** `std.BTreeMap<K, V>` (sorted; no mutable
  lookup), `std.slice.binary_search_by`, `std.slice.partition_point`,
  `Vec.sort_by`, `Vec.sort_unstable`, `Vec.dedup_by`.
- **An `@export` cannot declare `needs`** for host services (random,
  clock, files). Pass what the operation needs (random bytes, the time)
  in across the seam.
- **Cargo:** many crates build here at once. Use your own target
  directory so you neither wait on nor break others:
  `export CARGO_TARGET_DIR=/Users/dev/Dev/Vulti/vulti-blood/target/m-<module>`.
  Timings taken while others are building are provisional; say so.
- **A dependency on another module being ported.** Do not wait for it
  and do not depend on its package: take the few functions or the type
  you need into a file named after its Rust file (`totp.blood`,
  `entry.blood`), only what you use, and list it. These copies are
  merged into shared packages later.
- **`Entry` and other vault types** cross the seam in the JSON form
  Vulti itself stores them in (their serde form), read with `blood/sjson`.

## Hardening: issues are fixed, not carried over

The owner's rule (2026-12-24): no issue found during a port is accepted.
The port is the occasion to raise the standard. This replaces every
"report it, do not fix it" above, for a module whose faithful port is
already done and committed (parity first, then hardening: never both at
once).

How, so the comparison stays strict:

1. **Fix the reference first.** In your own worktree and branch of
   Vulti: `git -C /Users/dev/Dev/Vulti/vulti worktree add -b
   harden-<module> /Users/dev/Dev/Vulti/worktrees/harden-<module>
   336499a3f89d4d6bc3a84789e0e01a0dee2b19cf`. Edit only the files of your
   module there (and its tests, and the spec or app doc sentence the fix
   makes untrue). Each fix has a test that fails before it. Run the
   crate's tests. Commit on your branch in the repo's message style (one
   plain sentence per commit saying what changed for the user), one
   commit per issue, ending with
   `Co-Authored-By: Claude Fable 5.2 <noreply@anthropic.com>`. Never
   push, never touch another worktree or branch, never bare `git stash`.
2. **Mirror it in Blood**, re-pin your harness crate to your branch's
   last commit, regenerate the vectors, add the cases that show each
   fix, and get back to zero mismatches and zero traps.
3. **Write `blood/<module>/HARDENING.md`**: a table of every issue:
   what was wrong, an input that showed it, the rule chosen, the commit,
   the test, and compatibility.

Compatibility is part of every fix. Vulti is released and vaults exist:

- Nothing already stored may become unreadable or change meaning. Be
  strict on the way in (typing, scanning, importing, saving) and
  tolerant when reading what is stored, repairing it where that is safe.
- Devices on the old version still sync with fixed ones: a fixed device
  must not write anything an old device mis-reads, and both must still
  reach the same merged state. If a fix cannot meet that, make it
  apply only where it can, and write down exactly what remains and what
  protocol or format change would finish it (for the owner to decide).
- Secrets: wipe what the module allocates (Rust: `zeroize`, already a
  dependency; Blood: `std.text.zeroize`, `std.Vec.zeroize`,
  `std.crypto.Secret`), never derive or implement a printing trait that
  shows a secret (replace `Debug` with a redacting one), and say what
  the caller must wipe.
- An issue in a file another module owns is theirs: tell the
  coordinator in your report, do not edit it.

"Looks wrong" is not enough to change behaviour users rely on: read the
spec and the app docs, state the intended behaviour, then fix toward it.
If the documentation is what is wrong, fix the documentation.

## Corrections and findings from the hardening passes

These replace what earlier sections say where they disagree.

- **Randomness.** An `@export` cannot declare `needs`, but it can
  `provide { std.sys.Random.Live }` inside itself when the package
  declares `caps: [.Random]`. See `blood/genpass/seam.blood`.
- **Reading what serde reads.** `std.json.Doc` with `.Reject`,
  `max_depth: 127` and `as_f64().is_some()` is NOT what serde_json does for
  a typed struct: serde skips unknown members without decoding them (lone
  surrogates, any depth and `1e400` are accepted there), refuses a
  repeated known member, reads a struct from an array, and its number
  range check near f64::MAX is not `as_f64`'s. `blood/sjson` does all of
  this. `blood/item/SERDE.md` (structs), `blood/merge/SERDE.md` (defaults,
  maps, refusing half-way), `blood/code_import/SERDE.md` (`Value`, the
  number range, tape tests); with `std.json`, for what is no secret:
  `blood/behind/SERDE.md`.
- **Secrets and Blood's std.** `std.json.Doc` cannot be wiped: use
  `blood/sjson`, and test with `vb_kit::escaped_leaks`
  (`harness-merge/tests/escaped.rs`);
  `std.text.push_utf8` frees an unwiped copy of text over 46 bytes;
  `from_utf8_slice` and `.to_owned()` make copies that need wiping;
  strings up to 23 bytes live inline in their list, so a list that grows
  leaves them behind (reserve the full room first); a `u32` cannot be
  wiped; the stack is not wiped. Blood has its own slab allocator, so a
  `malloc`/`free` hook reports "clean" falsely: scan memory instead
  (`harness-csv/tests/wipe.c`, reused by totp, item, idscan, code_import).
  Make secret-holding types `linear struct`s with a `wipe`.
- **Maths.** For bit-equality with Rust on macOS call the C library's
  functions, and where Rust takes sine and cosine of one angle call
  `__sincosf_stret` / `__sincos_stret` as its optimiser does
  (`blood/picture_gallery/libmf.blood`). Rust's own debug and release
  builds differ; compare with release only. Better: use no libm at all
  for anything devices must agree on (`blood/health`).
- **Packages.** A path dependency between local packages needs a
  workspace declared at their common ancestor; a test and a function may
  not share a name in one namespace; `blood test` can pass while
  `blood check` refuses code no test reaches: run both.
- **Scratch files.** Each agent uses its own scratchpad subfolder.

## Device coverage: no device is dropped

Decided by the owner on 2026-12-24 (relayed from a side session; their
words: "maintain coverage of the same devices today, at a cost of
duplicated core (narrowly focussed) and as blood targets improve, it
means we can remove code").

- The port drops no device Vulti supports today and raises no OS minimum
  to make the port easier.
- Where Blood has no target, the Rust core ships for that slice only,
  behind the same `vb_<module>_<op>` C seam. Gaps in Blood 0.0.22, from
  its docs and not from builds: watchOS `arm64_32` (Series 6 to 8, SE 2,
  the first Ultra), Android x86_64, 32-bit Android. Windows is
  unverified. Found by the phase 5 scout: the Blood libraries built here
  are arm64 with minimum macOS 15.0, while the Mac app targets macOS 14
  and also ships for Intel.
- App Store Connect refuses a watch app without `arm64_32` below
  watchOS 27 (`apple/project.yml`), so the watch library would be a
  Blood arm64 slice and a Rust arm64_32 slice joined with `lipo`. That
  mix, and any Blood watchOS build, is untried.
- So the full Rust source, the parity harness and the shared vectors
  stay until the last Rust-only target goes; every fix lands in both;
  removal happens per target as Blood adds each one.

## The watch: SwiftUI stays, Blood for the logic

Decided by the owner on 2026-12-24 (relayed from a side session; their
words: "ok so swiftui stays for watch, blood for the logic").

- The watch app's interface stays SwiftUI. No Blood UI work is planned
  for the watch.
- Only the logic behind the screens moves to Blood (list contents,
  order, search, code generation), through the same `vb_<module>_<op>`
  seam and the generated Swift bindings.
- On the `arm64_32` watches that logic is the Rust core until Blood has
  the target; the SwiftUI layer is the same on both.
- Keep the SwiftUI layer thin, so no logic is written a third time in
  Swift.

Basis, none of it built: `blood guide ui` lists desktop, iOS and web
surfaces and no watch surface. That watchOS gives third-party apps no
general drawing surface is unchecked.
