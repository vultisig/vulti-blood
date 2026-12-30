# Step 4: the merge, now `vulti-wip/merge-3`

2026-12-27, Linux x86-64 cloud container, 4 cores, rustc 1.100.1, Java 17.0.21, Kotlin 2.4.21. **No Swift was compiled or run.**

**Tip: `13a1b2f7ee4b330ec5bde2971fdd8ea7a068ac28`**, in `vultisig/vulti-blood` only: `merge-2`'s recipe with round 4 of the agent tools in place of round 3. No conflict. **Every Linux suite passes, switch on and off, 0 failed.** It is **not to ship** before the Mac has compiled it.

`merge-1` (`55e70aba`), `merge-2` (`bd171043`) and `align-core` (`3f6bfc16`) are unmoved; the reports of the first two follow.

## merge-3: what was merged

`vulti-wip/align-agent-round4` at `dd7f64f0a0cdad346b825307b42d7aac673528c9` (round 3 and five commits on it), onto `55e70aba` with `--no-ff`.

- **Conflicts: none.** 17 files were changed by both sides: `Controller.kt`, `EntryList.swift`, `AppModel.swift`, `VaultViews.swift`, `sync.rs`, `APP-UI.md`, `SPEC.md`, the ten translation files. In each, what the merge changes is what the agent rounds change; in `sync.rs` both sides had added the same `use` line.
- **`sync.rs`, read by hand,** as both sides work on merging: `harden-merge-stamp` keeps an entry's change times right after a merge, and round 4's rename rule reads those times. They fit. As I read it, merge stamp also cures what round 4 lists as found and not changed, "an edit made right after a merge claims every field". No test here was written for the two together.
- **Bindings:** round 4 changes none. Compared with the generator's output in a temporary folder: Kotlin, Swift, header and modulemap are the same to the byte, with merge-1's four hashes. `build-bindings.sh` was not run.
- No change to `Cargo.lock` or the Gradle files. The translations have 1,673 keys each, none twice.
- **Not in it:** the `align-agent-delete` branches (the owner has not decided), the `release-26.8` patches, `harden-iroh-split`, `harden-tailcat-address`.

## merge-3: suites at `13a1b2f7`

One at a time. Passed / failed / ignored.

| Suite | merge-2 `bd171043` | merge-3 `13a1b2f7` |
|---|---|---|
| fmt; clippy `-D warnings` | clean | clean |
| workspace, dev | 898 / 0 / 15 | **905 / 0 / 15** |
| workspace, `--release` | 904 / 0 / 8 | **911 / 0 / 8** |
| convergence (`--ignored`) | 1 | **1** |
| desktop, on / off | 490 / 490 | **497 / 497**, 0 failed, 0 skipped |
| Android unit, on / off | 40 / 40 | **40 / 40** |
| engine: all, retireddecoy, item, on | 1500, 107, 112 | **1500, 107, 112** |
| the same, off | first run 1499 of 1500, 107, 112; again: 1500, 107, 112 | **1500, 107, 112** |

- Round 4 adds 7 Rust and 7 desktop tests, which is the whole difference.
- **The two `protocol_wipes` tests** that fail in dev on round 4 alone pass here: `harden-handshake-wipe` is in the merge.
- **The engine check that failed once at merge-2** (`ask, passed on: A, away, has not seen it`) passed, but the switch-off suite ran only once here. Its cause is still not proved, and nothing here was meant to mend it.
- A time limit stopped the script after "Android, on"; the last three suites ran in a second go, on the same clean tree.

## merge-3: each fix's own test

All pass, in the suites above: the tie, the passkey's site id, merge stamp, handshake wipe (dev and release); `RosterOrderTest`, `LockDuringNoteTest`, `browserFillsTheCodeOnlyWhileUnlocked`, the `okta.com` and the quick-race checks (on and off); and round 4's own, `renames.rs`, `what_waits_for_a_login_outlives_its_renames`, `an_agent_pushes_no_password_out_of_the_history`, `an_access_sheet_that_was_not_shown_is_told`, and on the desktop, on and off,
`anAgentPushes…`, `theAccessSheetDoesNotComeUpWithoutEnd`, `openingTheWindowLets…`, `aRenameElsewhereDropsNoPassword`, `twoCodesAfterALockedRenameBothStay`, `eachUnlockEndsTheRotationsFromBeforeIt`, `deleteNamesWhatWaitsForTheLogin`. `stamp_tie.rs` passes in a scratch tree, dev.

## merge-3: the agent attacks

