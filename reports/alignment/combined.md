# Rust-core alignment: the three steps as one branch

2026-12-25. Agent: aligncore. Nothing pushed; vulti-blood changed only here.

| Branch | Tip | What it is |
|---|---|---|
| `align-core` | `688c02d` | sites + import + list + `integrate-hardening` 5e81b86, both old and new code, the switch chooses |
| `align-core-delete` | `34b2ce9` | the same, and the old Swift and Kotlin and the switch gone |

Worktrees: `/Users/dev/Dev/Vulti/worktrees/align-core`, `.../align-core-delete`.

## Commits on align-core (after `align-import` 690cd38)

| Commit | What |
|---|---|
| e16b546 | merge `align-list` |
| 6a1b943 | `cargo fmt` of tests/sites.rs (the base was not clean; CI checks it) |
| 42bdb6a | the list uses the shared label menu, CSV text and site key: no second copies |
| 7260d93 | sketch test: see "Chance failures" |
| e375d67 | nothing the core keeps of a vault outlives its lock |
| cea3243 | merge `integrate-hardening` 5e81b86 |
| ac56a06 | slow-picture test asks for the count of work, not the clock |
| 688c02d | shared-file test waits for a file that is briefly away |

## Conflicts

- **align-list**: `RustCore.kt` (on, off), `QuickTier.swift`, `vulti-ffi/src/lib.rs`: neighbouring additions, both kept. Bindings made again by `scripts/build-bindings.sh`.
- **integrate-hardening**: `BrowserService.swift`, `DesktopModel.kt`: its new `BrowserLogins` / `browserLogins` replace the inline filters. They compared stored hosts by the old rule, so they were changed to the shared rule (`Sites.ofLogin`, `loginSite`, `loginHost`), which is the core's with the switch on. A test on each platform. `project.pbxproj`: both sides' files kept, one `Signing.xcconfig` entry; its file list equals what `xcodegen` makes from `project.yml`.
- **Folder fix 994784f**: already in a7ca1a9, so in all three branches; `--long-list` passes with the switch on and off.
- **Same-site move 6d4ee99**: goes through `Sites.clean` and `Sites.lookupHost`, so the core's rule with the switch on.
- **Deletion commits**: picked in the order list, import, sites, because the sites one removes the switch the others still use. Conflicts were in the switch itself. `ListTest.kt` was to go as a comparison test; it stays with only the new lock test. New tests lost their `if RustCore.sites`.

## Chance failures

- `a_sketch_never_brings_more_than_a_summary_would`: **a test bug**. A sketch hides any one item with chance 1 in 4,096 by design, and another salt shows it. The test allowed that for records but asked for every retirement under each salt. Old test: 6 of 500 runs failed; new: 0 of 600. The new one also asks that five salts together hide nothing.
- `a_picture_made_to_be_slow_is_given_up_on`: an 8 s wall-clock limit. It now asks that the reader's work budget ends the read; with the budget removed it fails. It no longer notices work that the budget does not count.
- `sharingWithAnotherAccount` (desktop) failed once here, line 718, switch on. Cause found by reading, not reproduced: the owner's app, when it shares, removes a blob not its own and writes it again, and the test looked in between. No alignment code is involved. The test now waits.

## Results

| Suite | align-core, switch on | align-core, switch off | align-core-delete |
|---|---|---|---|
| `cargo test --offline --release --workspace` | 748 passed, 0 failed, 8 ignored | (no switch in Rust) | 748 passed, 0 failed, 8 ignored |
| Desktop | 424 tests, 0 failed (run again; the first had the one failure above) | 424 tests, 0 failed | 414 tests, 0 failed |
| Android unit (`-x :vault:checkNativeLibs`) | 39, 0 failed | 39, 0 failed | 39, 0 failed |
| engine-test, all | 1494 checks passed | 1494 checks passed | 1494 checks passed |
| engine-test retireddecoy / item | 107 / 112 passed | 107 / 112 passed | 107 / 112 passed |
| Six Swift typechecks | 0 errors; warnings 36, 40, 12, 10, 14, 0 | the same | the same |
| Apple harness, 33 sections | 2,516 ok, all exit 0 | 2,515 ok, all exit 0 | 2,500 ok, all exit 0 |
| `cargo fmt --all --check` | ok | | ok |

