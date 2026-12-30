# Rust-core alignment, step 5: the agent's tools

2026-12-25. Agent: agenttools. Nothing pushed, nothing committed in vulti-blood.

| Branch | Tip | What it is |
|---|---|---|
| `align-agent` | `543859726b7690bd022eb14667fc701b81f146b8` | the core's tools, the apps as wrappers behind the switch, and the old Swift and Kotlin **with the same new rule** |
| `align-agent-delete` | `21f7bc7abdba13269ee457624a111d9e93001baf` | the same, the old code gone |
| `align-agent-wip` | `9cd3328ea42d4743fea49ac9fc1e780f502d58cd` | `align-agent` and one renamed test helper: clippy fails without it |

**Stopped for a hand-off before the last suites ended. Read "State at hand-off" first.**

Base `3f6bfc1` (align-core). Worktrees `/Users/dev/Dev/Vulti/worktrees/align-agent` and `.../align-agent-delete`.

## Answer

- The leak was real, in both apps. A web page that talks the agent into `vulti_set_site` got the login's current password at the next fill. Closed, with the switch on **and off**.
- Five more defects of the same kind found and closed (table below), each with a test that failed before.
- **Two agents connected at once could undo each other's edits, and could lose a new password the site had taken.** In both apps as released. Closed with the switch on and off: see "Two calls at once".
- The tools, the access and the rotations are one state machine in Rust (`crates/vulti-core/src/agent_tools.rs`). It never touches the vault itself: it asks the app to read, save, ask the user or make a password.
- Differential: 0 differences outside the decided ones, in every final run. Before the rule, 20,000 random sessions held more than 4,000 fills on sites the user never allowed; after it, none.

## Map

One access (grant): which logins, until when, and per login its site, username, sites, sites said yes to, sites refused. A lock pauses it; another vault, its end, `vulti_end_session` or the banner's End ends it.

A rotation: `started` → `armed` (2 minutes) → `filled` → `committed` or `aborted`; a sign-in check: `armed` → `filled` → `done`. An open rotation is dropped after 15 minutes, at a lock or at the end of the access, **unless a page may have had its new password**; then it is a pending save the user settles.

| Tool | Reads | Changes | Can put a password in a page |
|---|---|---|---|
| request_access, list_logins, rotation_status, list_pending | logins (no passwords), rotations, pending saves | request_access: the access | no |
| start_rotation | the login | a rotation; the app makes the password | no |
| arm_fill | | arms; **asks about a new site** | yes, at the next page of the login's sites |
| check_signin | the login, its pending save | a check; **asks about a new site** | yes, the current, an earlier or a pending password |
| commit_rotation, abort_rotation | the rotation | the login, or a pending save | no |
| settle_pending | a pending save of an allowed login | keeps or discards it | no |
| set_site, set_username | the login | site and login page, username | not itself: see threat 1 |
| set_label, set_second_factor, note | the login | that field | no |
| move_secret, convert, add_secret, retire | the login, its notes | new entries; retires | no |
| end_session | | ends the access | no |

What no reply holds: a password, current, past, new or pending. Tested over every reply of every random session, the attacks and the fuzz.

## Threat model

The agent is taken to be driven by a hostile page. "Before" is the unmodified apps.

