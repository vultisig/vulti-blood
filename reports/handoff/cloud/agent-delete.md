# Agent tools, the deletion branch on Linux

**The newest is the last section, r4: `vulti-wip/align-agent-delete-r4` at `dd5e5c6`, on `align-agent` `6d59c64`. What comes before it is on older tips.**

2026-12-25. `vulti-wip/align-agent-delete-r1` at `adb9b1e`, against `align-agent` at `6505d9a`.
Linux x86-64, 4 cores, rustc 1.100.1, Java 17.0.21, Kotlin 2.4.21. Nothing Apple was compiled or run.

## Answer

**The branch is good on Linux.** It compiles and every suite passes with the switch on and off, except two debug-build checks that fail on `6505d9a` too.
The deletion is complete and only a deletion. The old and new Kotlin wrappers give the same numbers over 20,000 sessions. No Swift was compiled: that is the
main thing left.

## What was run

At `adb9b1e`:

| Suite | Here | Mac, earlier tips |
|---|---|---|
| fmt; clippy `-D warnings`, all targets | exit 0; exit 0 | clean |
| Rust workspace, release | **785 passed, 0 failed, 8 ignored** | 789 passed, 0 failed, 8 ignored |
| Rust workspace, debug | **776 passed, 2 failed, 15 ignored**: "Found on the way" | not run |
| Convergence, ignored test, debug | 1 passed, 73.76 s | not listed |
| Native libraries and relay, debug and release | exit 0 | |
| Kotlin bindings made again | exit 0, same hash | the same |
| Desktop, switch on | 429, 0 failed, 0 skipped | 428 |
| Desktop, switch off | 429, 0 failed, 0 skipped | 428 |
| Android unit, on and off | 39 and 39, 0 failed | 39 |
| engine-test all / retireddecoy / item, on | 1494 / 107 / 112, 0 failed (second run) | 1494 / 107 / 112 |
| the same, off | 1494 / 107 / 112, 0 failed | the same |

- 429, not 428: `twoAgentsAtOnceLoseNothing` came with `5438597`, after the Mac's full run.
- 785, not 789: `stack_wipe.rs` has 4 tests for arm64 only. So those four were not run here. Debug builds also skip 7 of the picture tests.
- **The first engine run with the switch on had one failure** (1493 ok): "silent guest: the host stops waiting, ... 3781 ms". The check allows a save's time
  and 1.5 s by the clock, and two other suites and a Gradle build ran beside it. The second run, beside one desktop suite, had none. I take it for load, not
  proven.

## What "off" means here

The branch takes `RustCore.agent` away, so the agent's tools are the core's **whatever the switch says**. The switch still builds and still
chooses for the other three: the site rule, the importer, the vault list. So:

- "On" and "off" were both run for desktop, Android and engine. For the agent tools the two are the same code; off tests them together
  with the old site, import and list code, which is what a release build of this branch would be.
- **For the owner:** merging this branch turns the core's agent tools on in release builds. "Release builds keep the switch off" then no
  longer covers them. That is what the deletion is for, but it is a release decision.
- There is no second path left for the agent tools on this branch, so "holds in both paths" is checked on `6505d9a` (below, `off`).

## Is it complete, and only a deletion

`git range-diff 5438597..21f7bc7 6505d9a..adb9b1e` says `=`: the rebase changed nothing in the commit. 13 files, +11 -2,560. `crates/`,
`bindings/`, the desktop tests and the engine test are untouched.

| File | What went | Judged |
|---|---|---|
| `AgentMCPBefore.swift`, `AgentRotationBefore.swift`, `AgentMcpBefore.kt`, `AgentRotationsBefore.kt` | the whole files | Kotlin: it compiles without them. Swift, by reading: nothing they declare at file level (`agentNoteLineMax`, `agentNoteMax`, `AgentLogin.json/.problems/.weakestFirst`, `AgentFillReport.json`, `AgentAfterSubmit.json`) is named anywhere else in `apple/` |
| `AgentRotations.kt` | `before` and its five branches | each line left is the switch-on branch, word for word |
| `AgentRotation.swift` | the same; `AgentAllowed.mayFill`, used only by the old code | the same. `filled` is no longer `async` and `grant` no longer `get async`: both are on an actor, and every caller outside it already says `await` |
| `QuickTier.swift`, `on/` and `off/RustCore.kt` | the `agent` flag | no reader left |
| `AgentTest.swift`, `main.swift` | `listing()`, which called `AgentMCPBefore` directly, and its call | covered in the core by `a_big_vault_is_listed_worst_first_a_page_at_a_time` (230 logins; counts, pages, order, the limit, site, problem and label filters, a wrong problem) |
| `project.pbxproj` | 28 lines, each naming one of the two Swift files | parsed at both commits: no id without an object, brackets balanced, every listed Swift file exists and every one in `apple/` is listed. Also four random `TEMP_` ids, renamed throughout by xcodegen |
| `SPEC.md` | the sentence on the `Before` files | right |

