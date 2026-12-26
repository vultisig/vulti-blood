# Group B: passwords, codes, passkeys, items, files, notes, folders, health, activity

48 rows of `screens-plan.md` (72 to 114 and 208 to 212). Swift read at vultisig/vulti `3f6bfc16`; line numbers are of that commit.
**Everything here ran on Linux with no window. Nothing has been seen drawn, and nothing has run on a Mac.** Test vaults only.

## State

| Section | Rows | Built | In part | Not begun |
|---|---|---|---|---|
| Passwords and generator | 72-74 | 2 | 1 | 0 |
| One-time codes | 75-85 | 3 | 1 | 7 |
| Passkeys | 86-88 | 1 | 0 | 2, another program (the AutoFill extension) |
| Cards, IDs, Wi-Fi, secrets | 89-98 | 4 | 2 | 4 |
| Files, pictures, notes | 99-111 | 0 | 0 | 13 |
| Folders | 112-114 | 2 | 1 | 0 |
| Health report | 208-211 | 2 | 1 | 1 |
| Activity | 212 | 0 | 1 | 0 |
| **All** | **48** | **14** | **7** | **27** |

"Built": it works in the tests below. It does not say that it looks as the Swift does; see "Looks".
10 of the 14 were built by the first screens session (72, 73, 75, 77, 78, 89, 95, 96, 97 and 208, which is made anew here).

## What was run

| | |
|---|---|
| Our tests | 19 of 19: `tests/items_model_tests.blood` 11, `tests/items_tests.blood` 8 |
| All fast tests of the app | 51 of 51 |
| Broken copies, `tests/items_broken.sh` | 17 of 17 caught |
| `walk.sh` | 486 good, 4 not: the four that were known |
| `pair.sh` | 185 good, 0 not |
| `words.py` | 0 texts in no table |

Not run after the last small changes: `walk.sh` and `pair.sh` (the Files side's + menu, the strength line's language). The tag `slow` test was run only before our work.

## Folders (112-114), VaultViews.swift

| Row | Swift | Here |
|---|---|---|
| 112 | New Folder 146, sheet 885-932 (360 by 180 at least), Rename and Delete in the row's menu 810-819, question 97-108 and 591-601 | all three; a name that is taken is refused with the Swift's words; a deleted folder's files move up one level |
| 113 | `FileExplorer` 768-795, the way up 178-200, a search looks in every folder | built |
| 114 | `MoveToMenu` 824-836; dragging 840-882 | Move to is built, as a sheet. **Dragging is not**, nor moving a folder: the Swift has no menu for that either |

- Empty folders are kept in memory alone until something goes in, and are gone at lock, as in the Swift (AppModel.swift 2423-2429).
- STAND-INS: Rename, Delete and Move to are icons on the row and a sheet; in the Swift they are in the row's right-click menu, and a swipe (`system`).

## Health (208-211), HealthViews.swift

| Row | Swift | Here |
|---|---|---|
| 208 | the Mac's page 204-246, Reused and Weak opened 442-470, a login's lines 352-389, the logins with its password 394-413 | built |
| 209 | 228-251 | built, with Retire beside each |
| 210 | `ChangePasswordButton` 99-121 | the button is there. **It opens nothing yet**: opening a link is the `system` session's |
| 211 | BreachCheck.swift, Settings 473-485 | not begun: a request to Have I Been Pwned |

- The report is made beside the window after each change of the entries, one at a time. An older report is never shown for a newer vault: a login's page says nothing until the new one is there.
- The time to change them is 4 minutes a login by hand and 2 with an agent (HealthModel.swift 122-123).
- Left out: "Let an agent change them" (249-288). It is the agents' (rows 198 on), group D.
- A page draws at most 200 logins; the Swift draws them all.

## Passkeys (86-88)

- 88: VaultViews.swift 987-1016 and 1084-1094. Built: "Passkey stored" on the login it belongs to, the question, the removal, the mark in the list.
- 86 and 87 are the AutoFill extension's, another program: no screen of this app.

## Activity (212), VaultViews.swift 2033-2053

- The page shows the last 100 events, the core's lines and a member's asks (LoginAsks.swift 644-656), each with its device and time.
- **In part:** what is done in this app is not written into the activity yet, nor what was done while locked (`ActivityBox`). Times are in UTC until the system's time zone is joined.
- It opens by `.Items { msg: .Page { page: .Activity } }`. Its row belongs in Settings (group D).

## Passwords (72-74), VaultViews.swift 1240-1500

- 74 in part: the strength of what the generator makes is told, now in the person's language too. The Swift tells no strength of a typed password outside Health.
- The generator's choice is kept until the app ends; the Swift keeps it across launches (1268-1272).

## Looks

- Taken from the Swift by line: colours (`look.blood`), the sheet widths (360), the ten bullets, the ring, the texts.
- **Not from the Swift, because it does not say:** row heights (38, 46), the inset and the corners of a section. They are what the system's grouped form gives, so they need the Mac's reference pictures.
- Layout tests run at the six sizes of `app.walk.SIZES`: nothing cut off at the sides, the column at most 640 points and in the middle, the sheet inside the window. They do not yet compare with numbers measured on a Mac.

## Waiting for others

| What | Rows | From |
|---|---|---|
| Open a link | 210, 109, 69 | `system` |
| Right-click menu; a drag inside the window; a drop on it | 104, 111, 114 | `system` |
| An otpauth link opened on the Mac | 83 | `system` |
| Camera view, a code found in a photo, text and barcodes read from a photo | 76, 84, 90, 92, 93 | `shell` |
| Quick Look, image decoding, Photos, Continuity Camera | 98, 101, 105, 106, 110 | `shell` |
| The text view for notes, in a slot | 107-110 | `system` |
| Row "Activity" in Settings | 212 | group D |