| # | Way | Verdict | Test |
|---|---|---|---|
| 1 | `set_site`, then a sign-in fill, a change form or `check_signin` on the new site; also a lookalike, another customer of a shared host, access asked for again | **Hole, both apps. Closed** by the rule | core `a_password_goes_to_a_new_site_only_once_the_user_says_so` and 10 more; `newSites` (Swift), `AgentRotationTest` (Kotlin); 10 attack scripts |
| 2 | The user gives a new access without some login; its old rotation, or one from before a lock, still fills | **Hole, both. Closed**: a new access ends them | `a_new_access_ends_the_rotations_of_logins_not_in_it`, `a_new_access_after_a_lock_starts_with_no_rotation`; both apps |
| 3 | Rename or move an allowed login to look like another; that login's pending save now matches it and can be kept or thrown away | **Hole, both. Closed**: only for the login the user allowed, as they allowed it | `a_renamed_login_does_not_take_anothers_saves`; both apps |
| 4 | A page has the new password, the extension's report is lost, then abort, a new start or the end: Vulti dropped the only copy | **Hole, both (a lockout, not a leak). Closed**: it goes to Review | `a_fill_with_no_word_of_it_may_have_reached_the_site`, `a_start_does_not_drop_what_the_site_may_have`; both apps |
| 5 | The access ends while `start_rotation` is still working: it left a rotation behind | **Hole, both. Closed** | core `a_start_that_comes_too_late_leaves_nothing`. **No app test of its own** |
| 6 | Two rotations armed on one site: the Mac filled either, by chance | **Defect, Swift. Closed**: the first begun | `AgentTest` |
| 7 | Two questions at once, one answer taken for the other | Closed with the rule | `one_question_at_a_time` |
| 7b | Two agents' calls overlap: an edit answered as done is undone, or the old password comes back over a commit | **Defect, both apps (a lockout, not a leak). Closed** | see "Two calls at once" |
| 8 | An access for logins that were never offered on the sheet | Not reachable from a tool; the core refuses it anyway | `a_login_that_was_not_offered_is_not_picked` |
| 9 | A tool that adds an alternate site | Ruled out: none does. One the user adds during the access is a new site too | `an_alternate_site_added_since_is_a_new_site` |
| 10 | A tool, or a name the agent chose, that answers or bends the question | Ruled out: no tool answers; the question shows the username and site as the user knew them | `the_question_names_the_login_as_the_user_knew_it`, attack script |
| 11 | set_username, labels, second factor | Ruled out: texts only, and the username typed goes only to the login's own sites | read; random sessions |
| 12 | Replies of convert, move_secret, add_secret; error texts | Ruled out: they give lengths of text the agent sent or was shown, never of a password | scan of every reply |
| 13 | A page while locked, after the access, of another site; a login not allowed | Ruled out | attack scripts |
| 14 | Timing | Ruled out by reading: nothing an agent waits for compares a password with its input. Not measured | none |

## The rule, as implemented

SPEC 6.22 ("A new site asks the user"), the same in Rust, Swift and Kotlin.

- For each allowed login the access remembers its sites: its own and its alternates, by the core's shared site rule. It is filled only on those, or on a site the user said yes to.
- `vulti_arm_fill` and `vulti_check_signin` ask in the app, before the first fill, and wait.
- **Yes** holds for that login and site until the access ends or a tool moves the login off the site. **No** is not asked again in this access. **No answer** (closed, lock, another question showing, 5 minutes on Windows and Linux) refuses and tells the agent to ask the user.
- After the answer the access, session, rotation and the login's sites are looked at again.
- A move back to a site it had needs no question.
- Asking for access again does not hide a move that was never confirmed, for as long as the app runs.

Two readings of the task the owner should know:

1. "Single-use" is per login and site, **not per fill**: decisions.md says "before the first fill", and a sign-in often takes several.
2. If the user said yes to a site and later gives a **new access** while the login is still there, that site counts as the login's own and is not asked about again. The access sheet shows it.

Prompt (English; the ten other languages are machine-made and **need a native check**):

> **Let the agent fill this login on a new site?**
> The password of {0} would go to {1}. The login was not on that site when you gave the agent access. Allow it only if you know that the new site belongs to the same service.
> Allow · Decline

{0} is the username and site as the user knew them. To the agent:

- "Nothing is filled yet: this login was on shop.example when the user gave you access, and is on evil.example now. Only the user can allow its password on a new site, in the Vulti app, and they have not. Ask them, then call this again."
- "The user did not allow this login to be filled on evil.example: it was on shop.example when they gave you access. They are not asked again in this access. Tell them, and leave it."

## Two calls at once

Reported by the Blood port (`reports/archive/early/helpers-2-agent-tools.md`), from the core driven by hand and from reading. **Confirmed in the real paths, and worse than reported.**

- *Reachable*: each agent's connection has its own thread (`AgentServer.serve`, `BrowserBridge.acceptOne`), all share one access, and nothing held a call together. The Mac's actor lets the next call in at each `await`. One agent alone cannot do it: its connection is answered one message at a time.
- *Worse*: a label, a note and a second factor may be set **while a rotation is open**. Over a commit, such an edit wrote back the whole login with the old password, after the pending save was gone. The site had the new password and Vulti no longer did.