`git grep` for the four names and `RustCore.agent` finds nothing. Gradle takes whole folders, so no source set named the files.
Nothing else changed behaviour. No fix was needed, so **the branch was not touched**: its tip is still `adb9b1e`.

## Differential, the Kotlin side

Core as pinned (`5438597`; `6505d9a` differs from it only in one test file). Swift side not run. `threeway`, 20,000 sessions each.

| Runner | Seed | Ops | Not decided | Fills | Rule broken | 23 attacks |
|---|---|---|---|---|---|---|
| the wrapper at `6505d9a`, switch on | 41 | 791,676 | 0 | 12,808 | 0 | 0 worked |
| the wrapper at `adb9b1e`, switch on | 41 | 791,676 | 0 | 12,808 | 0 | 0 worked |
| the same | 51 | 790,442 | 0 | 12,872 | 0 | 0 worked |
| the old Kotlin at `6505d9a`, switch off | 42 | 790,515 | 0 | 12,487 | 0 | 0 worked |
| the same | 52 | 788,290 | 0 | 12,601 | 0 | 0 worked |

- Seed 41 gives the numbers of the Mac's report to the digit, before and after the deletion.
- Seed 42 had 790,524 ops and 12,488 fills on the Mac with both sides on. With Kotlin alone a session ends at a decided difference that Swift would have
  carried on past, so a small gap is expected; I did not trace it.
- Decided differences in seed 42, all in the report's table: 2,441 "one change, not two in a second", 156 dots at the end of an address, 1 retire.
- Fuzz, seed 44: "2000040 messages: 135406 done, 985308 refused, 414329 no JSON, 166985 with no reply; no panic, no password in a reply".
- Model: "20000 states (stopped at the most), 440000 acts tried, at most 8 in a row; the site has a new password in 6038; in all of them Vulti has the
  site's password".
- Fuzz and model are the core alone.

The harness needed three changes for this, committed in `harness/agent-tools`: `build-runners.sh` works on Linux and has a mode `off` (the wrappers with
the switch off: its `rule` mode fits only commits from before the wrappers, and does not compile at `6505d9a`); `attacks` takes `kotlin`; the Kotlin runner
is told UTF-8, as in a container without a locale it read ASCII and stopped with `MalformedInputException`.

## Found on the way, not from this branch

**Two checks of `crates/vulti-core/tests/protocol_wipes.rs` fail in a debug build** and pass with `--release`: the test's own self-check, and "responder",
where 16 bytes of a pairing offer's secret stay in the unused bytes of an empty `Option<Pin>` in the freed block. They fail the same way on `6505d9a`, and
this branch changes no Rust. I looked for the cause before I saw `reports/hardening/handshake-wipe/README.md`, and reached the same two (same block of
2,392 bytes, same offset 1,440). That report has the patches; I pushed nothing for it.

From `agent-review.md`, what it means here: finding 3 is in the old Swift and Kotlin only, so it is gone with them. Findings 1 and 2 are in the core, so
this branch has them, and with it **in release builds too**. My 0 of 23 attacks does not speak against finding 1: that attack is not among the 23.

## The machine and the script

- Android's unit tests were built against `onnx-stub.sh`'s stand-in for ONNX Runtime, not the real library, which this machine may not build. So the text
  reading of Scan card and Scan ID was compiled but its model code not run.
- `native` no longer builds libtailcat unless `TAILCAT=1`: that clones tailscale/tailcat and fetches Go modules, which the task did not allow. **No tailcat
  or iroh check was run.**
- `suite.sh` sets `LC_ALL=C.UTF-8`: without a locale Java 17 reads and writes ASCII.
- Maven Central answered "429 Too Many Requests" for about half an hour. The first desktop and Android runs failed at resolving dependencies, before any
  test, and were run again once those had been fetched with one worker and a minute between tries.

