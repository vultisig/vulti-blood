# For the Mac agent: a share between the Swift app and the Blood app (rows 145 to 148, 152)

The Blood side was written by **reading** `ShareSession.swift`. Its tests have a stand-in for the other device that I wrote from the same
reading, so they prove that the two halves agree with me, not with the Swift app. This is the real check: each app opens a package that
the other one made.

**Test vaults only, on one Mac, local network only** (`VULTI_NET=l`: no relay). The Swift app is the **scratch build** with its own bundle
id and `_vultiblood._tcp` (`first-build-signed.md`), never the real app. Made-up entries. **VULTI_KIND is said here on purpose:** without it a program over a test
folder has a Bonjour type of its own (`_vbuitest._tcp`) and meets no app that a person runs. So quit the signed "Vulti Blood" for this check if it is not the one that is tested: it would hear these runs too.

**Never write down:** the code's text, a package, a key. Of the entries only the made-up names below.

## 0. Both sides

```sh
D=<scratch>/share; mkdir $D
VULTI_NET=l VULTI_KIND=_vultiblood._tcp VULTI_PORT=47833 VULTI_NAME="Blood Mac" vulti-ui window $D
```

`vulti-ui` from vulti-blood main with "a member in automatic sync" in its log. Each app has a vault of its own, of **different names**, both
on one device with a key. Blood's has: a login `ant.example` / `bob`; a login `zebra.example` / `ada`; a note "A made-up note"; a card; a
text file of some lines.

## 1. The Blood app shares, the Swift app joins (can run now)

| # | Do | Must be |
|---|---|---|
| 1 | Blood: Settings, Sharing: Notes and Files on; on the page of `ant.example`, Shared on. Show share code | "Scan with their device", a code |
| 2 | A picture of that screen, cut to the code, dropped in the Swift app's Scan; approve | Blood asks "Share with <the Mac's name>?" |
| 3 | Share | Swift: its new shared logins. Blood: "Confirm on ...", then "Shared with ..." |
| 4 | Swift, locked: Get `ant`, Get `zebra`, Get `made-up`, open the file | the first is there with its password, the second is **not**, the note is there, the file opens and is the same (`shasum` of an export) |
| 5 | Blood: Settings, Sharing | the member says "Up to date" |
| 6 | Swift: Edit `ant.example` from Get (another password); Add `new.example` saved to the shared logins. Then scan a new code as in 1 and 2 | Blood asks nothing; both are in its vault, `new.example` is Shared |
| 7 | Leave both open. Blood: a new password for `ant.example` | within a minute Swift's Get has it, with no scan (automatic sync) |
| 8 | Blood: the member's page, Remove | Swift: the shared logins are gone the next time they meet |

## 2. The Swift app shares, the Blood app joins

`vulti-ui` from vulti-blood main with "this device's screens: Get, Leave" in its log. Twice: once with **no vault** in the Blood app (a new
empty folder), once with a vault of its own. The Swift app's vault has the entries of section 0.

| # | Do | Must be |
|---|---|---|
| 1 | Swift: Settings, Sharing: Notes and Files on, `ant.example` Shared; Show share code | a code |
| 2 | Blood: Scan, Choose image, a picture of that code; approve "Get shared logins?" | Swift asks "Share with Blood Mac?" |
| 3 | Swift: Share | Blood: "Shared by <the Mac's name>". With no vault here the home has Get, Scan and "Add vault", and no Unlock |
| 4 | Blood: Get `ant`, `zebra`, `made-up`; the file's name | `ant` with its password and the mark "shared"; `zebra` **not** found; the note; the file with Open and Save… |
| 5 | Open, then Save… | Quick Look shows it; the saved file is the same (`shasum`) |
| 6 | Blood: Edit `ant.example` (another password), Edit the note. With a vault of its own also Add `new.example`, Save to "Shared by ..." | "Saved. ... gets it at their next unlock." |
| 7 | Leave both open, Swift unlocked | within a minute: the password as in the Swift app's rules for a member's save, the note's change **waits for approval**, `new.example` is there |
| 8 | Swift: a new password for `ant.example`. Blood: Get `ant` | the new one, with no scan |
| 9 | Blood with a vault, unlocked: "with me" | the check, then the names alone; "Updated <time>" |
| 10 | Blood: Leave. Scan again (1 to 3), then Swift: the member's page, Remove | after Leave nothing is found; after Remove Blood says "No longer shared" once |

## 3. An open link between the two: `sketch` and `summary`

The Swift app opens a link with `sketch` and `fp`; this app knows neither and says `summary`, which the Swift app reads as from an older one
(Link.swift). That was READ, never run. One vault on both apps (Blood joins with Add device), both unlocked by each other's code, link open:

| # | Do | Must be |
|---|---|---|
| 1 | A new login on each, a second apart | each has both within some seconds, and the link stays |
| 2 | Ten more on the Swift side, then lock and unlock both | all there on both, once each |
| 3 | The record (`screens-c.md`) of 1 | `summary` and `delta` both ways; which side sent `sketch` or `fp`, and that nothing ended because of it |

## 4. A device whose ML-DSA key changed (row 157)

One **test** vault on both apps. Make the Swift scratch build's ML-DSA seed anew as `apple/Harness/RefreshTest.swift` does (its P-256 key stays); never on a real identity.

| # | Do | Must be |
|---|---|---|
| 1 | Swift: Unlock, its code; Blood: Scan, approve | Blood: "<the Mac's name> will refresh its key", "Its key changed. ..." |
| 2 | Cancel | both "Denied"; again from 1, Continue: both open |
| 3 | Lock both, unlock again, each showing the code once | nothing is asked |

## 5. The emergency key as a picture, on both (row 130)

A new **test** vault on two devices, one app each; then once more with the two apps' parts the other way round.

| # | Do | Must be |
|---|---|---|
| 1 | Both: Picture, Make key | the choice of a picture on both |
| 2 | Blood: pick one of the gallery | Blood: the picture and "Waiting for every device to get this picture"; Swift: "Picture key made on ...", then the same picture with "Made on ..." |
| 3 | Blood: Choose another picture, another one | the Swift app shows the second |
| 4 | Swift: Save to Files, Check key, that file | the tick on both; Blood: "Checked on ..." |
| 5 | Again from 1, the picture made on the Swift app | the same; Blood saves `Picture.jpg`, and that file passes the check |

Look also: is the picture itself drawn in Blood's window (not a grey field with a sign), and is anything slow while it goes over?

## If a step fails

Say which, what each screen says, and what the Swift app logged with `-v` or Console. The record of names and lengths (`screens-c.md`, the
patch) shows whose message was not the one expected; the values are not needed.

## Report

`reports/handoff/mac/screens-c-share.md`: the table with what was seen, both commits, macOS's version.