Measured before the fix, calls sent at the same moment to the apps' own `handleFrame`:

| Path | Edits, rounds with a loss | Commits undone |
|---|---|---|
| Kotlin, switch off (as released) | 20 of 20 | 8 of 15 |
| Swift, switch off (as released) | 20 of 20 | 1 of 15 |
| Core, steps overlapped by hand | lost | lost |

The rounds send seven or nine edits at once, far more than two people's agents would. With two at once the Mac lost none in 40; its gap is narrow, not closed.

Fixed twice over:

1. **The apps take one call at a time** (`AgentRotations.handleFrame`, around both the old and the new code), except while a question waits for the user, so that nobody else is held up. Fills, reports and End do not wait.
2. **The core refuses an edit** when a login has changed since the call read the vault: "The vault was changed meanwhile, so this change was not made. Call this again." With 1 in place an agent does not meet it. It is there for whoever calls the core next.

Tests: core `an_edit_answered_as_done_is_not_undone_by_another`, `an_edit_does_not_undo_a_commit`; Kotlin `twoAgentsAtOnceLoseNothing`; Swift `twoAtOnce`. All failed before. No format and no cryptography touched.

*Still open*: the user's own edit in the app, or one that arrives by sync, in the moment between a tool's read and its save can be undone in the same way. It needs the same instant, not two agents. Closing it means comparing inside the vault's own lock when saving, which is outside this step.

## Decided differences

Where the apps differed. "Core as" names the app followed.

| What | Core as |
|---|---|
| Trailing dots in a typed or stored address | the core's site rule |
| An alternate site that is the new site's own leaves the list | Kotlin |
| move_secret: a wrong type is refused before the access is looked at | Kotlin |
| Lengths in UTF-16 units; strict argument types; nesting at most 32 | Kotlin |
| A code made by move_secret has the host as it is, `www.` too, as issuer | Kotlin |
| Two armed on one site, or two rotations with one pending save: the first begun | Kotlin |
| What `vulti_add_secret` made is not retired by its id, as the tool says | Swift |
| Moving and retiring is one change, not two in a second | Swift |
| Which characters trimming takes off notes; invalid UTF-8 is a parse error | Swift |
| Instructions have the sentence on discarded rotations | Swift |

One thing is as each app had it: which vault this is. The Mac goes by the public key, Windows and Linux by the slot's name.

## Harness

`vulti-blood/harness-agent-tools`: the core against the apps' own files, read from the commits in `APPS_COMMIT` and compiled unmodified, over a made-up vault in memory. It compares the reply, the whole vault, pending saves, the access and what the user was asked. A separate monitor, written from the rule and not from the code, looks for passwords in replies and fills on sites nobody allowed.

| Run | Against | Sessions, ops | Not decided | Fills | Monitor |
|---|---|---|---|---|---|
| base, seed 33 | apps at 3f6bfc1, core at 958e0de | 20,000, 788,527 | 0 | 14,877 | broken more than 4,000 times: the hole |
| rule, seed 31 | old app code with the rule, b657d42 | 20,000, 788,309 | 0 | 12,247 | 0 broken |
| rule, seed 32 | the same | 20,000, 786,781 | 0 | 12,586 | 0 broken |
| wrap, seed 34 | the wrappers, switch on, 34687e3 | 20,000, 788,600 | 0 | 12,500 | 0 broken |
| wrap, seed 41 | **the wrappers at 5438597**, core the same | 20,000, 791,676 | 0 | 12,808 | 0 broken |
| rule, seed 42 | old app code, core at 5438597 | 20,000, 790,524 | 0 | 12,488 | 0 broken |