The third review's two patches, in scratch trees on merge-3 and on `dd7f64f0`. The core patch did not apply to `agent_tools.rs`, so I put its added tests at the end of the file, unchanged. **Both trees fail the same three core tests** (merge-2: 8) **and the same one of 113 on the desktop** (merge-2: 2 of 107).

| Failing | What it is |
|---|---|
| `r3_the_access_sheet_without_end` | Closed in the app; the test cannot see it. Its stand-in for the app shows every sheet. The app does the counting, and `theAccessSheetDoesNotComeUpWithoutEnd` holds it |
| `r3_a_name_taken_tells_of_a_login_not_allowed` | As at merge-2, left of A: a taken name is refused, so a try tells of it; three tries for a login in an access |
| `r3_the_users_change_after_a_lock_is_seen` | **Passed at merge-2.** It wants an agent allowed again once the user has changed the password of a login with ten earlier ones. Round 4's strict rule refuses that on purpose; I read the refusal, and it is that rule's |
| desktop `rev3fTwoAlikeAndTheButton` | As at merge-2, J: it reads the vault's list, not the app's. It picks four times, right or wrong by chance, so it can pass: once in 16 runs, on `dd7f64f0`, off. `ofTwoAlikeReviewKnowsWhoseThePasswordIs`, which reads the app's list, passed in all of them |

- **Failing at merge-2 and passing now:** the history (2), H, K (core and desktop), and C at the engine (2).
- **For the owner, from the third row:** the refusal ends "or change the password themselves". After the user does that, the agent is still refused, as there are still ten earlier ones. The words can be read as a way to let the agent on again; they are not.

## merge-3: not run

- **Anything of Apple's**; `stack_wipe.rs` (4 tests, arm64 only); tailcat, iroh, `netlab`; the apps, a browser, devices, emulators; Windows.
- Android's unit tests used `onnx-stub.sh`'s stand-in and left out `checkNativeLibs`.
- The differential harnesses, fuzz and model runs, and checks taken out, on the merge. The second review's patches (run on merge-1 only).

## merge-3: needs a Mac

`W` is a clean worktree of `vulti-wip/merge-3` at `13a1b2f7`; `VB_IOS` a `bindings/ios` with CTailcat and CVultiNet; the screen unlocked. This takes the place of merge-2's list.

```
# 1. The bindings. The diff should be empty.
sh $W/scripts/build-bindings.sh && git -C $W diff --exit-code -- bindings

# 2. The typechecks: this Swift has never been compiled together.
cd vulti-blood/harness/agent-tools/suites
bash core.sh $W /tmp/core
VB_IOS=... bash apple.sh $W /tmp/ap-off off
VB_IOS=... bash apple.sh $W /tmp/ap-on on

# 3. The harness itself, whole run included, then the agent's part again: its unlock check failed on the Mac before.
bash real.sh $W /tmp/real-off off
bash real.sh $W /tmp/real-on on
for i in 1 2 3 4 5; do /tmp/real-off/harness --agent; /tmp/real-on/harness --agent; done

# 4. arm64 only, then the wipes.
cd $W && cargo test --locked --release -p vulti-core --test stack_wipe
cd $W && cargo test --locked -p vulti-core --test protocol_wipes --test handshake_wipe
```

- **Swift that round 4 changed and that was never compiled:** `AgentRotationBefore.swift`, `AgentRotation.swift`, `VaultSession.swift`, `EntryList.swift`, `VaultViews.swift`, `SharingModel.swift`, `AgentTest.swift`.
- **From round 3, never compiled in this merge:** `AgentService.swift`, `AgentMCPBefore.swift`, `Unlock.swift`, `AgentViews.swift`, `AppModel.swift`. Look first at `EntryList.swift`, `VaultViews.swift` and `AppModel.swift`, which both sides changed; then what merge-1's list names.
- **New or changed in `--agent`:** "and the next unlock drops the unfilled one", "each time of 20"; "a full history: refused…", "nor in another access…", "over five accesses…"; "the access sheet does not come up without end"; "the delete question names what waits for that login".
- **By hand, round 4:** close the access sheet three times, ask again, open the window, ask again; delete a login with an agent's password waiting; in Review, "The site took it" for a password with no login.
- **By hand, round 3:** rename a login while an agent's password for it waits (the message shows, the form stays), also in the popup and for an Edit in Review; the access sheet with a login that has alternate sites. Then the Xcode project in Release, and the lists merge-1's section names.
- The new texts of rounds 3 and 4 in ten languages are machine-made: they need a native check.

---

# The second merge, `vulti-wip/merge-2`

2026-12-26, Linux x86-64 cloud container, 4 cores, rustc 1.100.1, Java 17.0.21, Kotlin 2.4.21. **No Swift was compiled or run.**

