# Agent tools: what the review found, fixed

2026-12-25, Linux x86-64 cloud session. Branch `vulti-wip/align-agent`, from `6505d9a`, fast-forward. Findings are numbered as in
`agent-review.md`. "Core" is Rust (switch on), "Kotlin" the old code (switch off), "Swift" the old code and, where named, the wrapper and the app.

**Nothing in Swift was compiled or run**, on any row. Each such commit says so.

## Findings

**Before**: the commit's tests on its parent's code. **After**: all agent tests at that commit. "on" and "off" are `AgentRotationTest` on the
real desktop model and engine, `-Pvulti.rust=on` and `off`. **Swift: written, not run, on every row but 8** (which has no Swift).

| Finding | Commit | Test (core; desktop) | Before | After: core, on, off |
|---|---|---|---|---|
| 1 | `d8f5ec8` | `a_new_password_is_kept_only_for_the_login_it_was_made_for`, `an_agents_save_of_an_unknown_rotation…`; `aNewPasswordIsKeptOnlyForTheLoginItWasMadeFor` | core 2 failed, on and off failed | 32, 13, 13 passed |
| 2 a, b, c | `ef21978` | `a_move_made_under_the_access_sheet…`, `a_move_from_an_address_that_is_no_site…`, `a_move_from_before_a_restart…`; `aMoveIsNotForgottenByALaterAccess` | core 3 failed, on and off failed | 35, 14, 14 passed |
| 3 | `c4b9ef0` | `aPageGetsNoNewPasswordThatIsBeingDropped` | on passed, off failed | 35, 15, 15 passed |
| 3, at an abort or a new start (new) | `bc0c4d1` | `a_page_gets_no_new_password_that_is_being_dropped`; the same | core 1 failed, on and off failed | 36, 15, 15 passed |
| 4 | `c00439e` | `weak_does_not_answer_guesses_at_the_password`; `weakDoesNotAnswerGuessesAtThePassword` | core 1 failed, on and off failed | 37, 16, 16 passed |
| test gaps | `5fef517`, `ec2898d` | see "check taken out" | tests only | 45, 20, 20 passed |
| 5 | `5bd88c5` | `an_edit_over_the_users_own_is_refused`; `anAgentsEditDoesNotUndoTheUsersOwn` | core 1 failed, on and off failed | 46, 21, 21 passed |
| 7 | `19921bb` | `aLockLetsGoOfTheRotationsPasswords` | on passed, off failed | 46, 22, 22 passed |
| 8 | `01c3801` | `a_message_of_many_names_is_read_in_time` | core: 12 ms for 4,000 names, 5.5 s for 64,000 | passed; what a message means has its own test |
| 9, wrong types | `f5d5ba6` | `an_argument_of_another_type_is_refused`; `anArgumentOfAnotherTypeIsRefused` | core 1 failed, on and off failed | 49, 23, 23 passed |
| 9, told "not made" | `23d173c` | `a_secret_moved_by_half_is_said_to_be`; in `anAgentsEditDoesNotUndoTheUsersOwn` | core 1 failed, on and off failed | 50, 23, 23 passed |
| 9, sign-in checks | `9dc08b8` | `a_sign_in_check_that_is_over_holds_nothing` (unit test); `aSignInCheckThatIsOverHoldsNothing` | core: 20 held for 2, on and off failed | 50, 24, 24 passed |
| 9, the `rotations = [:]` race (Kotlin had it too) | `1117c0d` | `aPagesQuestionDoesNotEndARotationJustBegun` | on passed, off failed | 50, 25, 25 passed |
| 6, without end | `bb083b3` | `the_user_is_not_asked_without_end`, `only_questions_the_user_saw_are_counted`; `theUserIsNotAskedWithoutEnd` | core 2 failed, on and off failed | 52, 26, 26 passed |
| 6, by accident | `cd89e15` | `anAnswerIsForOneQuestion`, `AgentNewSiteUiTest` | on and off, both failed | 52, 28 + UI, 28 + UI: off all passed; on 2 of 28 failed at the test's own pairing (note below) |
| decision 12 (i) | `c7ab0fe` | `only_the_user_discards_what_a_page_may_have_had`; `onlyTheUserDiscardsWhatAPageMayHaveHad` | core 1 failed, on and off failed | 55, 28, 28: on all passed; off 1 of 28 failed at the test's own pairing (note below) |
| decision 12 (ii) | `c21eef6` | `a_tool_moves_a_login_only_once_the_user_says_so`, `a_move_is_of_the_login_the_question_showed`; `aToolMovesALoginOnlyOnceTheUserSaysSo` | core 1 failed, on and off failed | 57, 28, 28 passed |
| the Mac's whole run | `b055451` | the harness only | see below | not run |
| test gaps, old Kotlin | `044750d` | in `anAnswerIsForWhatTheQuestionShowed` and `aSaveIsTheAgentsOnlyForTheLoginAsTheUserKnewIt` | tests only | 28, 28 passed |