- Scripted attacks: 23. Before, 18 worked on all three (one of them only says there was no question to answer). After: 0, on the core, both old codes and both wrappers; again at 5438597.
- Fuzz: "2000040 messages: 137116 done, 983437 refused, 415034 no JSON, 167575 with no reply; no panic, no password in a reply". Again at 5438597, seed 43: 2,000,040 messages, the same outcome.
- Model: "700000 states (stopped at the most), 15400000 acts tried, at most 12 in a row; the site has a new password in 925369; in all of them Vulti has the site's password". **The search stopped at its limit, so this covers 12 acts, not every state.** The core before the fixes breaks after 6 acts. Letting the agent discard a pending save breaks it after 7: judgement call 1. Again at 5438597 with 20,000 states: holds. The model takes one call at a time, so it could not see "Two calls at once".

Three corrections to the harness, so that its earlier numbers are not over-read:

- The random sessions first reached only about 180 fills in 20,000. They now take whole rotations through, about 12,000. The older, thin runs also had 0 differences.
- With those, the monitor flagged 8 fills in 2,000 sessions. All were reading 2 above. It now follows each yes by login and drops it when the vault shows the login elsewhere.
- Two rotations begun at the same instant of the made-up clock, where the old Swift picks by a random id, were let run on after they had parted. Such a session now ends there.

## Suites

**No commit has had every suite pass.** `7d46538` came nearest; `5438597` adds the fix for two calls at once, with its own tests passing but the full suites cut short.

| Suite | up to `7d46538` | at `5438597` |
|---|---|---|
| `cargo test --offline --release --workspace` | 787 passed, 0 failed, 8 ignored (at 31eaab3) | 789 passed, 0 failed, 8 ignored |
| clippy `-D warnings`, all targets | clean (at 34687e3) | **fails**: one test helper's name. Clean at `align-agent-wip` |
| fmt; bindings made again and the same | ok | ok |
| Desktop, switch off | 428, 0 failed; a second run 1 failed (the test race under "Not run", fixed in 70dac8e) | **stopped** after 118 tests, all passed; before that all of `AgentRotationTest` |
| Desktop, switch on | 428, 0 failed | **not run in full**; all of `AgentRotationTest` passed |
| Android unit (`-x :vault:checkNativeLibs`) | 39, 0 failed, on and off | 39, 0 failed, off; on not run |
| engine-test all / retireddecoy / item | 1494 / 107 / 112, on and off | not run |
| Six Swift typechecks | 0 errors, off | 0 errors, on and off |
| Apple harness, scratch copy without the file-protection option | all, off; `--agent --list --helpers`, on | `--agent` 206 ok, on and off |
| Apple harness, unmodified, switch off | sites to ssh all passed; `net-lab` and `whole` stopped | sites to join-steps all passed; stopped in `two-device` |
| Apple harness, unmodified, switch on | not run | **not run** |
| i18n, personal, vflows checks | ok | not run (no text changed since) |

With the Mac unlocked the unmodified harness reads its protected files: no failure of that kind.

`align-agent-delete` never had a full run. On its form before the last fix: `AgentRotationTest` and `CoreUnitTest` passed, six typechecks 0 errors, Apple `--agent` (195), `--list`, `--helpers` passed. **At `21f7bc7` nothing has been compiled or run**: its rebase had two conflicts, resolved by hand.

## Lines

Against `3f6bfc1`, added and removed.

| | `align-agent` (5438597) | `align-agent-delete` (21f7bc7) |
|---|---|---|
| Rust | +4,123 | +4,123 |
| Swift | +1,661 -1,124 | +261 -1,126 |
| Kotlin | +1,232 -867 | +147 -868 |
| Tests | +1,951 -42 | +1,944 -66 |
| Bindings (generated) | +7,978 -4,547 | the same |
| Other (docs, i18n, project) | +140 -26 | +110 -26 |

## What people will notice

- **User**: a question when an agent wants to use a login on a site it did not have. Rarely, a pending save in Review that was dropped before. A new access ends work left from the last one for other logins. After updating the Mac app, a running access ends once and the agent asks again (the kept one has no sites).
- **Agent**: arm and check can wait for the user, or be refused with the words above; the status has `needs_confirmation`; the instructions and four tool descriptions say so.

## State at hand-off

**Done and verified** (table under Suites): everything up to `7d46538`, except the unmodified Apple harness with the switch on, and its `net-lab` and `whole`.

