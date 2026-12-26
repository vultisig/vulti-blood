# Step 4: the merge, `vulti-wip/merge-1`

2026-12-26, Linux x86-64 cloud container, 4 cores, rustc 1.100.1, Java 17.0.21, Kotlin 2.4.21. **No Swift was compiled or run.**

**The merge holds on Linux.** Tip `55e70aba1cc9911993b1117c9112b16b8cfe075c`, in `vultisig/vulti-blood` only. Every suite passes, switch on and off, and every count is the sum of the parents'.
No test was lost, and the two known debug failures of `protocol_wipes.rs` are gone (`harden-handshake-wipe` mends them). No conflict needed a judgement about behaviour, security or cryptography.
The agent tools' holes that were open at `6d59c64` are open here too, no more and no fewer: **not to ship**.

The branch is on hold at this tip until round 3 of the agent tools is final (the coordinator's word).

## What was merged

Base: `align-core` `3f6bfc16`, not moved. Each with `git merge --no-ff`, in this order:

| | Branch | Commit | Merge | Conflicts |
|---|---|---|---|---|
| 1 | `align-rules` (the tip then) | `1cc7274f` | `1c22014` | none |
| 2 | `harden-mcp-hang` | `8261e5a5` | `9cf7a6c` | none |
| 3 | `harden-sync-tie` | `0ea129d3` | `b2d5b22` | none |
| 4 | `harden-passkey-rpid` | `f6dd82bb` | `6c9ea80` | none |
| 5 | `harden-merge-stamp` | `2df18a7b` | `a9bf992` | none |
| 6 | `harden-setup-roster` | `67bbb083` | `0fb2e90` | none |
| 7 | `harden-locked-code` | `e3ac0efa` | `034b11b` | none |
| 8 | `vulti-wip/align-agent` | `6d59c64a` | `9487872` | five files, below |
| 9 | `vulti-wip/harden-handshake-wipe` | `800ff817` | `94ab684` | none |
| 10 | `vulti-wip/harden-quick-race` | `d8799c36` | `1888b40` | none |
| 11 | `align-rules` again, **`a0d58afa`**, the CSV export | `a0d58afa` | `55e70ab` | none |

11 is one commit on `1cc7274`, pushed while the suites ran at `1888b40`. All counts below are from `55e70ab`, after it.

## Conflicts, all in merge 8

In each, both sides added lines at the same place and neither changed the other's. Every line of both was kept.

| File | `align-rules` wanted | `align-agent` wanted | Chosen |
|---|---|---|---|
| `android/vault/src/rust/on/RustCore.kt` | six flags: `items`, `limits`, `joins`, `roster`, `cards`, `codes` | one flag: `agent` | all seven |
| `android/vault/src/rust/off/RustCore.kt` | the same | the same | all seven |
| `crates/vulti-core/src/lib.rs` | four lines of module docs | one | all five (the `mod` lines merged by themselves) |
| `bindings/kotlin/.../vulti_ffi.kt` | type `CodeAction`; the converter for an optional `Double` | types `AgentAnswer`, `AgentStep`; the converter for an optional `Boolean` | all, in the generator's order |
| `bindings/swift/vulti_ffi.swift` | the same | the same | the same |

**Merged by git without a conflict, and read by me:** `QuickTier.swift` and `AppModel.swift` (each changed by `align-rules` and `align-agent`, in separate places), `Quick.kt` (`harden-locked-code` and `harden-quick-race`),
`vulti-ffi/src/lib.rs`, `CoreUnitTest.kt`, `DesktopLoopbackTest.kt`, `APP-UI.md`; `SPEC.md` in part. The ten translation files are exactly the union of both sides' changes, with no key twice.
For Swift I also searched by script: every Swift file is in the Xcode project, and nothing one branch removed is named in lines another added. That is no compile.

### Bindings: merged by hand, not regenerated; none is stale

`scripts/build-bindings.sh` was not run (it needs macOS) and no generator output was put into the tree. To check the hand merge, the generator's output for the merged core was written to a temporary
folder, as CI's "Bindings match the core" does, and compared. **For Swift I did the same comparison**, which other sessions did only for Kotlin. All four are the same to the byte, at merge 8 and at the tip:

| File | sha256 at `55e70ab` |
|---|---|
| `bindings/kotlin/uniffi/vulti_ffi/vulti_ffi.kt` | `4fbd10cf3d13a117...` |
| `bindings/swift/vulti_ffi.swift` | `8bc21929d3eb7863...` |
| `bindings/swift/vulti_ffiFFI.h` | `a2f311953d6787da...` |
| `bindings/swift/vulti_ffiFFI.modulemap` | `f1883c64a319a1cd...` |

## Suites at `55e70ab`

`suite.sh`, one at a time, nothing of mine beside them.

| Suite | Result |
|---|---|
| fmt; clippy, workspace, all targets, `-D warnings` | clean; clean |
| workspace, dev | **887 passed, 0 failed, 15 ignored** |
| workspace, `--release` | **893 passed, 0 failed, 8 ignored** |
| convergence (`--ignored`) | 1 passed |
| native libraries and relay, debug and release | exit 0 |
| Kotlin bindings match the core | same file |
| desktop, on / off | **479 / 479, 0 failed, 0 skipped** |
| Android unit, on / off | **40 / 40, 0 failed** |
| engine: all, retireddecoy, item, on | **1500, 107, 112 passed** |
| the same, off | **1500, 107, 112 passed** |

- `android-on` first stopped at Maven Central's 429, before any test. The 40 are from the run after it.
- Release has 901 tests and dev 902: `vulti-relay/tests/host.rs` (one test, from `harden-mcp-hang`) is built in debug only.
- Earlier, at `1888b40` (without the CSV commit): dev 885 / 0 / 15, release 891 / 0 / 8, convergence 1, desktop on 478 of 478. Desktop off, Android and engine were not run there.
- None of the known flakes came up: `sharingWithAnotherAccount`, "phone 1 set up", `ChoosePicture`, "silent guest".

### Beside the parents

The parents' figures are their own sessions', from their reports; I ran none of these again. Passed / failed; "n.r." is not reported.

| Commit | dev | release | desktop on, off (tests) | Android | engine "all", on, off |
|---|---|---|---|---|---|
| `align-core` `3f6bfc16` | 743 / 2 | 752 / 0 | 424, 424 | 39 | 1494, 1494 |
| `align-rules` `a0d58afa` | 773 / 2 | 782 / 0 | 434, 434 | 40 | 1494, 1494 |
| `harden-mcp-hang` | 751 / 2 | n.r. | 424 (1 failed), 424 | n.r. | n.r. |
| `harden-sync-tie` | 744 / 2 | n.r. | 424 (1 failed), 424 (1 failed) | 39 | 1494, 1494 (1 failed) |
| `harden-passkey-rpid` | 745 / 2 | n.r. | 424, 424 | 39 | 1496 (1 failed), 1496 (1 failed) |
| `harden-merge-stamp` | 745 / 2, and a third new test since | n.r. | 424, 424 | 39 | 1494, 1494 |
| `harden-setup-roster` | 743 / 2 | 752 / 0 | 427 (1 failed), 427 (1 failed) | 39 | 1494, 1494 |
| `harden-locked-code` | 743 / 2 | not run again | 426, 426 | 39 | 1494 (1 failed), 1494 (1 failed) |
| `align-agent` `6d59c64a` | 834 / 2 | 837 / 0 at `7dd0fcf` | 464, 464 | 39 at `7dd0fcf` | 1494, 1494 at `7dd0fcf` |
| `harden-handshake-wipe` | 752 / 0 | 759 / 0 | 424, 424 (1 failed) | 39 | 1494 (after two runs with failures), 1494 |
| `harden-quick-race` | 743 / 2 | n.r. | 424, 424 | 39 | 1498, 1498 |
| **the merge** | **887 / 0** | **893 / 0** | **479, 479** | **40** | **1500, 1500** |

The sums, from the base: dev 743 + 30 + 8 + 1 + 2 + 3 + 91 + 7, and the 2 mended, = 887. Desktop 424 + 10 + 3 + 2 + 40 = 479. Engine 1494 + 2 + 4 = 1500.

## Each fix's own test, on the merge

| Fix | Test | Result |
|---|---|---|
| the tie | `a_save_after_two_in_one_second_has_the_same_change_times_every_time`; `reports/crypto/vault/stamp_tie.rs`, in a scratch tree | pass, dev and release; pass, dev |
| the passkey's site id | `an_rp_id_with_a_space_before_its_last_dot_is_refused`, `a_passkey_stored_with_a_space_...`; the `okta.com` check of the engine test | pass, dev and release; pass, on and off |
| merge stamp | the three of `merge_stamps.rs` | pass, dev and release |
| roster order | `RosterOrderTest`, 3 tests | pass, on and off |
| lock during a note | `LockDuringNoteTest`, 2 tests; `browserFillsTheCodeOnlyWhileUnlocked` | pass, on and off |
| quick race | the four new engine checks | pass, on and off |
| handshake wipe | `protocol_wipes.rs`, `handshake_wipe.rs` | pass, dev and release |

"Dev and release" are tests of the core alone, where the switch plays no part. I did not take the fixes out again to see the tests fail on the merge: their own reports show that.

### The agent attacks

The reviewers' patches in a scratch tree on the merge, and the same on `6d59c64`. `core-6d59c64.patch` and `desktop-6d59c64.patch` apply as they are. The second review's (`core-attacks.patch`, `desktop.patch`) no longer do, so I added
their tests at the end of the files, without `r8_kept` (what it calls is gone) and the `gap2*` (in the branch now).

**The merge and `6d59c64` fail the same tests**: 20 in the core; 8 of 80 on the desktop, the same on and off. So the merge opens nothing and closes nothing here.

| Failing | What it means |
|---|---|
| core: three about names and sites taken; desktop `rev3dATakenNameTellsOfLoginsNotAllowed` | **open: A** |
| core `r3_an_alternate_site_is_on_the_sheet`; desktop `rev3dASiteAddedBefore` | **open: B** |
| core `agent_review_3.rs`, both; desktop `rev3dTheUsersRename`, `rev3dTheUsersMove` | **open: C** (the engine) |
| desktop `rev3dAnOldCodeKeptOverTheNewOne` | **open: D** |
| core `r3_a_lock_under_a_call_leaves_no_password` | **open: E** |
| core `r3_the_users_change_after_a_lock_is_seen`, `r3_a_site_the_user_left_in_an_earlier_access` | **open: F** |
| core `r3_an_earlier_password_of_the_users_over_accesses`, `r3_no_mix_with_merges_pushes_one_out` | **open**: the history, the owner's question |
| core `r3_` and `r6_the_access_sheet_without_end`; desktop `rev2TheAccessSheetWithoutEnd` | **open: 7** |
| core `r2_*`, `r8_*` (4), `r9_*`; desktop `rev2HistoryWithForms`, `rev2HistoryWithNoBrowser` | **closed**: the test stops because the tool refuses (read in each message) |
| core `r4_a_report_that_nothing_went_in` | **closed in the app**: it hands the core a forged report directly; `rev2AReportFromNoBrowser` passes, on and off |

All the other attacks pass, so are closed: among them a program adding its site through the real relay, an agent's rename or move that loses a password, a rename that deletes another login, the 2FA key discarded, the way back to a site the user left,
a name the agent gave, a page asking while armed again (0 of 1,500 lost, on and off), and Allow in the access sheet's first frame.

## Not run

- Anything of Apple's; `stack_wipe.rs` (4 tests, arm64 only); tailcat, iroh and `netlab` (libtailcat was not built); the apps, the extension in a browser, a device or emulator; Windows.
- Android's unit tests used `onnx-stub.sh`'s stand-in and left out `checkNativeLibs`.
- The differential harnesses (`harness-agent-tools`, `harness-rules`), the fuzz and model runs, and checks taken out, on the merge.
- Not merged, as not in the task: `vulti-wip/harden-iroh-split`, `align-agent-round3`, the deletion branches.

## Needs a Mac

`W` is a clean worktree of `vulti-wip/merge-1`; `VB_IOS` a `bindings/ios` with CTailcat and CVultiNet; the screen unlocked.

```
# 1. The bindings: made, compiled and smoke-tested. The diff should be empty.
sh $W/scripts/build-bindings.sh && git -C $W diff --exit-code -- bindings

# 2. The typechecks first: this Swift has never been compiled together, much of it not at all.
cd vulti-blood/harness-agent-tools/suites
bash core.sh $W /tmp/core
VB_IOS=... bash apple.sh $W /tmp/ap-off off
VB_IOS=... bash apple.sh $W /tmp/ap-on on

# 3. The harness itself, whole run included.
bash real.sh $W /tmp/real-off off
bash real.sh $W /tmp/real-on on

# 4. arm64 only.
cd $W && cargo test --locked --release -p vulti-core --test stack_wipe
cd $W && cargo test --locked -p vulti-core --test protocol_wipes --test handshake_wipe
```

- Look first at `QuickTier.swift` and `AppModel.swift` (two branches each), then at `harden-quick-race`'s four files and `align-rules`' import views, which no compiler has seen.
- Then the Xcode project in Release, and each branch's own "Needs a Mac" by hand: `agent-fixes.md`, `rules.md`, `mcp-hang.md`, `setup-fault.md`, `locked-code.md`.

## Notes

- Commits are by `vulti-admin`, with no session link. Their `Co-Authored-By` names the model that did this work, not the one the task named, as in the earlier sessions.
- Pushed: `vulti-wip/merge-1` (new, then one fast-forward) and this file. Nothing to `vultisig/vulti`; no force; no new crate. Downloads were Cargo's locked crates and Gradle's declared dependencies.
