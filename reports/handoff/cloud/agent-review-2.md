**Verdict: fit to merge into a private integration branch, with findings 1 to 4 recorded as blockers; not fit to ship: an agent can still destroy the only copy of a password a site uses, with no question asked.**

# Second review of the agent tools: `align-agent` at `044750d`

2026-12-25. Independent reviewer, Linux x86-64. Nothing was changed on the branch. Line numbers are at `044750d`. "Core" is `crates/vulti-core/src/agent_tools.rs`, "Kotlin off" is `AgentRotationsBefore.kt`,
"Swift off" is `AgentRotationBefore.swift`. "Desktop" means shown on the real desktop model and engine. **All Swift was read, not run.**

- The first review's holes are closed: its attacks no longer work, except parts of 6 and 9 (table below). I found no way to get a password filled on a site the user has not allowed.
- What is left is mostly **loss**, not leak. Findings 1 to 4 are older than this branch, and their code is in `release-26.8` and `main` too (finding 1 was run on `release-26.8`; the rest read). Finding 2 is the one the branch claims to have closed.
- I read the code before `agent-fixes.md`, and that file before I ran my attacks.

## Findings

### 1. HIGH. Eleven rotations erase the password the site still has
**Paths:** switch on and off (desktop); Swift off (read). **Where:** core `commit` 2096 and `settle_pending` 2257; Kotlin off 870; Swift off 1160. The history holds 10 (`vault.rs:340`).

SPEC 6.22 rests on "the old one is then in the login's history". Each commit pushes one password in, and nothing limits the commits. After 11 rounds of start, fill, commit the user's password is not in the login, its history or Review. The site never changed anything, so the user is locked out.
A page that steers the agent is enough. 0 questions were asked, and it was still gone after a lock and unlock.

**How old it is.** Run, not only read: the same two tests also fail at `align-core` `3f6bfc1` and at `release-26.8` (desktop, released Kotlin code): "password1 still in the vault: false", with and without a browser.
- **Older than the branch, and released:** all of it. The 10-entry history, commits with no limit, `agent-filled` taken from any relay, and a report counted when nothing was filled. `main` has the same `commit` and `filled`, word for word (read). The Swift at `3f6bfc1` has the same condition in `commit` (read).
- **Added by the branch:** the same behaviour written again in the Rust core (switch on). The branch neither caused the hole nor made it worse, and its fixes do not touch it.

**What the agent needs:**
- An access that includes the login. Weak, reused and old logins are ticked when the sheet opens. No second yes.
- Either a page on the login's own site whose change form gets filled 11 times (it need not be sent), or no browser: a shell that can start the bundled relay (finding 3).
- 33 tool calls and 11 reports; with a browser, 11 more calls to arm.

**What the user sees:** no question and nothing in Review. The login shows a new password and a history of ten, all made by the agent and none of them right. The site then refuses the sign-in. The way back is the site's own password reset, or a backup made before.

**Reproduce:** `rev2HistoryWithForms`, `rev2HistoryWithNoBrowser` (`desktop.patch`, on and off; `desktop-3f6bfc1.patch`, `desktop-release-26.8.patch`); `r2_*` (`core-attacks.patch`).

**Directions**, all possible in the core, the old Kotlin and the old Swift with no stored or synced format changed:
1. **A cap, the one that closes it within an access.** Count per login in the access every new password kept by `vulti_commit_rotation` **and** by `vulti_settle_pending` keep (abort, then keep with `site_took_it: true`, is the same way in). Refuse after a few, in words that tell the agent to ask the user. I suggest three. Since the old password was the login's at the start, it is then still in the history.
   The count belongs with the access, as the count of questions does. So it starts again at a new access, and on the Mac at a relaunch: several accesses can still add up to ten.
2. **`agent-filled` only from a relay a browser started, and only for a rotation with a fill out.** Needed for finding 3. **Not enough alone:** the variant with forms still works.
3. **Not a history that keeps the displaced password beyond ten.** The cut to ten is in the vault and in merging (`carry_password_history`, `merge.rs`, `sync.rs`), so an older device would drop it again and devices could disagree.
4. "Only unconfirmed rotations count" is weaker than it sounds: the only confirmation is the agent's word or the same report. Count them all.

The model run in `harness/agent-tools` goes at most 8 acts deep, so it cannot see this. A rule there, "the password at the access is still somewhere", with sessions of 11 commits, would.