`8b529be` is `docs/SPEC.md` 6.22 for all but decision 12, whose commits change it themselves. Where only the old code was wrong, "on" passes before.

Note: the three failures in two of the rows were `phone 1 set up`, where the test pairs its three devices before any agent code runs. The machine was at load 8 to 10 then, with
several builds at once, and a link gives up after 5 seconds. All of those tests passed at the next commit on the same machine; the full suites below ran later, at load 4.

### Decision 12, and how it meets findings 1 and 2

- **(i)** The agent may discard only an edit, or a new password that no page got and whose rotation the app still knows. The rest stays in Review. Read to the letter,
  this includes **what the browser saved**, since that was typed into a page. If only an agent's own passwords were meant, it is one condition in each copy.
- **(ii)** `vulti_set_site` asks before it moves a login to a site it did not have. One yes covers the move and the fills there. The first fill still asks about a site the
  login got in another way: the user or a sync moved it, or an alternate was added.
- **With (ii), finding 2 can no longer be reached by a tool** in the app: every move has a yes, and under the access sheet a move is refused, as one question shows at a time.
  Its fix stays, for an access kept over a relaunch whose login has moved, and as a second guard. At the tip its core tests move the login by hand.
- **Finding 1 would need a yes** for "the evil login on bank.example". Its own fix does not depend on that yes, and still holds when the user gives it.

### The Mac's whole run that failed at `AgentTest.swift:261`