**Done, not fully verified**: `70dac8e` (a test's wait; that class passed 6 runs), `6c6d2f9`, `0676170`, `5438597` (two calls at once): their tests failed before and pass after, on all paths, but the full suites were stopped. `9cd3328` on `align-agent-wip`: clippy, fmt and the core's agent tests only. `21f7bc7` on `align-agent-delete`: nothing.

**Not started**: the judgement calls below; the prompt looked at on a screen; native checks of ten languages.

**Next**

1. Take `9cd3328` into `align-agent`, put `align-agent-delete` on top.
2. Run the suites below on both, switch on and off; on a Mac also the unmodified Apple harness, switch on.
3. Ask the owner about the two readings of the rule and judgement calls 1 and 2.

**How to run.** `W` is the worktree; jna-5.17.0.jar must be in `$W/bindings/kotlin-smoke/lib/`.

```
cd vulti-blood/harness-agent-tools/suites
VB_OUT=/tmp/logs bash core.sh   $W /tmp/logs            # workspace, clippy, fmt, the debug library the apps link
VB_OUT=/tmp/logs bash gradle.sh c $W off                # and on: Android, desktop (10 minutes each)
MODES="on off"   bash apps.sh   $W /tmp/logs            # engine-test, and Gradle again
VB_IOS=<bindings/ios with CTailcat and CVultiNet> bash apple.sh $W /tmp/ap off   # Mac: typechecks, harness on a copy
bash real.sh $W /tmp/real on                            # Mac: the harness itself; wants a clean, unlocked Mac
```

The differential harness needs `swiftc` for its Swift side; elsewhere give `kotlin` in place of `both` to `threeway` and leave the Swift part of `build-runners.sh` out.

```
cd vulti-blood && cargo build --offline --release -p vb-agent-tools
export VULTI_CLONE=<vulti clone> VB_JNA=<jna-5.17.0.jar>
bash harness-agent-tools/build-runners.sh OUT <commit> base|rule|wrap     # commits: APPS_COMMIT
target/release/threeway OUT 20000 SEED both ; target/release/attacks OUT ; target/release/fuzz 2000000 SEED ; STATES=20000 target/release/model
```

**Traps**

- `Cargo.toml` pins the core by `file:///Users/dev/Dev/Vulti/vulti`. Elsewhere: `git config --global url.<your clone>.insteadOf file:///Users/dev/Dev/Vulti/vulti`, and one build without `--offline` for that commit.
- `base` runners need a core at 958e0de and `--features base`: a copy of the crate with that `rev`.
- Gradle does not see a new native library: use `--rerun` (`gradle.sh` does), and build the library first.
- The off switch in Kotlin is read at run time from `vulti.rust`; Swift's is the flag `VULTI_RUST`.
- `project.pbxproj` comes from xcodegen in a folder named `align-sites`, or its group name changes.
- `real.sh` refuses a worktree that is not clean; do not make bindings beside it.
- Never use the real `vulti` tools or app to try any of this.

## Judgement calls, not changed

1. The agent may discard its own pending save (`vulti_settle_pending`) though a page may have had the password. If the site took it, the user is locked out. **I recommend that only the user can discard one that reached a page.**
2. `vulti_set_site` itself still needs no yes. After it, the user's own Get and AutoFill follow the login to the new site. **I recommend asking at the move too.**
3. An agent may keep a browser save for an allowed login, whoever chose its password.
4. `weak`, `reused` and `old` tell the agent a little: an agent that can save a password it knows learns whether another login has it.
5. Notes are shown to the agent, and may hold secrets or planted instructions.
6. The status names hosts of other pages that asked (3 at the most).
7. The reason on the access sheet is the agent's own text.
8. `http://` pages of a site are filled as `https://` ones are.
9. A sign-in check armed before its login was retired or deleted still fills.
10. Any helper the app accepts can report a fill.
11. A move that was never confirmed is forgotten when the app restarts and a new access is given then; the sheet shows the new site.

No password rule was changed: generation stays in the apps, word for word, and is handed to the core. Agents can still ask for words, three at the least.

## For the remote `vulti-agent`

Usable as it is: the JSON-RPC layer (parse limits, ids byte for byte, truthful replies), the notes and secret rules, the step design (the program supplies vault and user), the wiping, the harness. Not usable: its 13 tools are others, and `vulti_get` **does** return passwords the owner shared, so "no reply holds a password" is not its rule. Still needed first: joining, sync and storage in Rust.

## Not run, not known

- The real apps, browser and extension with these branches; the prompt has not been looked at on a screen.
- Hole 5 in the apps by a test of their own.
- `RemoteAgentTest.ownerSharesAgentGetsAddsEdits` failed once in a full run (switch off). Cause found: it asked for the count of undelivered saves before the agent had heard that its last one was taken. With that answer 600 ms late it failed 3 of 3. The test now waits (70dac8e); it was in the base.
- **A question for whoever owns sync**: with that answer held back 600 ms or 3 s, the agent's *next* save did not reach the owner within the test's wait (all 6 runs with the corrected test). Holding the thread may itself be the cause. Not looked into.
- Timing was read, not measured.

## Commits

| Commit on align-agent | |
|---|---|
| `958e0de3bbbb90e06ea985fb29d8c74ec6c1ed2c` | Agent tools: the rotation and the MCP layer in the core, one implementation |
| `463164daefc9f4c7d070ce63db489b8b40e52937` | Agent tools: a password goes to a new site only once the user says so |
| `6f228d8e33f5ab9b828757a7428d8a33fd892329` | Agent tools: a new access ends what the last one had begun for other logins |
| `7ef5112ab050e9f0144b4f233bda5d27c849f843` | Agent tools: a pending save is settled only for the login the user allowed |
| `06e991e9c22b92c6dbf7e7625f9009fabdf42873` | Agent tools: a new password handed to a page is not dropped without word of it |
| `29bb0da76994b022a48eae318a231dff45c9b474` | Agent tools: a start whose access ended meanwhile begins nothing |
| `c3d999f8132c0367f70b58f21a32af66c85761cf` | Agent tools: the access is for logins that were offered, whatever is answered |
| `56d6c4e51cd6626c910f86c75c86a8058449a3a8` | Agent: a login's password goes to a new site only once the user allows it |
| `cc10ce5cd0c480ed403c8135dd000e3a3e58b204` | Agent: a new access ends what the last one had begun for other logins |
| `12e189b23c4f31bc563e1ba9a233be05702365a0` | Agent: a pending save is settled only for the login the user allowed |
| `22444772aa01ffe923a0150bf8e0efc3f2f37c26` | Agent: a new password handed to a page is not dropped without word of it |
| `9561503552f002a0ce7835449e144075bc97c31e` | Agent: a start whose access ended meanwhile begins nothing |
| `b657d426fb044b357161b4e376259703d38f349b` | Agent on the Mac: of two armed on one site the first begun is filled |
| `aef602d7b889e188d1ff5196bef00b2e08d81919` | Agent tools: the listing of a big vault, tested |
| `370ec907a5c89de8e0e40339941763ef65e1a2f9` | Agent tools: the core's, for the apps to call |
| `4aa266d04e8319f03ab97c20587e2ef7400b634a` | Agent tools on Windows and Linux: the core's, with -Pvulti.rust=on |
| `31eaab3fa308dee3b15c141be3182e91b2873dfd` | Agent tools on the Mac: the core's, with VULTI_RUST |
| `34687e3a2b5c777d799edb1b97b28f5fc2672fac` | Agent tools: the listing test as clippy wants it |
| `7d46538ee99fa29fcdc6bcecfb554a5e45919ce7` | SPEC: a site the user allowed is the login's at the next access |
| `70dac8e87d7df424ca3779dc1e6a1886bd3f3ca8` | Remote agent test: the note has left the agent before the count is asked |
| `6c6d2f9a030468ae668c3691a0d663445d874752` | Agent tools: an edit made from what is no longer so is refused |
| `067617082f501b79e43b77962a17401ac02f0844` | Agent tools: a comment above the field it is about |
| `543859726b7690bd022eb14667fc701b81f146b8` | Agents: one call at a time, so that one does not undo another's edit |

`align-agent-wip`: `9cd3328ea42d4743fea49ac9fc1e780f502d58cd`. `align-agent-delete`: `21f7bc7abdba13269ee457624a111d9e93001baf`, one commit on 5438597.