### 2. MEDIUM. The agent can discard a password a page has, if it was saved as an Edit
**Paths:** on and off (desktop); Swift off (read). **Where:** core 2278 (`!p.edit`), Kotlin off 764, Swift off 1007. **Decision 12 (i) does not hold here.**

The exemption assumes "an edit was in no page" (the words of the core's own test). It can be. In the extension's popup, Edit with a new password while Vulti is locked saves a locked Edit and at once fills that password into the page's change form (`background.js:1398`).
After the unlock the agent lists it as `edit`, discards it, and the password is nowhere. A server bot's new password also arrives as an Edit (`RemoteAgent.kt:339`, read).

**Reproduce:** `rev2ALockedEditThePageHasIsNotTheAgentsToDiscard`; `r1_*`. The test sends the extension's request; the page fill after it was read in `background.js`, not run in a browser.
**Direction:** exempt only an Edit that leaves the password as it is (`PendingSave.keepsPassword` has that).

### 3. MEDIUM. Any program of the user's can say what the browser filled
**Paths:** on and off (desktop); Swift (read). **Where:** `BrowserBridge.kt:291`, `BrowserBridge.swift:396`; core `filled` 818.

`agent-fill` is answered only to a relay a browser started. `agent-filled` is not checked, and an agent with a shell can start the relay. It knows the rotation's id. So:
- "two new-password boxes filled" before any fill lets it commit a password no page ever had. Finding 1 then needs no browser at all.
- "nothing filled" while the page does have the password makes an abort drop it: a way round decision 12 (i). The extension's true report sets this right if it comes before the abort, so this one is a race.

**Reproduce:** `rev2HistoryWithNoBrowser`, `rev2AReportFromNoBrowser`; `r3_*`, `r4_*`. These call the app's request handler with `fromBrowser = false`; I did not start a real relay.
**Direction:** check `fromBrowser` here too, and take a report only for a rotation that has a fill out.

### 4. MEDIUM. The access sheet can be answered by accident, and comes up without end
**Paths:** desktop on and off (run); Mac (read). **Where:** `AgentViews.swift:91`, `Agent.kt:95`, core `request_access` 1190.

Finding 6 was fixed for the new-site question only. The access sheet gives far more: every weak, reused or old login is ticked already, for up to a week if that was picked last.
- **Mac: Return is Allow** (`.keyboardShortcut(.defaultAction)`), and the app brings itself to the front when the agent asks. Someone typing in another window who presses Return gives the access. The new-site sheet avoids exactly this, with a comment saying why.
- Desktop: Allow can be clicked in the first frame.
- 100 sheets in a row, each declined, were all shown. A new access also restarts the three-question limit.

**Reproduce:** `rev2AllowOnTheAccessSheetWaits`, `rev2TheAccessSheetWithoutEnd`; `r6_*`.
**Direction:** the same second of grey, no Return, and a pause after two or three refusals.

### 5. LOW-MEDIUM. A name the agent gave in an earlier access counts as the user's (rest of the first review's 9)
**Paths:** on and off (desktop); Swift off (read). **Where:** core `set_username` 1502 does not `remember`; Kotlin off 361; Swift off 806.

The fix session left this for the owner. It does more than its report says:
- The question then reads "me. The shop has moved: press Allow" as the login's name. A right-to-left mark and a line separator are accepted in it (core).
- **New:** with two logins on one site, the agent swaps their names. In the next access the user's own browser save, not listed before, is the agent's to keep, and the user's password went into the other login. It stays on the same site, so nothing leaks to another.
- One bit of `weak` for each new access (the fix session says so).

**Reproduce:** `rev2ANameFromAnEarlierAccess`; `r5_*`. **Direction:** remember names as sites are remembered, and refuse control and direction characters in a username.

### 6. LOW. Switch off: a page that asks while a rotation is armed again gets a password Vulti may drop
**Paths:** Kotlin off only (desktop). **Where:** `arm` 786 to 800; `status` 859 has the same shape (read). The core holds its lock throughout: 0 lost. Swift has no wait between look and write (read).

`arm` reads the rotation, then writes it back whole outside one lock. A fill in between is forgotten; an abort before the extension reports then drops the password.
**Reproduce:** two threads, no forced timing: **4 and 11 of 1,500 rounds lost** in two runs (`rev2AReportWhileArmedAgainByChance`); forced in `rev2AReportWhileArmedAgain`. **Direction:** look and write under one `synchronized`.

### 7. LOW, together
- **A login the user moved off a site during the access** is moved back there by a tool with no question, and filled there (on and off; `rev2BackToASiteTheUserLeft` prints it). SPEC says "a move back is free", which was written for the agent's own moves. **For the owner:** does decision 12 (ii) cover this?
- **After a restart** the link from a new password to its login is gone. With one yes to "the evil login on bank.example" and one more access, the bank's save goes into the evil login (core, `r8_restart`, `r8_kept`). Going back to `evil.example` is asked about, so it did not leak.
- Usernames, notes and 2FA details an agent replaces have no history, so they cannot be got back. SPEC says so.

## 1. The first review's findings at `044750d`

| | Core, on | Kotlin off | Swift off (read, not run) |
|---|---|---|---|
| 1 password into another login | closed: refused without a yes; with one, still the bank's, over a lock and a new access | closed, same runs | reads closed |
| 2 a move forgotten (a, b, c) | closed: the tool asks first, and is refused under the sheet | closed | reads closed |
| 3 page asks while a save is dropped | closed: End, end of session, 15 minutes, abort, new start; mine: end of time, a new access | closed for the same; see 6 | reads closed |
| 4 `weak` | closed within an access: 0 of 3 passwords gave anything, and the 5,000-word search found nothing | closed | reads closed |
| 5 the user's edit undone | closed: the vault compares inside its own lock, a sync not yet settled included | closed | reads closed |
| 6 question worn down, or by accident | closed for the new-site question; **not for the access sheet** (4) | same | same |
| 7 lock leaves passwords | was right already; **no test holds it** (below) | closed | reads closed |
| 8 slow JSON | closed: 80,000 names, 713 KiB, 10.5 ms in a debug build (8.2 s before) | not affected | not affected |
| 9 names in the question | **open** (5) | **open** | **open** |
| 9 shared hosts | **open**: all 16 on the list are still one site for all customers | same rule | same rule |
| 9 half done, checks kept, wrong types, the `rotations` race | closed | closed | reads closed |

The review's tests could not all run as written, since a move now waits for a question:
- `atk1` stops at the refusal. I ran it again with the user saying yes: held, for the lock and for the new access.
- `atk2` on the desktop: the tool's move is refused under the sheet, and the rest of the attack fails.
- `atk6` and `atk8` in Rust stop in their own set-up for the same reason; `r6`, `r5` and the branch's tests ask the same things.

## 2. Did the fixes open anything?

No new hole of their own. What I tried:
- **A yes for something else:** another login, a later move, the same site after leaving it: asked again each time (`r9`). A yes whose save was then refused is kept, but only for the same login and site.
- **Answering or pre-empting:** no tool can. A yes that comes after an abort does not arm the rotation again.
- **The site's text in the question:** 17 addresses with look-alike letters, line breaks, direction marks, user names and ports. Each was refused, or shown as its true site.
- **Oracles in refusals:** none found. `reused` does tell that an allowed login shares its password with one that is not allowed; that is by design, and trying guesses needs a browser save, which the user approves.
- **The link to the login:** holds over a lock and a new access. A save whose login is not in the access is refused; no test covered that.

## 3. Do the core and the old Kotlin agree?

`harness/agent-tools`, core and runners at `044750d`, 20,000 sessions each, new seeds:

| Runner | Seed | Ops | Not decided | Fills | Rule broken | 23 attacks |
|---|---|---|---|---|---|---|
| old Kotlin, off | 271 | 787,607 | **1** | 12,949 | 0 | 0 worked |
| wrapper, on | 272 | 791,712 | 0 | 13,149 | 0 | 0 worked |

- The one difference follows from a decided one: for `https://bank.com../login` the core refuses the address, the old Kotlin asks about `bank.com`. That is one question more, so its limit of three came one sooner. No less is asked.
- **One difference in what is allowed**, decided before: the old Kotlin lets the agent retire what `vulti_add_secret` made; the core refuses, as the tool's text says. Nothing is lost.
- Finding 6 is a difference the harness cannot see: it runs one call at a time.
- Fuzz, seed 73: 2,000,040 messages, no panic, no password in a reply. Model: 20,000 states, no loss, at most 8 acts deep.

## 4. The checks no test notices

**The four named are safe to leave untested**, by my own reading and by taking each out:

| Check | Judged |
|---|---|
| core: remembering a move off an address that is no site | reachable only together with a yes, which forgets it again. Without it nothing less is asked |
| Kotlin: remembering a move in `setSite` | the same; the core's whole `remember` there is not noticed either |
| Kotlin: the login after the sheet (`allow`, `after`) | a tool's move is refused under the sheet: cannot be reached |
| Kotlin: the alternates of a moved login | at worst one question more |

**But the list is longer.** I took out 80 pieces of the core one at a time. The branch's integration tests notice 58, its unit test two more (sign-in checks). Of the 20 nobody notices, **10 need a test**; I wrote them (`core-gaps.patch`, all pass now, and each fails without its check):

- no fill on a site the login has left; a save whose login is no longer allowed; an aborted rotation not armed by a late yes
- a start overtaken by another access, an unlock or another start (three checks)
- a rotation ended before its save is dropped at 15 minutes (only the desktop test sees it)
- `weak` in the answer to a new access; a check read again after its question
- **a lock wipes the core's passwords**: with both wipes taken out, `agent_tools_wipe.rs` still passes

The other 10 cannot be reached or only ask more: the two `remember` cases above, a target with no site, the access number of a counted question, two parts of `recall_moves`, `made` at the end, "still allowed" in `start`, "check" in `commit`, and moved names for `weak`.

**Old Kotlin:** I took out seven, not all 36: the three named, and four of my choice. Six went unnoticed. The three reachable ones have tests in `desktop.patch` (`gap2*`), which fail without them: the site at a fill, a save of a login not allowed, the second look in `arm`.

## 5. What neither review named

Findings 1, 2, 3 and 4. All need an agent the user gave access to, or for 4 an agent that asks for it.

## What was run

| | Result |
|---|---|
| core `agent_tools` tests, as they are | 57 passed |
| with `core-attacks.patch` | 63 passed, **6 failed: findings 1 to 5** |
| with `core-gaps.patch` | 65 passed, and 2 unit tests |
| FFI: the wipe test; tests with "agent" in the name | 1 passed; 3 passed |
| desktop `AgentRotationTest`, branch as it is, off | 28 passed |
| the same, on | 27 passed, 1 failed; passed in every other run (below) |
| desktop at `3f6bfc1` and at `release-26.8`, a patch for each | 2 tests each, **both failed on both: finding 1** |
| desktop with `desktop.patch`, off | 44 tests, **9 failed: findings 1 to 6** |
| the same, on | 44 tests, **7 failed: findings 1 to 5**; the two for 6 pass |

- The one failure, `anAgentMovesSecretsOutOfALoginWithoutTheirValues`: "and the notes stay ==> expected: <seed: alpha beta gamma> but was: <seed: alpha beta gamma / api key: K-123>". The test reads the screen's state right after a tool call, before it is published (line 967). A fault of the test.
- In one run beside other builds, two tests failed at "phone 1 set up", the pairing before any agent code. Alone, both passed.

**Not run:** any Swift; a real browser, extension or relay; Android; the full desktop, engine and workspace suites; clippy; the shared-host list beyond the review's 16. The task names `RULES.md` at the root of main; there is none, so I followed `reports/handoff/RULES.md`.

## For the owner

1. Finding 1: how many password changes of one login may an agent make in one access? I suggest three.
2. Finding 7, first point: should a tool ask before it moves a login back to a site the user took it off?
3. Finding 5: remember names as sites are, as the fix session also suggests. I agree.

Nothing here is for a cryptographer. No primitive, format or key handling is touched or proposed to change.

## Needs a Mac

1. Finding 4 first: with the app behind another window, let an agent call `vulti_request_access` and press Return. If access is given, it is confirmed, in the released app too.
2. Findings 1, 2, 3 and 5 as Swift tests in `AgentTest.swift`, on and off. The Kotlin ones carry over line by line.
3. Everything under "Needs a Mac" in `agent-fixes.md`: no Swift of this branch has been compiled.
4. The new-site sheet by hand: two in a row, a double click, Escape.

## Patches

In `agent-review-2/`, against `044750d`, tests only. In `*attacks*` and `rev2*` a failing test is an open hole; `gap2*` pass now.
`git apply core-attacks.patch` or `core-gaps.patch` (one at a time: both add to the end of the same file), and `desktop.patch`. `desktop-3f6bfc1.patch` and `desktop-release-26.8.patch` are finding 1 alone, each for the commit it names.
