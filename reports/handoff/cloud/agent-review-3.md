**Verdict on `00e9cef`, `vulti-wip/align-agent-round3` (2026-12-26): fit to merge privately. In the core and the Kotlin I know of nothing left that should stop a release; what does is that no Swift of this branch has been compiled or run, and that the owner has points to decide. No HIGH.**

# Part four, 2026-12-26: a short delta, `238cb8f..00e9cef`

Reviewed commit: `00e9cef`, still the tip when I finished. Linux, **Swift read, not run**. Parts one to three are below, unchanged.

## G and I

| | At `00e9cef`, on and off |
|---|---|
| G, a tool's rename with two keys waiting | **Closed:** refused, both keys stay |
| G, the user's rename | **Closed:** refused with a message, both stay |
| I, two logins alike | **Closed as asked:** neither is renamed while a password waits for one. See J |

## The cure for G, attacked

- **An Edit without a key that renames, kept while two keys wait:** refused to the agent and to the user. Both keys stay.
- **`vulti_retire` with two keys waiting:** both stay. **Delete** goes through and takes both keys along, as SPEC says now.
- **Can the user be wedged? No.** An agent cannot make an Edit with a key, so it cannot start this block. It ends when the user settles the keys: one discarded, one kept, and then the waiting rename went through too (run).
- By reading: an Edit from a released version can name its site in the old way (`okta.com` for `acme.okta.com`). It is then taken for a move and held up by any other key that waits. Discarding the other one ends it.

## What is left

### J. LOW. Of two logins alike, "The site took it" can be the wrong one
Review's button gives the password to the first login that matches, not to the one it was made for: wrong in 3 of 4 tries with the switch off, 2 of 4 on. Nothing is lost, as the other login's own password goes to its history. But the login the site changed keeps its old one, and the user can no longer rename one of the two to tell them apart first. The app knows the right login for as long as it runs (`made_for`). `rev3fTwoAlikeAndTheButton`.

### K. LOW. Two keys that come after a rename still become one
The same loss as G, without any tool. The newer key stays, the older one is nowhere:
- the user renames the login while locked, and then saves two keys under the new name (`rev3fTwoCodesAfterALockedRename`, run, on and off);
- two keys saved on a device that has not heard of a rename (`r3f_two_codes_that_come_after_a_rename`, engine).

The newer key is usually the right one, so this is rare. Like H, only the engine can close it: `accepted_together` would keep the other key in Review.

H, the endless sheet (7), the three tries at a username (A) and the history are as in part three.

## Nothing reopened

All my tests that held at `238cb8f` hold here: the relay, the rename, move and discard tests, the other-login test, alternate sites, the wedge, the 4,000 sessions for fills, and the lock under a call.

## What was run

| | Result |
|---|---|
| core `agent_tools` with mine | 105 passed, 4 failed: the same four as in part three |
| engine, `agent_review_3.rs` | 4 failed: C (2) and H as before, and K |
| desktop, three agent classes, on | 106 tests: the branch's 77 pass; of my 29, 2 failed: J, K |
| the same, off | the same two of mine, and **one of the branch's, once**: below |
| checks taken out, core | 3 of 3 noticed, with the one that was not in part three |

**The one failure:** `anAgentsEditDoesNotUndoTheUsersOwn`, switch off: "vulti_move_secret ==> expected: \<true\> but was: \<false\>", at its last step, where a sync arrives in the middle of a tool. It ran beside other builds. I repeated it 15 times alone and 15 times under load: 0 failures. My reading is that another update of the vault set off the test's own trigger too early, so the tool read the login after the sync and was right to go on. I have not proved that. This delta changes nothing on that path. The test should be made to wait for its own event.

**Not run:** any Swift; a real browser; Windows; Android's screens; the full suites; clippy; the harness.

Patches: `core-00e9cef.patch`, `desktop-00e9cef.patch`.

---

**Verdict on `238cb8f`, `vulti-wip/align-agent-round3` (2026-12-26): fit to merge privately. Not fit to ship yet: one cure has a way round it (G, medium), and none of the Swift has been compiled. No HIGH.**

# Part three, 2026-12-26: round three, `6d59c64..238cb8f`

Reviewed commit: `238cb8f`, still the tip when I finished. Linux, **all Swift read, not run**. Parts one and two are below, unchanged.

## Findings A to F, attacked again (desktop on and off, the same on both)

