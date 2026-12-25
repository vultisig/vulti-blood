# Agent tools: what the review found, fixed

2026-12-25, Linux x86-64 cloud session. Branch `vulti-wip/align-agent`, from `6505d9a`, fast-forward. Findings are numbered as in
`agent-review.md`. "Core" is Rust (switch on), "Kotlin" the old code (switch off), "Swift" the old code and, where named, the wrapper and the app.

**Nothing in Swift was compiled or run**, on any row. Each such commit says so.

INTERIM: rows marked "running" are written and committed, and have not all been seen to pass.

## Findings

Before: the commit's tests on its parent's code. After: all agent tests at that commit. "on"/"off" is `AgentRotationTest` on the real desktop
model and engine, `-Pvulti.rust=on` and `off`.

| Finding | Commit | Before | After |
|---|---|---|---|
| 1 | `d8f5ec8` | core 2 failed; on, off failed | core 32, on 13, off 13 passed |
| 2 a, b, c | `ef21978` | core 3 failed; on, off failed | 35, 14, 14 passed |
| 3 | `c4b9ef0` | on passed, off failed | 35, 15, 15 passed |
| 3, at an abort or a new start | `bc0c4d1` | core 1 failed; on, off failed | 36, 15, 15 passed |
| 4 | `c00439e` | core 1 failed; on, off failed | 37, 16, 16 passed |
| test gaps | `5fef517` | tests only | 45, 20, 20 passed |
| 5 | `5bd88c5` | core 1 failed; on, off failed | 46, 21, 21 passed |
| 7 | `19921bb` | on passed, off failed | 46, 22, 22 passed |
| 8 | `01c3801` | core: 12 ms for 4,000 names, 5.5 s for 64,000 | core passed |
| 9: wrong types, by half, checks, the race; 6 | later commits | running | running |

A test that passes before with the switch on is right: 3, 7 and the last race were in the old code only.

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

Running.

Three checks cannot be reached through the app, so nothing can notice them there. They stay as a second guard:
- the access number after an answer: no second access can be given while a question is up (the core's test takes one on by hand);
- `made` cleared at the end of the access: without an access nothing is retired, and the next access clears it;
- remembering a move at a kept Edit: a pending Edit cannot change a login's site in this engine (`EDIT_FIELDS`). The core's test does it by hand.

## Differential, the Kotlin side

Running.

The harness (`harness-agent-tools`) was changed: its vault in memory compares at a save, as the engine now does; and its monitor follows a rotation by its id.
Before, it went by username, and flagged one right fill because the agent had renamed the login after arming. It now also fails when a new password is filled for another login
than the one it was made for (finding 1). Its Swift side was edited and not compiled.

## Suites at the final tip

Running.

## For the owner

**These change what people see. Please say if you want any of them otherwise.**

1. **Three questions, then no more.** After three questions about one login that were closed or refused, the agent is refused for the rest of that access. To say yes after that,
   the user gives access again. Your own slips count too: closing the question three times ends it.
2. **Allow is grey for a second** when the question comes up, on the Mac, Windows and Linux.
3. **The agent is told to call again** when the user, or a sync, changed the login in the same moment. The user sees nothing.
4. **After a restart of the app**, a new password an agent left in Review can be settled by the agent only if the login is as the user knew it. The user can always settle it.
5. **`weak` as an agent sees it**, and in the access sheet, is worked out with the login's name and site as the user had them. The Health screen is as before.

**To decide; nothing was coded for these.**

| | Recommendation |
|---|---|
| (i) An agent may discard its own pending save although a page may have had the password. If the site took it, the user is locked out. | **Only the user may discard one that reached a page.** Refuse `discard` when the rotation had a fill, or when the app no longer knows. The agent leaves it in Review. |
| (ii) `vulti_set_site` moves a login with no question. The user's own Get and AutoFill then follow it. | **Ask in the app at the move.** It would also close 2 at the root and most of 1. The question before the first fill can then go for sites confirmed at the move. |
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

The new checks run in `--agent` (`AgentTest.swift`), one per commit, and each should fail on the commit's parent:

| Commit | Check |
|---|---|
| 1 | `madeForOneLogin` |
| 2 | `movesRemembered` |
| 3, and abort | `droppedNotHanded` (a race: 20 rounds each) |
| 4 | `weakTellsNothing` |
| 5, and "by half" | `theUsersEditStays` (a race: 20 rounds each) |
| 7 | `lockLetsGo` |
| wrong types | `wrongTypes` |
| sign-in checks | `checksOver` |
| the `rotations = [:]` race | `begunStays` |
| 6 | `notAskedWithoutEnd` |

By hand, in the app: two questions in a row, a double click on Allow, the window coming forward under a click, Escape on the sheet (one question answered, not two).
`AppModel.answerAgentSite` and the sheet have no test: the harness does not build the app's screens.

Bindings: the FFI surface did not change, so they were not made again. `scripts/build-bindings.sh` needs macOS.

## Notes

- Commits carry this session's own attribution line, not the one named in the task: they were written by another model than it names.
- Push access used: `vultisig/vulti-blood` only, `vulti-wip/align-agent` (fast-forward) and `main`.

Running.