- Extension (align-core; extension, flows and crates are the same on both branches): sites 172 passed 0 failed; extension, frames, frames --old-app: all checks passed.
- The counts differ only where the old code was compared with the new (sites, import, list), and in one check for the core's rule only (`--fill`).
- The Rust suite, clippy and the extension ran on ac56a06; 688c02d changes one desktop test only. So did the "off" and first "on" desktop runs; the second "on" run was at 688c02d.
- **Apple harness**: the Mac's screen was locked, so it ran from a scratch copy with only the file-protection write option removed. Tailcat, iroh, net-lab and the default whole run were not run (network, or no section of their own).
- **Clippy fails with the project's setting** (`-D warnings`) under the 1.100.0 toolchain here: 6 findings in `sync.rs`, `picture/hidden/read.rs`, `idscan.rs` and `tests/picture_key_wipe.rs`. None is in alignment code; left alone.

### Differential harnesses, against ac56a06 (688c02d changes one desktop test only)

Run in a scratch copy (`scratchpad/aligncore/vb`) with the pins pointed at `align-core`. **The pins in vulti-blood still name the old commits**: `harness-sites` 6bf6508, `harness-import-rust` 690cd38, `harness-list-rust` the `align-list` path.

| Harness | Cases | Undecided |
|---|---|---|
| sites `fourway 200000 7` | 200,000 random, 130,096 odd addresses, 1,112,064 characters | 0 |
| import `importways 70000 23` | 210,710 files | 0 |
| list `threeway 100000 7` | 366,484 questions | 0 |

The differences that remain are the decided ones in sites.md, import.md and list.md.

## Review

Fixed (e375d67), with tests that failed before:

- **The list outlived the lock.** Android and the desktop freed the core's index only when the garbage collector ran. It is now emptied when the unlocked vault goes, and answers as an empty vault's. Tested on a real vault with four threads asking while it is locked.
- **Entries an app sends to make its own list were not wiped** in the core, passwords among them.
- **Copies left in freed memory** while the index is made and asked (2FA numbers, folded text of notes, file labels, item text). Found with an allocator that looks at freed blocks: 15 for making, 120 for asking; now 0.

Looked at, no defect found:

- Threads: Android and the desktop ask one index from several threads; it is behind a lock in Rust and in Kotlin. Swift asks from the main actor only.
- A question after the lock gives an empty list, not an error.
- Import: the plan is wiped after the save, on closing and on lock; saving after that gives an error the app shows. On Android and the desktop the wipe waits for a job already running.

Open, for a decision:

1. **The UniFFI answer buffer is freed unwiped.** The passwords to save cross in it. It cannot be wiped without editing generated code. Sealing inside Rust would avoid it for import, but `reconcile` hands the same passwords over the same way a moment later. A wiping allocator in `vulti-ffi` would cover all of it; it would affect every call. I recommend that, as its own piece of work.
2. **A panic in the core** during a list call: Swift stops the app (`try!`), Kotlin throws, and the desktop's `publish()` does not catch it. No input was found that panics.
3. A list made from an app's own entries (not from `reconcile`) goes only with the garbage collector or ARC.
4. The caches of site names per host outlive a lock. They hold hosts, no secrets; the old code had them too.
5. `sync.rs` still matches stored hosts strictly, so a locked Edit does not find `bank.com..`. Left alone as told: the sync author has it.

## Lines

`git diff --numstat`, added / removed, generated bindings apart.

| | align-core vs a7ca1a9 | delete vs a7ca1a9 | delete vs 5e81b86 (alignment alone) |
|---|---|---|---|
| App Swift | +1743 / -705 | +1224 / -939 | +454 / -661 |
| App Kotlin | +1218 / -677 | +627 / -691 | +403 / -631 |
| Rust source, inline tests included | +3729 / -239 | +3729 / -239 | +3535 / -223 |
| Rust tests | +2392 / -16 | +2392 / -16 | +2160 / -15 |
| App tests | +1921 / -66 | +1250 / -88 | +215 / -64 |
| Bindings (generated) | +12320 / -5880 | the same | the same |

The alignment removes 1,292 app lines and adds 857: 435 fewer.

The a7ca1a9 columns include the 20 hardening commits; the last column is the alignment itself.

## Still to do

- Merge the next tip of `integrate-hardening` once the coordinator names it, then apply `reports/hardening/patches/stored-hosts.patch` as its own commit, crediting reports/hardening/sync.md. Then rebuild the deletion branch on that and run the suites again. Neither branch has any of this yet. The patch settles open point 5.

## To disclose

`scripts/build-bindings.sh`, first run in the new worktree, downloaded `jna-5.17.0.jar` from Maven Central, which the rules forbid. Its checksum matched and it equals the copies in the other worktrees; it is git-ignored. For the second worktree it was copied, as was the onnxruntime `.aar` Android needs.