| | At `238cb8f` |
|---|---|
| A, other logins told of | **Closed for sites:** 200 tried under the access sheet, 0 told, 0 questions. A yes to a taken site is refused with no reason and counted, at most 3 times. **What is left:** three tries at a username on the login's own site, for each login and access, as SPEC says |
| B, alternate sites | **Closed:** every one is asked about in each access, and the sheet lists them. 4,000 random sessions with sites added and moved by a sync, armed rotations, locks and new accesses: no fill on another site without a yes |
| C, the user's rename or move | **Closed on a device that has the save.** Open on one that has not synced yet: H |
| D, two 2FA keys | Closed for keeping them. **A rename gets round it: G** |
| E, a lock under a call | Closed (the branch's tests; noticed when taken out). The app locks the tools once more after the vault is gone |
| F, the user's own password after a lock; a site left earlier | Closed |

## New findings

### G. MEDIUM. With two 2FA keys waiting, a tool's rename drops one of them
**Where:** core `none_waits`, Kotlin off `noneWaits`, Swift off the same (read): they look only for an agent's *password*. The engine's part is `accepted_together` in `sync.rs`.

1. Two setup keys saved while locked wait as two Edits. Keeping one is refused now: "only the user may choose".
2. The agent calls `vulti_set_username`. It goes through, with no question.
3. The Edits then have no login. The engine makes one new login of both, **with the newer key only. The older one is nowhere.** Review is empty, and the user was asked nothing.

- If the site has the older one (the second setup was not finished), the user is locked out.
- With one key waiting nothing is lost, but the same thing happens without Review: a second login appears, with the key and the old password.
- The user's own rename does the same. **In `release-26.8` too** (run, both).

**Reproduce:** `rev3eAToolsRenameWithTwoCodes`, `rev3eTheUsersRenameWithTwoCodes`.
**Direction:** let an Edit that waits hold the site and username as an agent's password does, for the tools and in `keepsAgentSaves`.

### H. LOW-MEDIUM. The block on a rename does not reach a device that has not synced
The phone has not seen the save yet; the user renames there; after the next sync the save is dropped on every device. SPEC names only older versions. This happens with two devices that both have the new version.
**Reproduce:** `r3e_a_rename_on_a_device_that_has_not_synced` (engine). **Direction:** only the engine can close it: keep an agent's save that has no login in Review. Until all devices have that, an older one still drops it. At the least, SPEC should say it.

### I. LOW, together
- **Deleting a login drops the agent's password that waits for it, without a word.** Delete itself goes through, as it should. A line in the question would do.
- **Two logins alike:** a password made for the first waits; the user renames the first, which is let through; Review then offers it for the second (`rev3eTwoAlike`). The old one stays in the history.

## Can an agent wedge the user with the new block?

**It can be a nuisance, not a wedge.** Run, on and off:

- A rotation that no page has seen blocks the rename too. An agent that begins a new one each time the user discards the last held it off 10 times of 10.
- **What ends it:** Discard in Review with the agent quiet; or End, after which the rename goes through at once. If a page had the password, End leaves it in Review and the block stays until the user settles it there. Both buttons are offered.
- Notes, password, label and delete are never blocked.
- The text says "the site may already have it" also when no page did. Harmless.

## The other questions

- **The login's own site:** filled with no question, as before. The sheet shows it.
- **Timing (A):** the look at other logins comes after the user's yes, so there is nothing to time before it. Not measured.
- **Other tools (A):** `reused` still says that an allowed login shares its password with some other login. That is by design and was so before.
- **History:** as in part two. 25 of 106,538 steps lost the user's last password, each after a sync conflict and several accesses; one earlier than the last goes after ten changes. The owner has not decided on that.
- **Finding 7,** the sheet without end: still open.

## `release-26.8`: what it has, and what a fix there would be

By my runs on it: findings 1, 2, 3 and 5, C, D and G. By reading: `vulti_set_site` moves a login to any address there with no question at all, and it is then filled there. That is the first thing this branch was made for.

None of the cures applies to it as it is: I tried six of the commits, and each has conflicts in the code. There is no Rust there, so only Kotlin and Swift. In this order:

| | Change | Size |
|---|---|---|
| 1 | `on` only from a relay a browser started (`954da99`) | one line in each `BrowserBridge`; the check is there for `agent-fill` already |
| 2 | Before `vulti_set_site` moves a login: ask, or refuse until there is a question to ask | refusing is a few lines; asking needs the sheet and its words |
| 3 | `keepsAgentSaves` in `VaultSession` (`23a4310`), with G's cure in it | one function, called at edit, save and resolve. The Kotlin tools save through `edit`, so it closes 2 and C at once |
| 4 | An agent discards nothing in Review, and keeps no Edit with a 2FA key | a few lines in `settlePending` |
| 5 | No tool gives a login another one's site and username | one check |
| 6 | At most three changes in an access; `agent-filled` only from a browser's relay | a few lines each |

**If only one thing can go out, it is 1 and 2 together:** they are the ones where a password leaves for another site. The rest are losses. Turning the agent tools off in a point release closes all but 1 and the user's own renames.

## What was run

| | Result |
|---|---|
| core `agent_tools` with mine | 103 passed, 4 failed: the username tries (A), the history (2), finding 7 |
| engine, `agent_review_3.rs` | 3 failed: C (2, the engine as before) and H |
| desktop, three agent classes, off and on | 100 tests each: the branch's 75 pass; of my 25, **3 failed: G (2), I** |
| `release-26.8`, G | 2 of 2 failed |
| this round's checks taken out, core | 9 of 10 noticed. Not: "two of one second, no telling" in `set_since` |

One of my checks was wrong in the first run: it "renamed" a login to the name it had. The wedge numbers are from after I mended it.

**Not run:** any Swift; a real browser; Windows; Android's screens, which changed; the full suites; clippy; the harness.

## Before it ships

1. G, with its test.
2. The Swift of all three rounds: compile, `--agent` on and off, and by hand the two sheets, the blocked rename and the list of alternate sites.
3. The owner's word on the history, finding 7 and H.

Patches: `core-238cb8f.patch`, `desktop-238cb8f.patch`, `desktop-release-26.8.patch`.

---

**Verdict on `6d59c64` (2026-12-26): fit to merge privately for integration; not fit to ship yet. Both HIGH findings are closed. Open: the cure for finding 5 lets an agent find out which sites the user has logins on (A), and four older or left-over holes (B to E).**

# Part two, 2026-12-26: the delta `3f9efa1..6d59c64`

Reviewed commit: `6d59c64`, still the tip when I finished. Same limits: Linux, **all Swift read, not run**. Part one, on `3f9efa1`, is below unchanged.

## My first findings, attacked again (switch on and off, the same on both)

| | At `6d59c64` |
|---|---|
| 1 HIGH, a program adds its site | **Closed**, also with the real `vulti-relay`, locked, and over accesses. A hostile page cannot send it: the extension sends `on` only for a press in its own popup (`background.js`, read). Sites added before are still filled: B |
| 2 HIGH, a rename drops the site's password | **Closed for every tool.** Open when the user does it: C |
| 3, the 2FA key discarded | Closed. It can still be written over: D |
| 4, relaunch | Closed: the access ends with the app (FFI and Swift read; the branch's FFI test) |
| 5, a rename deletes another login | Closed for every tool. The cure opens A, and its words send the user into the same fold |
| 6, decision 14 | Way back and names: closed in an access, with a gap (F). History: see "The history" |
| 7, sheet without end | Open, not decided |
| 8, merges and ties | Closed: passwords are compared, not dates. My merge test and the delete session's tie are in the branch and pass |

## New findings

### A. MEDIUM, new in this round. The agent learns which sites the user has logins on
**Where:** core `may_rename`, called in `set_site` before the question; Kotlin off `mayRename`; Swift off `mayRename`.

"Another login in the vault has this username on this site already" is said of **any** login, allowed or not. `vulti_set_site` checks it before it asks the user. So an agent with one allowed login tries sites: the ones the user has are told, silently.

- A site the user does *not* have would bring up a question. That is avoided by asking for access on a second connection first: while the sheet is up no question shows and none is counted. Run: 200 sites, 1 found, **0 questions**.
- After three refused questions it works too, for good: "taken" is still said first.
- `vulti_set_username` tells the usernames on the login's own site, with no limit.

**Reproduce:** `r3_a_move_tells_of_sites_not_allowed`, `..._after_the_last_question`, `r3_a_name_taken_...`; desktop `rev3dATakenNameTellsOfLoginsNotAllowed`.
**Direction:** look only after the user's yes to a move. For a login that was not allowed, refuse in words that fit other reasons too, and count it like a question. Some of it stays for usernames on the login's own site; a limit of a few tries is enough there.

### B. MEDIUM. A site added before the fix is still filled, and the sheet does not name it
Finding 1 is in released apps, so vaults may have such sites. They count as the user's own, and the access sheet shows only the login's main site. No question.
**Reproduce:** `rev3dASiteAddedBefore`, `r3_an_alternate_site_is_on_the_sheet`. **Direction:** list a login's alternate sites on the sheet.

### C. MEDIUM. The user renames or moves a login by hand, and the password that waits is dropped without a word
The coordinator's question. **Yes, it is in `release-26.8`**, run there and at `6d59c64`, on and off.

- **How bad:** the same loss as finding 2. If the site took the agent's password, it is nowhere in Vulti, on any device, and the user has to reset it at the site. It needs an agent's save waiting in Review, and the user changing that login's username or site before settling it. That is not far-fetched: a wrong username is a reason why an agent stops half way and tells the user.
- A **browser's** save is not lost this way: it becomes a login of its own.
- **The tools now send the user there.** The refusal for a taken name says "they can do it themselves in Vulti". The engine then does to the user what it was kept from doing to the agent: the other login is deleted (`agent_review_3.rs`, still failing, as it is the engine).
- **Can an agent now wedge a login for the user?** No. The user's own forms have no new check. An agent's waiting save blocks only tools, until the user settles it.

**Reproduce:** `rev3dTheUsersRename`, `rev3dTheUsersMove`; `r3_a_rename_*`.
**Direction:** in the Edit form, settle or warn first when an agent's save waits. Or let the engine keep an agent's save with no login in Review instead of dropping it; an older device would still drop it. And take those words out of the refusal.

### D. MEDIUM-LOW. The agent writes an old 2FA key over the new one
Two setup keys saved while locked wait as two Edits. The agent keeps the newer, then the older. The key the site has is then nowhere: a 2FA code has no history. In `release-26.8` too (run). I expect the same when the user has set a newer key by hand since; not run.
**Reproduce:** `rev3dAnOldCodeKeptOverTheNewOne`. **Direction:** an agent does not keep an Edit that changes a code the login has.

### E. LOW. A lock that comes in the middle of a call leaves passwords in memory
**Where:** core `keep_past` and `by_agents` (new), `check_signin` (older). The vault is read for a tool, it locks, and the tool goes on with what was read. The remembered passwords are then filled in again after the wipe, and stay until the next lock or end. The window is as long as one read of the vault.
**Reproduce:** `r3_a_lock_under_a_call_leaves_no_password` (unit test). **Direction:** `locked()` raises a number, and nothing is remembered from a read made before it.

### F. LOW, together
- **"Only they can change it now" is not true after a lock.** After ten changes, if the user sets a password once the vault has been locked, the app does not see that it was the user, and the agent stays refused until the app restarts. Safe, but wrong (`r3_the_users_change_after_a_lock_is_seen`).
- **A site the user left in an earlier access:** if an agent had moved the login away and back before, the next access lets a tool move it there again unasked (`r3_a_site_the_user_left_in_an_earlier_access`).
- By `rev3dARenameKeepsAWaitingCode`: when an agent renames a login whose 2FA key waits, the key becomes a second login by itself, without the user's Review. Nothing is lost.

## The passwords kept in memory

| Path | Wiped? |
|---|---|
| Lock; End; `vulti_end_session` | yes (tests; both noticed when taken out) |
| Time runs out | only at the next call, page question, lock or End: the app has no timer. The same as for rotations |
| A change that fails | yes, and not put back after a lock |
| A panic | dropped, so wiped, as the stack unwinds; what is in the shared state stays until the next lock |
| A crash, or swap | no: they can be in a dump or in swap, like the rest of the open vault |
| Lock in the middle of a call | **no**: E |

They reach no log, no `Debug` and no FFI type (read). The old Kotlin and Swift can only let go of them.

## The history

6,000 random sessions, 106,538 steps of the agent, 26,641 merges, with ties, locks, ends and new accesses:

- **One the login has had since the access, with no lock between: never lost.**
- **The last one the user set: lost 25 times.** It takes a conflict with another device that puts entries below the agent's, then an end or a lock, a new access, and up to ten changes in all. The count of ten does not see what a merge puts in.
- **An earlier one of the user's: lost easily.** Ten changes over four accesses, with an End between. That matters when the site has the one before (a new one was kept and never got there, what `password_index` is for). Decision 14 says "before any the user set"; the code keeps the last one only. **For the owner.** (`r3_an_earlier_password_of_the_users_over_accesses`, `r3_no_mix_with_merges_pushes_one_out`)
- **Over a restart or another device** nothing has changed: four accesses with one restart, the 11th change. SPEC says so.

## What was run

| | Result |
|---|---|
| core `agent_tools` with mine | 87 passed, **9 failed, all mine: A (3), B, F (2), 7, the history (2)** |
| core unit tests | 4 passed, 1 failed: E |
| engine, `agent_review_3.rs` | 2 failed: C |
| desktop, three agent classes, off and on | 88 tests each: the branch's 67 pass; of my 21, **5 failed: A, B, C (2), D** |
| `release-26.8`, 4 tests | 3 failed: C (2), D |
| this round's checks taken out, core | 14 of 17 noticed. The other three are doubled by another check, or only refuse sooner |

In the first run five more of mine "failed" because the tool now refuses. They take a refusal as held since; the numbers are from after that.
F and the history are shown in the core; the old Kotlin has the same logic (read).

**Not run:** any Swift; a real browser or page; Windows; Android; the full suites; clippy; the harness. The old Kotlin's new checks were not taken out one by one.

## For the owner

1. C and D are in released apps, as 1, 2, 3 and 5 are.
2. The history: is the user's last password enough, or every one they set?
3. Finding 7, the pause after declined sheets, is still open.

## Needs a Mac

1. All of this round's Swift: compile, then `--agent`, on and off.
2. A and C as Swift tests. The Kotlin ones carry over.
3. Relaunch with an access: none may be left, and the old `agent-grant` item is gone.

Patches for this part: `core-6d59c64.patch`, `desktop-6d59c64.patch` and, with both parts, `desktop-release-26.8.patch`. A failing `r3_*` or `rev3*` is an open hole.

---

**Verdict: fit to merge privately for integration, with findings 1 to 5 recorded as blockers; not fit to ship. With no question about the site, a login's password can still be filled on an attacker's site (1), and an agent can still destroy the only copy of a password a site has (2).**

# Third review of the agent tools: `align-agent` at `3f9efa1`

2026-12-25. Independent reviewer, Linux x86-64. Reviewed commit: `3f9efa1`, still the tip when I finished. Nothing was changed on any vulti branch.
Line numbers are at `3f9efa1`. "Core" is `crates/vulti-core/src/agent_tools.rs`, "Kotlin off" is `AgentRotationsBefore.kt`, "Swift off" is `AgentRotationBefore.swift`.
"Desktop" means run on the real desktop model and engine, `-Pvulti.rust=on` and `off`. **All Swift was read, not run.**

- The second round's fixes do what they say, with one hole on the Mac (4). All 13 checks that no test noticed are now noticed.
- Findings 1, 2, 3 and 5 are new to all three reviews. They are older than the branch: the same tests fail at `align-core` `3f6bfc1` and at `release-26.8`. **So released apps have them.**
- Three parts of decision 14 are not coded (6). The fix report says so itself; it was written before that decision.

## Findings

| | Severity | What | Desktop on / off | `align-core` / `release-26.8` | Swift |
|---|---|---|---|---|---|
| 1 | **HIGH** | A program adds its own site to a login; the password is filled there | open / open | open / open (run) | read: open |
| 2 | **HIGH** | A rename makes the engine drop the password the site has | open / open | open / open (run) | read: open |
| 3 | MEDIUM | The agent discards a 2FA setup key saved while locked | open / open | open / open (run) | read: open |
| 4 | MEDIUM | The three changes start again at each relaunch | core only (the Mac keeps an access, the desktop does not) | no limit there at all | read: open |
| 5 | MEDIUM | A rename deletes a login the user did not allow | open / open | open / open (run) | read: open |
| 6 | MEDIUM, together | Decision 14: three parts not coded | open / open | open (first part run, rest read) | read: open |
| 8 | LOW-MEDIUM | The guard for a full history counts one too few after some syncs, or two changes in one second | core only | the guard is not there | read: open |
| 7 | LOW | Access sheet without end, and a smaller one | open / open | open (read) | read: open |

### 1. HIGH. Any program of the user's can put its own site on a login, and the password is filled there with nothing asked
**Where:** `BrowserBridge.kt:311` (`used`), `DesktopModel.kt:4460`; `BrowserBridge.swift:350`, `BrowserService.swift:359`. Trusted by core `allow` 735 and `sites_of`.

The extension sends `{"type":"used","host":H,"username":U,"on":P}` after "Fill on this site", and P joins the login's alternate sites. That request has **no check that a browser started the relay, and no user check**. `agent-fill` has had that check since V-01, and `agent-filled` got it in this round; this one was missed.
The tools take every alternate site for the user's own ("no tool adds one"). The access sheet lists a login's site only, so the added one does not show.

1. The agent, or any program with a shell, starts the bundled `vulti-relay` and sends `used` for `shop.example` on `evil.example`. This works while Vulti is locked too: it is then added at the next unlock.
2. The agent asks for access. The sheet says `shop.example`; the user allows it.
3. `vulti_check_signin`, and a page on `evil.example` is given the login's current password.

- Questions about `evil.example`: none. During an access the new site is asked about, as it should be; after the next access it is not.
- The username needed for step 1 is in `vulti_list_logins`, or is the user's e-mail address.
- It does not need an agent to do harm: from then on the user's own Get and AutoFill offer the login on `evil.example`, and the change syncs to every device.

**Reproduce:** `rev3RelayAddsASite`, `...WhileLocked`, `...DuringAnAccess`, and `rev3RelayAddsASiteForReal`, which starts the **real `vulti-relay`** from a process that is no browser, over the real socket and `PeerCheck`. In that same run `agent-fill` is refused and `used` answers `{ok=true, added=true}`. Result: "filled on evil.example, and the user was asked nothing about it".
What I did not run: a browser. The page's question is the extension's request, sent to the app's handler.

**Directions:** take `on` only from a relay a browser started. Show a login's alternate sites on the access sheet, since vaults may hold added ones already. `BrowserBridgeTest.usedOnAnotherSite` calls it with no browser and has to change with it.

### 2. HIGH. A rename throws away the password the site has
**Where:** `sync.rs:2037` drops an agent's save that matches no login. Reached by core `set_username` 1567, `move_secret` 1741 and `set_site` 1519; Kotlin off 388, 557, 360; Swift off 833.

1. Start, arm, fill: the site takes the new password. Abort: "kept in Review for the user".
2. `vulti_set_username` with any other name. **No question.** The save no longer matches a login's site and username, and the engine drops it.

The new password is then in no login, no history and not in Review, also after a lock and unlock. The site has it, so the user is locked out. Decision 12 (i) says that only the user may discard it.

- **An honest agent does this too.** The instructions tell it to abort when unsure, and `vulti_set_username` is there to mend a wrong username, which is often why a sign-in failed.
- The same with `vulti_move_secret` from the username (no question), and with `vulti_set_site` after a yes. `vulti_retire` and `vulti_convert` keep the save.
- By reading: keeping an Edit that changes the username does the same. So does the user's own rename in the Edit form, which is not an agent path.
- The first review saw the engine drop such a save and noted it as an attack that failed. It is the loss itself.
- The core's tests cannot see it, nor can the differential harness: the vault in memory of both keeps a save that matches no login (`world.rs`, read).

**Reproduce:** `rev3ARenameLosesWhatTheSiteTook`, `rev3AMovedUsernameLosesWhatTheSiteTook`, `rev3AMoveLosesWhatTheSiteTook`; on the engine alone `r3_a_rename_drops_the_password_that_waits`.
**Directions:** refuse a change of a login's site or username while an agent's save for it waits (`made_for`, and any `agent_change` save that matches it). A change in the engine alone is not enough, since an older device would still drop it.

### 3. MEDIUM. The agent can discard the only copy of a 2FA setup key
**Where:** core 2356, Kotlin off 793, Swift off 1036 (`keepsPassword`); `DesktopModel.kt:4763`, `QuickTier.swift:577`.

This round lets the agent discard an Edit that keeps the password. "Save 2FA code" while Vulti is locked is exactly such an Edit. The site has 2FA on by then, and the key is in the waiting save alone. The agent sees only `kind: edit`, discards it, and the user cannot sign in. Notes or a username typed in a locked Edit are lost the same way.

**Reproduce:** `rev3ALockedCodeIsNotTheAgentsToDiscard`: "the 2FA setup key the site has is nowhere in Vulti".
**Direction:** no Edit is the agent's to discard, or only one that changes nothing but a label.

### 4. MEDIUM. A relaunch gives three more changes, on one yes (Mac)
**Where:** core `restore` 930, and the new look at the history at the next unlock; `AgentRotation.swift:78` leaves `changed` and `replaced` out of what is kept; Swift off 186.

The Mac keeps an access for up to a week. Each relaunch starts both rules from nothing. In the core: **12 changes in one access, one question asked, and the user's password is gone.** Decision 14 says three per login per access.

- Each round needs the user to unlock again, which over a week they do anyway. An agent with a shell can also quit the app.
- A lock and unlock without a relaunch does **not** reset it (`r3_a_lock_does_not_start_the_count_again`).
- The fix report names this limit and gives the reason: the kept form would change. That form is local to the Mac and not synced. **For the owner:** may two optional fields be added there? If not, end the access at a relaunch.

**Reproduce:** `r3_a_relaunch_counts_from_nothing`.

### 5. MEDIUM. Renaming an allowed login deletes another one
**Where:** `sync.rs:1621` (`fold_early_logins`); the same tools as in 2, except that `vulti_set_site` asks first.

A login the browser saved while Vulti was locked has an id made from its site and username. When an older login on that site gets the same username, the engine takes the newer one for an early copy of it, and deletes it. So with access to `me` alone, the agent renames it to `second`, and the user's login `second` is deleted on every device. No question.

- Its password is not lost: it comes back as an Edit that waits in Review, for the login that was renamed. For one reconcile it is in none of login, history or Review.
- By reading: its alternate sites go, and its earlier passwords stay only where the other login's history has room.
- By reading: at the next access the agent may fill or keep that password, on the same site, though the user never ticked that login.

**Reproduce:** `rev3ARenameTakesALoginNotAllowed`; on the engine `r3_a_rename_deletes_another_login`.
**Direction:** refuse a site and username that another login has already.

### 6. MEDIUM, together. Decision 14 is not all there

| Decision 14 | At `3f9efa1` | Test |
|---|---|---|
| Entries an agent made leave the history before any the user set | Not coded: refused at a full history instead. **Four accesses, 11 changes: the only password the user set is gone** | `rev3FourAccessesPushTheUsersPasswordOut` |
| A tool asks before it moves a login back to a site the user took it off | Not coded: moved back, nothing asked | `rev3BackToASiteTheUserLeft` |
| A name an agent gave is not counted as the user's | Not coded, and **two tests hold the old behaviour** (`a_name_from_an_earlier_access...`, `aNameFromAnEarlierAccess...`), so they must be turned round | `rev3ANameTheAgentGave` |

On the first, the fix session's reason for refusing is sound: one of the agent's own entries may be the password the site has. But it protects only what there was since the *current* access. The refusal itself tells the agent to "ask for access again". **The owner has to choose;** a third way is that the refusal says to have the user settle it, and the sheet shows that an agent changed this login lately.

### 7. LOW
- **The access sheet still comes up without end:** 100 asks, 100 sheets, each declined. No one has decided on the fix session's proposal.
- By reading: `generate` is also taken from any program, and changes the user's kept options for new passwords (fewer words, no digits). No secret goes out. Take the options only from a browser's relay.

### 8. LOW-MEDIUM. The guard for a full history can count one too few (added after the first version of this report)
**Where:** core `Allowed::since` 625, Kotlin off `AgentAllowed.since`, Swift off `mayChange` 340. All three find "the newest entry of the history at the access" again by its `replaced_at`.

- **Two changes in one second:** found by the delete session (`agent-history-tie/failing-test.patch`), not by me. I ran it: it fails.
- **After an ordinary sync, with no such coincidence** (mine): a merge dates and sorts the history anew (`merge.rs:299`, `past_passwords`). Say a device that was offline since before the login's last change gives it another password. After the merge, the password the login had at the access carries the date `since` looks for, and the entry that had that date carries another. The count is one short, and the agent's change pushes that password out.

With three agent changes at most in an access it takes 6 to 8 changes of the user's in the same access, so it is rare today. **A guard over several accesses that counts the same way would make it matter,** as the agent could then make all the changes itself.

**Reproduce:** `r3_a_merge_does_not_make_the_count_wrong` (core): the password is lost after 6, 7 and 8 changes of the user's.
**Direction:** no date. Remember which passwords were in the history before the first access, and refuse a change that would push out any other. That holds whatever a merge does to dates and order. They are secrets: wiped at a lock, or kept as a keyed hash.

**Other places where a date in seconds stands for order** (read): `vulti_check_signin` with `pending` takes the newest save by `saved_at`, and of two in one second the first in the list, on the login's own sites only; `sync.rs:2033` drops an Edit dated the same second as the deletion of its login, which no agent tool can cause. Edits (`stillAs`, `save(over:)`) compare the whole login, so a tie does not fool them.

## What a restart or another device gives an attacker

The coordinator asked for this limit. The app cannot tell an agent's history entries from the user's once it has been started again. By the numbers in the code, not run as one attack on a real app:

- **Four accesses and one restart** in between: 3 + 3 + 3, restart, 2. The 11th change pushes out the password the login had at first. A guard that holds while the app runs does not see it.
- **The same with a second computer** and no restart: three accesses on one, one on the other.
- **On the Mac, one access and three relaunches** (4), unless the count is kept with the access.
- **What is lost:** the password the site still has, if it took none of the new ones, and every earlier one of the user's. Only that login's; nothing leaks.
- Each access needs the user's yes, and that login ticked. After an agent's change it is not weak, reused or old any more, so it is **not** ticked beforehand: the user has to tick it.

## The second review's findings, attacked again

| | Result at `3f9efa1`, on and off |
|---|---|
| 1 HIGH, history | **Closed within an access.** `rev2HistoryWithForms` is refused at the fourth change, `rev2HistoryWithNoBrowser` at the first commit. Mine: 3,000 random sessions of 24 steps mixing commits, abort and keep, browser saves, the user's changes and locks, from histories of 0 to 10: never more than 3, nothing lost. **Those sessions had no merge and no user change in the same second as the entry at the access, so they missed 8.** Open at a relaunch (4) and over accesses (6) |
| 2, a locked Edit | Closed for a new password. Open for a 2FA key (3) |
| 3, `agent-filled` | Closed in both apps' handlers (desktop run, Swift read), and in the tools for a report with no fill. The same gap was next to it (1) |
| 4, access sheet | Closed on the desktop: `AgentNewSiteUiTest` passes, press on grey included. The Mac's was read: Return is gone, Allow is grey for a second. Still without end (7) |
| 5, name / armed again / way back | Open / closed / open (6) |

Of the reviewer's tests as written: desktop 14, 10 pass and 4 fail, the same on and off. The two history tests "fail" because the attack is refused; the others are 6 (the name) and 7. Core: r1, r3, r8 and r9 pass; r2 stops at the refusal; r5 and r6 are open; r4 hands the core a report directly, past the app's check that closes it.

**The 13 unprotected checks:** each taken out in turn, each noticed by a test: 10 in the core, 3 in the old Kotlin. That a check is noticed when gone does not make it right: see 8. I also took out 10 of this round's rules in the core; all are noticed.

## Do the two paths differ?

Not in any attack here: every desktop result is the same on and off. I found no new difference.

## What was run

| | Result |
|---|---|
| core `agent_tools`, the branch's own 73 with my 5 | 75 passed, **3 failed: 4, 7 and 8** |
| engine, `agent_review_3.rs` | **2 failed: 2 and 5** |
| the same file with the second review's patch | 81 passed, 4 failed, as above |
| core checks taken out | 20 of 20 noticed |
| desktop `AgentRotationTest`, `AgentNewSiteUiTest`, `BrowserBridgeTest`, off | 72 tests: the branch's 58 pass; of my 14, **12 failed**, 2 passed |
| the same, on | the same 60 and 12 |
| desktop, second review's patch, off and on | 14 tests each, 4 failed, as above |
| desktop at `3f6bfc1`, off and on; at `release-26.8` | 11 of my tests each, **9 failed on each: findings 1, 2, 3, 5 and four accesses** |
| old Kotlin checks taken out | 3 of 3 noticed |

- Maven Central answered 429 several times before any test had run. I waited and ran again.
- At first `rev3RelayAddsASiteWhileLocked` passed, because it looked before the unlock had added the site. It now waits, and fails.

**Not run:** any Swift; a real browser, extension or page; Windows; Android; the full desktop, engine and workspace suites; clippy; the differential, fuzz and model runs (the fix session's numbers are not confirmed by me). `main` was only looked at: it has the same `used` and the same drop in `sync.rs`.

## For the owner

1. Findings 1, 2, 3 and 5 are in released apps. Finding 1 does not need the agent tools to do harm.
2. Finding 4: two optional fields in the Mac's kept access, or end the access at a relaunch?
3. Finding 6: at a full history, refuse (as coded), or drop the agent's entries first (as decided)?
4. Finding 7: the pause after three declined access sheets.

Nothing here is for a cryptographer.

## Needs a Mac

1. Finding 1: `used` with `on`, from the bundled helper started in a shell. Then ask for access, and see whether `evil.example` is filled.
2. Findings 2, 3 and 5 as Swift tests in `AgentTest.swift`, on and off. The Kotlin ones carry over line by line.
3. Finding 4 on the app: three changes, quit, open, unlock, three more.
4. The access sheet by hand, as in `agent-fixes.md`, and everything under its "Needs a Mac". No Swift of this branch has been compiled.

## Patches

In `agent-review-3/`, tests only. **A failing `r3_*` or `rev3*` test is an open hole.** `core.patch` and `desktop.patch` are for `3f9efa1`; `desktop-3f6bfc1.patch` and `desktop-release-26.8.patch` each for the commit they name. The desktop tests need `cargo build -p vulti-ffi -p vulti-relay` first.

The commit's `Co-Authored-By` names the model that did this work, not the one named in the task.