## To do this again on a new tip

`B` = the new `align-agent` tip, `D` = the new deletion tip, `V` = the Vulti clone, `J` = this folder. On 4 cores the desktop suite took 30 minutes a time, the
engine test 22 and the release workspace about 40.

```
. /opt/vt/env.sh; export LC_ALL=C.UTF-8 VB_OUT=/tmp/del
# 1. the branch
git -C $V worktree add -b align-agent-delete-r2 $V-del $B
git -C $V-del cherry-pick adb9b1e       # a fix in a *Before* file shows as "deleted by them": git rm it. A fix in
                                        # AgentRotation(s).swift/.kt is kept, only its `before` branch goes.
bash $J/delete-check.sh $V $B HEAD_OF_IT      # no leftovers, Xcode project whole; read the added lines it prints
# 2. the suites; a second worktree lets on and off run side by side
bash $J/suite.sh $V-del on  rust release native bindings desktop-on android-on engine-on
bash $J/suite.sh $V-del off desktop-off android-off engine-off
# 3. the differential, from vulti-blood. When the core changed, set `rev` in harness/agent-tools/Cargo.toml to $B first
#    and build once without --offline, or the old core is compared.
cargo build --locked --release -p vb-agent-tools
export VULTI_CLONE=$V VB_JNA=/opt/vt/jna-5.17.0.jar VB_TARGET=/tmp/rt
bash harness/agent-tools/build-runners.sh /tmp/r/wrap $B wrap      # these two must give the same numbers
bash harness/agent-tools/build-runners.sh /tmp/r/del  $D wrap
bash harness/agent-tools/build-runners.sh /tmp/r/off  $B off       # the old Kotlin, on the base only
for r in wrap del; do target/release/threeway /tmp/r/$r 20000 41 kotlin; target/release/attacks /tmp/r/$r kotlin; done
target/release/threeway /tmp/r/off 20000 42 kotlin; target/release/attacks /tmp/r/off kotlin
target/release/fuzz 2000000 44; STATES=20000 target/release/model
```