**Tip: `bd171043e58306e54c1f94c8b698d1fccc9a08f9`**, in `vultisig/vulti-blood` only: `merge-1` with the final round 3 of the agent tools. No conflict. Every suite passes on Linux, switch on and off, but for **one engine check that failed in one of four switch-off runs**
(below; cause not proved). Nothing known makes it unfit to merge privately. It is **not to ship** before the Mac has compiled it and the owner's points are decided.

`merge-1` (`55e70aba`) is unmoved; its report is the second half of this file.

## merge-2: what was merged

`vulti-wip/align-agent-round3` at `23bf363add856627439d496ca77a143d07cfec0a`, 13 commits on `6d59c64`, onto `55e70aba` with `--no-ff`.

- **Conflicts: none.** 15 files were changed by both sides (`Controller.kt`, `AppModel.swift`, `VaultViews.swift`, `APP-UI.md`, `SPEC.md`, the ten translation files). In each, what the merge changes is exactly what round 3 changes. The translations have 1,670 keys each, none twice.
- **Bindings:** round 3 changes none, so there was nothing to merge by hand. Compared again with the generator's output in a temporary folder: Kotlin, Swift, header and modulemap are the same to the byte, with the four hashes of merge-1. `build-bindings.sh` was not run.
- No change to `Cargo.lock`; no new crate.

## merge-2: suites at `bd171043`

One at a time. Passed / failed / ignored.

| Suite | merge-1 `55e70aba` | merge-2 `bd171043` |
|---|---|---|
| fmt; clippy `-D warnings` | clean | clean |
| workspace, dev | 887 / 0 / 15 | **898 / 0 / 15** |
| workspace, `--release` | 893 / 0 / 8 | **904 / 0 / 8** |
| convergence (`--ignored`) | 1 | **1** |
| desktop, on / off | 479 / 479 | **490 / 490**, 0 failed, 0 skipped |
| Android unit, on / off | 40 / 40 | **40 / 40** |
| engine: all, retireddecoy, item, on | 1500, 107, 112 | **1500, 107, 112** |
| the same, off | 1500, 107, 112 | **first run 1499 of 1500**, 107, 112; again: 1500, 107, 112 |

Round 3 adds 11 Rust and 11 desktop tests, which is the whole difference. A restart of the container cut the first desktop run short; the counts are of a full run after it.

**The engine check that failed:** `ask, passed on: A, away, has not seen it` (`ShareTests.kt:1035`), switch off. A phone in the background is not to get a member's ask for a code; this once it had it within half a second of `stop()`. After that run, "all" passed three times more with the switch off.
`AutoSync.kt`, which passes asks on, is the same as at `align-core`, and round 3 changes nothing in the engine but `VaultSession.kt`. My reading is a session still closing as the ask comes, in the test or in the engine, and older than this merge. **I have not proved that**, and did not try the base for it. I found no report that names this check before.

## merge-2: each fix's own test

All pass: the tie, the passkey's site id, merge stamp and handshake wipe (core tests, dev and release; `stamp_tie.rs` in a scratch tree, dev); `RosterOrderTest`, `LockDuringNoteTest`, `browserFillsTheCodeOnlyWhileUnlocked`, the `okta.com` check and the quick-race checks (on and off);
and round 3's own, in `agent_tools.rs`, `AgentRotationTest` (55) and `AgentNewSiteUiTest` (3).

## merge-2: the agent attacks

The third review's `core-00e9cef.patch` and `desktop-00e9cef.patch`, in scratch trees on merge-2 and on `23bf363`. **Both fail the same tests:** 8 in the core; 2 of 107 on the desktop, on and off.

| Failing | What it is |
|---|---|
| `r3_an_earlier_password_of_the_users_over_accesses`, `r3_no_mix_with_merges_pushes_one_out` | **the owner's:** the history |
| `r3_the_access_sheet_without_end` | **the owner's:** the endless access sheet (7) |
| `r3e_a_rename_on_a_device_that_has_not_synced` | **the owner's:** H, the engine's rule |
| `r3f_two_codes_that_come_after_a_rename`; desktop `rev3fTwoCodesAfterALockedRename` | **the owner's:** K, the engine's rule |
| `r3_a_name_taken_tells_of_a_login_not_allowed` | **left of A:** a name another login has is still refused, so a try tells of it; the fourth try is refused whatever the name. By design, three tries for a login in an access |
| `r3_a_rename_drops_the_password_that_waits`, `r3_a_rename_deletes_another_login` | **C, closed in the apps:** the tests call the engine directly, which is unchanged; `theUsersOwnRenameDoesNotLoseWhatWaits` passes |
| desktop `rev3fTwoAlikeAndTheButton` | **J, closed in the app; the test cannot see it:** next paragraph |