**A fault of the test, not of the apps. I am confident of it, from reading; only a Mac can confirm it.** The check wants no pending save in the phone's vault. Two earlier sections
of a whole run leave one each and nothing resolves them: `UnlockTest` (`solo.example`) and `ShareTest` (`share-a.example`, on the owner's devices). Run alone, `--agent` starts with
none. That fits what was seen: every whole run fails, on and off, and every run alone passes. 

**Why only on this branch**, though both sections are on `align-core` too: the check is not. `cc10ce5` ("Agent: a new access ends what the last one had begun for other logins")
added it. At `3f6bfc1` every check of a pending save in `AgentTest.swift` looks for its own record and none counts them, so what was left over did not matter.

- Of the three conditions it should be `leftWaiting`. The other two ask only the test's own agent object, which nothing else shares.
- The apps are right to keep those saves: a new access must not drop what is not its own, so there is nothing to show on the desktop. No fix here changes this check's result.
- `b055451`: the agent tests that count saves start with the vault emptied, in memory. The check now prints all three values.

### What was chosen where there was a choice

- **1: the review's "better still", with its simple fix under it.** The app remembers which login each new password was made for, for as long as it
  runs: over a lock, the end of the access and a new one. A save it knows is that login's and no other's, whatever either looks like now. One it does not
  know (the app was started again, or another device's agent made it) is judged as a browser's: only for a login that is as the user knew it.
  Why both: the simple fix alone also refuses the agent its own save after a login was moved with the user's yes; the link alone says nothing after a restart.
- **2: more than the trial fix.** The trial fix still forgot the move when the agent ended the access before it asked again; tests cover that too.
- **3, found on the way:** `vulti_abort_rotation`, and a start in place of an earlier rotation, had the same hole **in the core as well**, which the
  review calls right. Own commit.
- **5:** the vault compares the whole login, not `updated_at` alone, so two edits in one second count. No stored or synced format changed, and no FFI:
  the app answers a save with the vault as it is, and the core tells the agent to call again.
- **6:** three questions per login and access, closed or refused, whatever the sites. A question that was not shown (another was up) does not count.
- **8:** names are sorted instead of looked up one by one, so there is no cap and valid input means what it did.
- **9, "told not made":** the agent is told the new entry's id and to retire it before it calls again. Nothing is undone on its own.

## Do the tests notice when a check is taken out?

**Core** (54 of 55 noticed): each check taken out of `agent_tools.rs` in turn, `cargo test -p vulti-core --test agent_tools`, code at `c21eef6`. All of the review's unnoticed ones
are noticed now. The one that is not is the move off an address that is no site, in the list below.

**Kotlin off**: 33 of 36 noticed, `AgentRotationTest`, code at `b055451`. The first run found two reachable ones that were not, both mended in `044750d` and noticed since:
the login moved while a tool's question was up (no test), and a save that another login matches too (the test asked for one of the two, and which the save names first is by
chance, so it noticed only sometimes). Not noticed: a remembered move, the same looked at after the sheet, and the alternates of a moved login (below).

Seven checks (three of them the old Kotlin's) cannot be reached through the app, or only when the timing is just so and then at the cost of one more question. They stay as a second guard:
- the access number after an answer: no second access can be given while a question is up (the core's test takes one on by hand);
- `made` cleared at the end of the access: without an access nothing is retired, and the next access clears it;
- remembering a move at a kept Edit: a pending Edit cannot change a login's site in this engine (`EDIT_FIELDS`). The core's test does it by hand;
- remembering a move off an address that is no site: since decision 12 such a move has the user's yes;
- in the old Kotlin the three not noticed above, all about a remembered move. A tool's move now has the user's yes, and `setSite` then forgets it. One is left over
  only when the access ends in the middle of a move, or when the login goes back to a site it had. At worst it asks the user once more; it never asks less.
  The core's tests notice all three, by moving the login by hand.

## Differential, the Kotlin side

Core at `c21eef6` (the tip differs from it only in tests). 20,000 sessions each.

| Runner | Seed | Ops | Not decided | Fills | Rule broken | 23 attacks |
|---|---|---|---|---|---|---|
| the wrapper, switch on | 61 | 788,678 | 0 | 13,026 | 0 | 0 worked |
| the old Kotlin, switch off | 62 | 787,021 | 0 | 12,941 | 0 | 0 worked |

- Decided differences, off: 1,860 "one change, not two in a second", 140 dots at the end of an address, 2 retire. All are in `agent-tools.md`.
- Fuzz, seed 45: "2000040 messages: 130509 done, 991367 refused, 415144 no JSON, 167424 with no reply; no panic, no password in a reply".
- Model: "20000 states (stopped at the most), 440000 acts tried, at most 8 in a row; the site has a new password in 6389; in all of them Vulti has the site's password".
- It found a real difference on the way: the core and the old Kotlin kept different finished sign-in checks (5 of 20,000 sessions). Mended in `9dc08b8` before it was pushed.

The harness (`harness-agent-tools`) was changed: its vault in memory compares at a save, as the engine now does; and its monitor follows a rotation by its id.
Before, it went by username, and flagged one right fill because the agent had renamed the login after arming. It now also fails when a new password is filled for another login
than the one it was made for (finding 1). Its Swift side was edited and not compiled.

## Suites at the final tip

Desktop at the tip, `044750d`, on and off at once in two checkouts. The rest at `b055451`: the tip adds only assertions in `AgentRotationTest.kt` of the desktop. All with `suite.sh`. Android stopped at first on Maven Central's rate limit, before any test; it was run again until it resolved.

| Suite | Result |
|---|---|
| `cargo fmt --all --check` | exit 0 |
| clippy, workspace, all targets, `-D warnings` | exit 0 |
| workspace tests, dev | 804 passed, 2 failed, 15 ignored. The two are the known ones of `protocol_wipes.rs`, not touched |
| workspace tests, `--release` | 813 passed, 0 failed, 8 ignored |
| convergence | 1 passed |
| native | exit 0 |
| desktop, switch off | 446 tests, 0 failed, 0 skipped (exit 0) |
| desktop, switch on | 446 tests, 0 failed, 0 skipped (exit 0) |
| android, switch off | 39 tests, 0 failed, 0 skipped (exit 0) |
| android, switch on | 39 tests, 0 failed, 0 skipped (exit 0) |
| engine, switch off | all exit=0; retireddecoy exit=0; item exit=0 (exit 0); 1494 checks passed, 107 checks passed, 112 checks passed |
| engine, switch on | all exit=0; retireddecoy exit=0; item exit=0 (exit 0); 1494 checks passed, 107 checks passed, 112 checks passed |
| FFI agent tests | in the workspace tests |

## For the owner

**These change what people see. Please say if you want any of them otherwise.**

1. **Three questions, then no more.** After three questions about one login that were closed or refused, the agent is refused for the rest of that access. To say yes after that,
   the user gives access again. Your own slips count too: closing the question three times ends it.
2. **Allow is grey for a second** when the question comes up, on the Mac, Windows and Linux.
3. **The agent is told to call again** when the user, or a sync, changed the login in the same moment. The user sees nothing.
4. **After a restart of the app**, a new password an agent left in Review can be settled by the agent only if the login is as the user knew it. The user can always settle it.
5. **`weak` as an agent sees it**, and in the access sheet, is worked out with the login's name and site as the user had them. The Health screen is as before.

6. **The agent cannot move a login without a yes, nor throw away a password a page may have had** (decision 12). Review may hold a few more saves than before.
7. **The question has new words**, one text for a move and a fill: "Let the agent use this login on a new site?" "The agent wants to use {0} on {1}. Its password would go there, and
   if the login moves there, your own Get and AutoFill go there too. Allow it only if you know that the new site belongs to the same service." The English is the text to judge.
   **The ten translations are machine-made and need a native check.** Nobody has seen it on a screen.

**To decide; nothing was coded for these.**

| | Recommendation |
|---|---|
| Should the agent also be kept from discarding what the browser saved? It is now. | Keep it: the site may have taken it, as with the agent's own. |
| Shared hosts not kept apart (the review's list under 9) | Check which of them really host customers at such names, then add those to `SHARED_HOSTING`. Part of decision 9. |
| The question's username can be the agent's own text, from an earlier access | Remember names over accesses as sites are. Then a name the agent fixed rightly is shown as the old one until the user says yes. |

**Limits that are left**

- The agent can still learn one bit of `weak` for each new access the user approves, by renaming a login before it asks.
- The count of questions is not kept over a relaunch on the Mac: that would change what is kept.
- A password that came into a login on one of its sites may be filled on its other sites, and on one the user said yes to. The review suggests asking for each; the question says "belongs to the same service", so I left it.
- The Edit form writes back all its fields, so one left open over a commit still restores the old password (it goes to the history). The form is not an agent path; it wants its own fix.

## Needs a Mac

`W` is a clean worktree of `vulti-wip/align-agent`, `VB_IOS` a `bindings/ios` with CTailcat and CVultiNet, screen unlocked.

```
cd vulti-blood/harness-agent-tools/suites
bash core.sh $W /tmp/core                          # the library the harness links
VB_IOS=... bash apple.sh $W /tmp/ap-off off        # first: six typechecks, then the harness on a copy
VB_IOS=... bash apple.sh $W /tmp/ap-on on
bash real.sh $W /tmp/real-off off                  # the harness itself
bash real.sh $W /tmp/real-on on
cd ../.. && export VULTI_CLONE=<clone> VB_JNA=<jna-5.17.0.jar>
bash harness-agent-tools/build-runners.sh OUT <tip> wrap && target/release/threeway OUT 20000 61 both && target/release/attacks OUT both
```

**The whole run**, on and off, is what failed before. `real.sh` runs it last, as `whole`; again by itself, with the helpers it built, in `W`:
`harness --helper helper-NativeHost --mcp-helper helper-MCP`. To confirm the cause, take `b055451`'s new message alone to `6505d9a`: it should say at least `1 waiting`.

The new checks run in `--agent` (`AgentTest.swift`), one per commit, and each should fail on the commit's parent. `movesAsked` replaced `movesRemembered` of `ef21978`:

| Commit | Check |
|---|---|
| 1 | `madeForOneLogin` |
| 2, and decision 12 (ii) | `movesAsked` |
| 3, and abort | `droppedNotHanded` (a race: 20 rounds each) |
| 4 | `weakTellsNothing` |
| 5, and "by half" | `theUsersEditStays` (a race: 20 rounds each) |
| 7 | `lockLetsGo` |
| wrong types | `wrongTypes` |
| sign-in checks | `checksOver` |
| the `rotations = [:]` race | `begunStays` |
| 6 | `notAskedWithoutEnd` |
| decision 12 (i) | `onlyTheUserDiscards` |

By hand, in the app: two questions in a row, a double click on Allow, the window coming forward under a click, Escape on the sheet (one question answered, not two).
`AppModel.answerAgentSite` and the sheet have no test: the harness does not build the app's screens.

Bindings: the FFI surface did not change, so they were not made again. `scripts/build-bindings.sh` needs macOS.

## Notes

- Commits carry this session's own attribution line, not the one named in the task: they were written by another model than it names.
- Push access used: `vultisig/vulti-blood` only, `vulti-wip/align-agent` (fast-forward) and `main`.

### Summary

1. Final tip: `vulti-wip/align-agent` at `044750d`, fast-forward from `6505d9a`. Every finding the task named is fixed in the core, the old Kotlin and the old Swift, one commit each.
2. Finding 1: a new password is kept only for the login it was made for. The link outlives a lock and a new access, and the review's simple fix is under it.
3. Found on the way: an abort, or a new start, could hand a page a password that was being dropped, in the core too. Fixed.
4. Both rules of decision 12 are in: only the user discards what a page may have had, and a tool moves a login only with the user's yes.
5. Every fix had a test that failed before and passes after, on the core and on the desktop with the switch on and off where it applies.
6. Taken out in turn, 54 of the core's 55 checks and 33 of the old Kotlin's 36 are noticed; the four left cannot be reached by a tool, or only ask the user once more.
7. The differential harness has 0 undecided differences in 20,000 sessions, on and off, and no broken rule.
8. The Mac's whole run failed through the test, not the apps: a check new on this branch counted saves that other sections had left. Mended; a Mac has to confirm it.
9. No stored or synced format, no FFI surface and no cryptography changed. The question has new words, and its ten translations need a native check.
10. **Nothing in Swift was compiled or run.** The commands are under "Needs a Mac".
