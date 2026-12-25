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