- **J.** The test reads the vault's list; `23bf363` puts the app's list in order, which is what the button uses. So this test fails with the fix in too, on `23bf363` as well (`agent-fixes.md` reads as if it passed). I changed a scratch copy to read the app's list: in 24 tries, 12 on and 12 off, it named the right login within 3 ms of the tool's reply, and still did 1.5 s later.
  For those milliseconds the list can name the other one.
- **The delete line** (deleting a login drops the password that waits for it, without a word) is the owner's too. No test in the patches fails for it.
- Failing at merge-1 and passing now, in the patches: B, D, F, C's two on the desktop, and A on the desktop. E is not in these patches; round 3's own `a_lock_under_a_call_leaves_no_password` passes.

## merge-2: not run

- **Anything of Apple's**; `stack_wipe.rs` (4 tests, arm64 only); tailcat, iroh, `netlab`; the apps, a browser, devices, emulators; Windows.
- Android's unit tests used `onnx-stub.sh`'s stand-in and left out `checkNativeLibs`.
- The differential harnesses, fuzz and model runs, and checks taken out, on the merge. The second review's patches (run on merge-1 only).
- Not merged, as not in the task: `harden-iroh-split`, the `align-agent-delete` branches.

## merge-2: needs a Mac

`W` is a clean worktree of `vulti-wip/merge-2` at `bd171043`; `VB_IOS` a `bindings/ios` with CTailcat and CVultiNet; the screen unlocked.

```
# 1. The bindings. The diff should be empty.
sh $W/scripts/build-bindings.sh && git -C $W diff --exit-code -- bindings

# 2. The typechecks: this Swift has never been compiled together.
cd vulti-blood/harness/agent-tools/suites
bash core.sh $W /tmp/core
VB_IOS=... bash apple.sh $W /tmp/ap-off off
VB_IOS=... bash apple.sh $W /tmp/ap-on on

# 3. The harness itself, whole run included.
bash real.sh $W /tmp/real-off off
bash real.sh $W /tmp/real-on on

# 4. arm64 only, then the wipes.
cd $W && cargo test --locked --release -p vulti-core --test stack_wipe
cd $W && cargo test --locked -p vulti-core --test protocol_wipes --test handshake_wipe
```

- Look first at `AppModel.swift` and `VaultViews.swift` (both sides changed them), then `AgentRotation.swift`, `AgentRotationBefore.swift`, `AgentService.swift` and what merge-1's list names.
- New in `AgentTest.swift`: alternate sites are asked about and listed. A, C, D, E, F, G, I and J have no Swift test.
- By hand: rename a login while an agent's password for it waits (the message shows, the form stays), also in the popup and for an Edit in Review; the access sheet with a login that has alternate sites. Then the Xcode project in Release, and the lists merge-1's section names.
- Round 3's new text in ten languages is machine-made: it needs a native check.

---

# The first merge, `vulti-wip/merge-1`

**The merge holds on Linux.** Tip `55e70aba1cc9911993b1117c9112b16b8cfe075c`, in `vultisig/vulti-blood` only. Every suite passes, switch on and off, and every count is the sum of the parents'.
No test was lost, and the two known debug failures of `protocol_wipes.rs` are gone (`harden-handshake-wipe` mends them). No conflict needed a judgement about behaviour, security or cryptography.
The agent tools' holes that were open at `6d59c64` are open here too, no more and no fewer: **not to ship**.

This branch stays at this tip; round 3 is in `merge-2`, above.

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
- The differential harnesses (`harness/agent-tools`, `harness/rules`), the fuzz and model runs, and checks taken out, on the merge.
- Not merged, as not in the task: `vulti-wip/harden-iroh-split`, `align-agent-round3`, the deletion branches.

## Needs a Mac

`W` is a clean worktree of `vulti-wip/merge-1`; `VB_IOS` a `bindings/ios` with CTailcat and CVultiNet; the screen unlocked.

```
# 1. The bindings: made, compiled and smoke-tested. The diff should be empty.
sh $W/scripts/build-bindings.sh && git -C $W diff --exit-code -- bindings

# 2. The typechecks first: this Swift has never been compiled together, much of it not at all.
cd vulti-blood/harness/agent-tools/suites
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
- Pushed: `vulti-wip/merge-1` (new, then one fast-forward), `vulti-wip/merge-2` (new) and this file. Nothing to `vultisig/vulti`; no force; no new crate. Downloads were Cargo's locked crates and Gradle's declared dependencies.