- After `VB_TARGET` has the core of `$B`, `VB_SKIP_CORE=1` spares building it again, if `delete-check.sh` says the core is the same.
- The engine test has checks against the clock: run it with nothing beside it.
- New rules (decision 12, the review's fixes) change what is "decided" and what the harness's own vaults must do: expect to change `rules.rs` and
  `threeway.rs` with them. The review's attacks should join the 23.

## Needs a Mac

Exactly what this machine could not do, on `adb9b1e` (worktree `W`, clean, screen unlocked; `VB_IOS` = a `bindings/ios` with CTailcat and CVultiNet):

```
cd vulti-blood/harness/agent-tools/suites
bash core.sh $W /tmp/core                     # also builds the debug library the harness links
bash apple.sh $W /tmp/ap-off off              # six typechecks, the harness on a scratch copy
bash apple.sh $W /tmp/ap-on on
bash real.sh $W /tmp/real-off off             # the harness unmodified, net-lab and whole included
bash real.sh $W /tmp/real-on on
```

- The typechecks first: `filled` and `grant` in `AgentRotation.swift` changed from async to plain actor members, which only a compiler proves.
- `--agent` prints fewer checks than on `6505d9a`, as `listing()` is gone. Release build of the Xcode project, once: `VULTI_RUST=NO` is its default.
- The Swift side of the differential harness against the deletion:
  `bash harness/agent-tools/build-runners.sh OUT adb9b1e wrap`, then `threeway OUT 20000 41 both` and `attacks OUT both`.

---

# r2, 2026-12-25, afternoon: the deletion on the fixed `align-agent`

`vulti-wip/align-agent-delete-r2` at `c937ee3` = `align-agent` `044750d` and one commit, the deletion of `adb9b1e` made again on it. Same machine, tools and script as
above. `-delete` and `-delete-r1` were not touched. **No Swift was compiled.**

## Answer

**r2 is good on Linux, but not the last one.** Every suite passes with the counts of `044750d`, except the two known debug checks of `protocol_wipes`. The second review found a HIGH in
`044750d` itself, in code this branch has too, so `align-agent` moves again and this has to be made once more.

## Conflicts

The deletion won every one. Whether the core has the fix was checked by its test, all of which run below.

| Conflict | What the fixes had changed there | Taken | The core's version |
|---|---|---|---|
| `AgentRotationsBefore.kt`, `AgentRotationBefore.swift`: changed / deleted | the old code's half of each fix | deleted | has each, next table |
| `AgentMcpBefore.kt`, `AgentMCPBefore.swift`: changed / deleted | wrong types, "changed meanwhile", new words | deleted | `an_argument_of_another_type_is_refused`, `an_edit_over_the_users_own_is_refused`; the words are in `tools.json`, `instructions.txt` |
| `AgentRotations.kt`, `locked()` | a lock told to the old code too | `tools.locked()` | always did; `agent_tools_wipe.rs` |
| `AgentRotation.swift`, `locked()` | the same | `tools.locked()` | the same |
| `AgentRotation.swift`, `AgentAllowed` | `asked`, and `CodingKeys` to leave it out of what is kept | both gone, with `mayFill`: only the old code read them. The keys left are the same five, so what a Mac keeps reads as before | counts its own questions: `the_user_is_not_asked_without_end` |

What the fixes changed in the wrappers themselves stays: an edit is saved only over what it was made from (`ChangedException`, `ChangedMeanwhile`), a question is one of its own, and
the app's sheets.

| Fix that touched the old code | Core's test |
|---|---|
| `d8f5ec8` a new password only for its login | `a_new_password_is_kept_only_for_the_login_it_was_made_for` |
| `ef21978` a move is remembered | `a_move_made_under_the_access_sheet_is_not_forgotten` and two more |
| `c4b9ef0`, `bc0c4d1` out of reach before it is dropped | `a_page_gets_no_new_password_that_is_being_dropped` |
| `c00439e` weak | `weak_does_not_answer_guesses_at_the_password` |
| `5bd88c5` the user's own edit | `an_edit_over_the_users_own_is_refused` |
| `19921bb` a lock lets go (old code only) | the core did before; `agent_tools_wipe.rs` |
| `f5d5ba6` wrong types | `an_argument_of_another_type_is_refused` |
| `23d173c` moved by half | `a_secret_moved_by_half_is_said_to_be` |
| `9dc08b8` sign-in checks | `a_sign_in_check_that_is_over_holds_nothing` |
| `1117c0d` a page's question (old code only) | the core did before; **no Rust test of its own**, the desktop's `aPagesQuestionDoesNotEndARotationJustBegun` runs against it |
| `bb083b3` not without end | `the_user_is_not_asked_without_end` |
| `c7ab0fe`, `c21eef6` decision 12 | `only_the_user_discards_what_a_page_may_have_had`, `a_tool_moves_a_login_only_once_the_user_says_so` |

## Tests that drove the old code

Git merged these without a conflict, and they would not have compiled.

- `AgentTest.swift`, `lockLetsGo` and `checksOver` made an `AgentRotationsBefore` and looked at the passwords it held. Rewritten through the tools, for what an agent can see: a rotation
  open at a lock is gone after the unlock, and its save dropped; of three sign-in checks the first is gone, the second aborted, the third armed. That no password is held
  is tested in Rust. **Written, not compiled.**
- `AgentRotationTest.kt`, `aLockLetsGoOfTheRotationsPasswords` and `aSignInCheckThatIsOverHoldsNothing` asked `RustCore.agent` whether to find passwords on the Kotlin side. They now want none
  at any time. That is weaker than it reads: with the old code gone nothing shows that the search would find one.
- All the other tests the fixes added go through the wrapper and stay as they are.

Left on purpose: `asRead` on four calls of the engine's `VaultSession.kt`. Only the old agent code used it; `AgentRotationTest` still tests it. It can go in a commit of its own.

`delete-check.sh`: 14 files, +37 -2,924; nothing in `crates/`, `bindings/`, the engine or its test; no old name left; the Xcode project whole (28 lines out, none in; the `TEMP_` ids renamed).

## Suites

One at a time, nothing beside them.

| Suite | r2, `c937ee3` | `044750d` (`agent-fixes.md`) | r1, `adb9b1e` |
|---|---|---|---|
| fmt; clippy | exit 0; exit 0 | the same | the same |
| Rust workspace, dev | 804 passed, 2 failed, 15 ignored | 804, 2, 15 | 776, 2, 15 |
| Rust workspace, release | 813 passed, 0 failed, 8 ignored | 813, 0, 8 | 785, 0, 8 |
| Convergence | 1 passed, 59.75 s | 1 passed | 1 passed |
| Native | exit 0 | exit 0 | exit 0 |
| Kotlin bindings, compared | exit 0, same hash | not made again | same hash |
| Desktop, on / off | 446 / 446, 0 failed, 0 skipped | 446 / 446 | 429 / 429 |
| Android, on / off | 39 / 39, 0 failed | 39 / 39 | 39 / 39 |
| Engine, on and off | 1494 / 107 / 112 each, 0 failed | the same | the same |

- The two that fail are `the_allocator_sees_a_secret_that_is_freed_and_one_that_is_wiped` and `a_handshake_held_on_the_heap_is_wiped_when_dropped`, as before.
- "On" and "off" mean what they did for r1: for the agent tools they are the same code. Android used the ONNX stand-in; no tailcat or iroh check was run.
- The engine test passed at the first try on the quiet machine, so r1's one failure was most likely load.

## Kotlin differential

Core at `c21eef6`, as pinned: the same as `044750d` but for tests. 20,000 sessions each, Kotlin side only.

| Runner | Seed | Ops | Not decided | Fills | Rule broken | 23 attacks |
|---|---|---|---|---|---|---|
| the wrapper at `044750d` | 61 | 788,678 | 0 | 13,026 | 0 | 0 worked |
| the wrapper at `c937ee3` | 61 | 788,678 | 0 | 13,026 | 0 | 0 worked |
| the same | 71 | 789,516 | 0 | 13,047 | 0 | 0 worked |
| the old Kotlin at `044750d` | 62 | 787,021 | 0 | 12,941 | 0 | 0 worked |

- Seed 61 gives the same before and after the deletion; 61 and 62 give the numbers of `agent-fixes.md`.
- Fuzz, seed 72: "2000040 messages: 130361 done, 990622 refused, 414591 no JSON, 167715 with no reply; no panic, no password in a reply". Model: 20,000 states, holds.
- The second review's attack is not among the 23, so these numbers say nothing about it.

## For r3

As in "To do this again on a new tip", with `c937ee3` in place of `adb9b1e`: its tests are mended already.

1. `git cherry-pick c937ee3` on the new tip; `git rm` the four `Before` files; in the wrappers take the side without `before`.
2. For each new fix to the old code, name the core's test, as in the table above.
3. `delete-check.sh` before anything else: tests that name the deleted classes merge without a conflict.
4. If the core changed, move `rev` in `harness/agent-tools/Cargo.toml`.

One at a time all of it took 2 hours 40 minutes: engine 18 minutes a time, desktop 23 to 25, release about 40.

## Needs a Mac

The list above, on `c937ee3`, and first of all the typechecks. In `--agent`, look at `lockLetsGo` and `checksOver`: they are new and have never been compiled. `scripts/build-bindings.sh`
needs macOS as well: here the Kotlin bindings were only made in a temporary folder and compared, by `suite.sh`'s `bindings`.

---

# r3, 2026-12-25, evening: on `align-agent` `3f9efa1`

`vulti-wip/align-agent-delete-r3` at `8b53620` = `3f9efa1` and one commit, `c937ee3` made again on it. **No Swift was compiled.**

## Answer

**A rehearsal, stopped on purpose.** `3f9efa1` is not the last tip: more commits and a fix for the defect below are coming. `8b53620` stays as it is, and r4 is made from it.

## A defect in `3f9efa1`, not from the deletion

`Allowed::since` in the core finds the history as it was at the access by `replaced_at`, in whole seconds. When the last change before the access and the first after it are of one second, and the
older entry has left the history since, it counts one too few: one more change of the agent's is allowed, and **the password the login had at the access is pushed out**.

- Shown on `3f9efa1`: `agent-history-tie/failing-test.patch`, 1 failed, 73 passed. The old Kotlin and Swift remember the same second (read, not run).
- It needs the tie and about nine changes by the user in one access, so it is hard to reach. I would call it low.
- `anAgentPushesNoPasswordOutOfTheHistory` on the desktop makes its changes without waiting, and **fails now and then**. It did at my first run, at line 761, "so many passwords" not said; that fits the tie.
- Not fixed here: it belongs on `align-agent`. Seconds cannot tell the two apart; the core would have to remember the password too, or refuse one change sooner.

## Conflicts

As for r2, the deletion won each.

| Conflict | Taken | The core's version |
|---|---|---|
| the four `Before` files | deleted | next table |
| `AgentRotation.swift`, `AgentAllowed`: `changed` and `replaced` came to `asked` | all gone, the kept keys are the same five | counts its own: `an_agent_changes_a_password_three_times_in_an_access`, `the_users_own_changes_do_not_help_push_one_out` |

| Fix that touched the old code | Core's test |
|---|---|
| `002cf40` an edit's new password is the user's to discard | `only_the_user_discards_what_a_page_may_have_had` |
| `750cfd6` only a browser says what was filled | `a_report_is_of_a_fill`; the check in `BrowserBridge` stays, in both apps |
| `71d694d` the history | `an_agent_pushes_no_password_out_of_the_history` and two more, but for the defect above |
| `bcc570e` a fill while armed again (old Kotlin only) | the core did before; the desktop's `aFillWhileArmedAgainIsNotForgotten` |

`f2cab2b` is in the app's screens and stays.

**A test that merged without a conflict and would not have compiled:** `aFillWhileArmedAgainIsNotForgotten` took `ARM_MS` from the old class and waited for its method names on the stack, so against the core its page
would never have come in between. It now comes at the core's second step, after it asked for the vault and before it answers, and must have come. It passes.

`delete-check.sh`: 14 files, +42 -3,019; the rest as for r2.

## Suites

Run: fmt exit 0, clippy exit 0, and `AgentRotationTest` with the switch on: 35 passed, 1 failed (the defect above). **Everything else was not run**; the Rust tests were stopped part way.

## Kotlin differential

Not run.

## For r4

```
git -C $V worktree add -b align-agent-delete-r4 $W <new align-agent tip>
git -C $W cherry-pick 8b53620            # git rm the four Before files; in AgentAllowed keep the five stored fields only
bash $J/delete-check.sh $V <tip> align-agent-delete-r4       # tests that name the old classes merge without a conflict: it finds them
VULTI_CLONE=$V bash $J/delete-suites.sh OUT $W <tip> align-agent-delete-r4 SEED 1
VULTI_CLONE=$V bash $J/delete-suites.sh OUT $W <tip> align-agent-delete-r4 SEED 2
```

What r3 taught:

- Run `AgentRotationTest` alone before the queue: 4 minutes, and it found both what the deletion had to mend and the defect.
- A test can compile and still say nothing: look for ones that watch the old code from inside (stack names, `heldTexts`, `RustCore.agent`).
- Ask for the tip again just before the queue starts.
- Expect the defect's fix to touch `Allowed` in the core and `AgentAllowed` in both old copies. If it adds a field there, it goes with the others.

The harness's `rev` in `harness/agent-tools/Cargo.toml` must be the core of the tip.

## Needs a Mac

The same list, on `8b53620`.

---

# r4, 2026-12-26: on `align-agent` `6d59c64`

`vulti-wip/align-agent-delete-r4` at `dd5e5c6` = `6d59c64` and one commit, `8b53620` made again on it. **No Swift was compiled.**

## Answer

**The deletion is complete, is only a deletion, and holds on `6d59c64`: every Linux suite passes but for the two known debug-only failures, and the app's Kotlin gives the same numbers before and after it.**

- The Swift side has never been compiled. "Needs a Mac" comes before any merge.
- **For the owner:** there is no old path for the agent tools on this branch. Merging it turns the core's agent tools on in release builds, whatever the switch says.
- What `agent-review-3.md` still has open on `6d59c64` (A to E) is open here too. If its cures move the tip, this has to be made again.

## Conflicts

The deletion won each, but for one where neither side of r3 fitted.

| Conflict | Taken | Why |
|---|---|---|
| the four `Before` files | deleted | next table |
| `AgentRotation.swift`, `AgentAllowed` | **the whole struct is gone** | with `6d59c64` nothing of an access is kept, so the wrapper has no use for it; only the old code had |
| `AgentRotation.swift`, end of `init` | `6d59c64`'s: what an earlier version kept is deleted | the deletion's side would have **brought back** the access kept over a relaunch, which `6d59c64` took out on purpose |

| Fix that touched the old code | Core's test |
|---|---|
| `3f8c620`, `b650f1a` the history, over accesses and by its passwords | `several_accesses_push_nothing_of_the_users_out`, `two_changes_in_one_second_do_not_push_one_out`, `a_merge_does_not_make_the_count_wrong`, `every_mix_of_changes_keeps_what_there_was_since_the_access` |
| `cc201f3` back to a site the user left | `a_tool_asks_before_it_goes_back_where_the_user_left` and two more |
| `70b5772` a name an agent gave | `a_name_an_agent_gave_is_not_the_users_later`, `a_name_cut_by_a_tool_is_not_the_users_later` |
| `76ee0cf` not renamed while a password waits | `a_login_whose_new_password_waits_is_not_renamed`, `a_login_whose_new_password_comes_to_wait_is_not_moved` |
| `7326ded` no edit is the agent's to discard | `only_the_user_discards_what_a_page_may_have_had`, changed with it |
| `b37f933` not another's site and username | `a_login_is_not_made_like_another` |
| `6d59c64` the access ends with the app | `an_access_ends_with_the_app`, in `vulti-ffi` |

`954da99` is in `BrowserBridge` of both apps and stays. The defect found at r3 is fixed by `b650f1a`: `anAgentPushesNoPasswordOutOfTheHistory` passes.

**A test that merged without a conflict and would not have compiled:** `anAgentOnEachOfTwoDevices` had the core on one device and the old code on the other. It has the core on both now, which is what two updated
devices have. The mixed pair, a device with a released app beside an updated one, is tested only on `align-agent`.

`delete-check.sh`: 14 files, +57 -3,268; nothing in the core, bindings, engine or its test; no old name left; the Xcode project whole.

## Suites

03:17 to 05:46 UTC, one suite at a time, on `dd5e5c6`.

| Suite | Result |
|---|---|
| `AgentRotationTest`, Rust on, alone first | 45 passed, 0 failed |
| fmt; clippy | exit 0; exit 0 |
| Rust, dev | **834 passed, 2 failed, 15 ignored**; the two are the known `protocol_wipes` failures of debug builds (`reports/hardening/handshake-wipe`), as on r1 and r2 |
| convergence; native build | exit 0; exit 0 |
| engine, Rust on | `all 1494 checks passed`, `all 107 checks passed`, `all 112 checks passed` |
| engine, Rust off | `all 1494 checks passed`, `all 107 checks passed`, `all 112 checks passed` |
| desktop, Rust on / off | 464 passed, 0 failed, 0 skipped / the same |
| Android, Rust on / off, with the ONNX stand-in | 39 passed, 0 failed, 0 skipped / the same |
| Rust, release | 843 passed, 0 failed, 8 ignored |
| Kotlin bindings, made in a temporary folder | the same as the committed: `4a968ce2...` |

Not run: tailcat, iroh, anything Apple.

## Kotlin differential

Harness and core pinned at `6d59c64` (`aea15660`), 20,000 sessions each, Kotlin side only.

| Runner | Seed | Ops | Not decided | Fills | Rule broken | 29 attacks |
|---|---|---|---|---|---|---|
| the wrapper at `6d59c64` | 101 | 991,957 | 0 | 15,497 | 0 | 0 worked |
| the wrapper at `dd5e5c6` | 101 | 991,957 | 0 | 15,497 | 0 | 0 worked |
| the same | 111 | 984,351 | 0 | 15,420 | 0 | |
| the old Kotlin at `6d59c64` | 102 | 984,014 | 0 | 14,949 | 0 | 0 worked |

- Seed 101's output is the same before and after the deletion. The old Kotlin has two kinds of difference, both decided before: 119 dots at the end of a typed address, 3,486 "one change, not two in a second".
- Fuzz, seed 112: "2000040 messages: 131498 done, 989610 refused, 415423 no JSON, 167111 with no reply; no panic, no password in a reply". Model: 20,000 states, "in all of them Vulti has the site's password".
- The attacks of `agent-review-3.md` A to E are not among the 29, so these numbers say nothing about them.

**The first run of this part did not count and is not above.** Since `279ae5d3` the root `Cargo.lock` does not fit the manifests (`cargo metadata --locked` passes on its parent, fails on it and still at `9d95b0ca`), so `cargo build --locked` was refused:

```
error: cannot update the lock file /home/user/vulti-blood/Cargo.lock because --locked was passed to prevent this
```

`delete-suites.sh` went on with the binary of an older core (23 attacks, "stopped at a difference: [10256]"). It stops there now. The numbers above are from a worktree at `aea15660`, the last commit with a
lock that fits and with the same `harness/agent-tools`. I did not change the lock: it is every harness's.

## Again on another tip

As under "For r4", with `dd5e5c6` in place of `8b53620`.

## Needs a Mac

The same list, on `dd5e5c6`.
