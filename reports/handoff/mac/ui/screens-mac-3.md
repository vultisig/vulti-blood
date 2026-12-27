# The real Blood app looked at (queue entry 69(a), and the hand-free pictures of 73)

2026-12-27, 14:36 to 14:51 +04, the Mac session. Apple M5 Max, macOS 26.6, Xcode 27.2. vulti-blood main `ba87df64`, toolkit `d07d9792` (`vulti/ui-motion`, holds
`c5cf4a80` whole), unedited. The fork's Blood 0.0.23 (`#a6b7e1c4`). **Nothing had to be mended to build.** One device, test folders only. Not committed.

## Outcome

| Asked | Answer |
|---|---|
| Get on the locked home shows what is typed | **Yes**, and a gold caret |
| Get's button while it cannot be pressed keeps its pale capsule | **Yes**, with the field empty and after a find |
| The round Add button shows its plus | **Yes**, on the locked home and over the list |
| "Shared" stands once on an entry's page | **Yes**; the switch goes on and off |
| Get finds a login while locked, with no Touch ID question | **Yes**, with the test folder's software key |
| Settings is one sheet over a dimmed list | **Yes** |
| The delete alert | **Yes**: "Delete amber.example?", Cancel and Delete as capsules, 260 by 89 (Swift: 260 by 96) |
| Editing is a sheet, as in the Swift app | **Yes** |
| A file found by Get says "Unlock to open" | **Yes**. After unlocking one lands on the list, **not on the file** |
| The walks over a test folder | create 56 ok, login 57 ok, items 75 ok, **0 FAIL** |

No permission question was seen.

## What was looked at, and how

- **A copy under a name of its own, "Vulti Blood Look"**, not the bundle with the app's real name. The owner's copy of this morning (pid 20016) was running and holds that name's folder and keychain items.
  `screens-mac-3/look.diff` is the whole change: names, no tailcat, no public relay, a test Bonjour type, any port, and `screen_share_private: false`, without which no picture of the window can be taken.
  Signed and checked by `bundle.sh --screens`: five of five checks yes.
- It ran over a test folder made with the repo's walks. **So the bundle over a real vault behind Touch ID was not looked at.**
- `workspace.sh` still pins `4b4cde86`. The app was built with `UI_REV=d07d9792` in its place.
- Pictures are of that window alone and stay in scratch. The reference is the Swift app's pictures in `reference/`, not the running app.

## Beside the Swift app: what still differs

By eye. The test folder's "software key" line pushes all 16 pt down; the real app has no such line.

| Where | Difference |
|---|---|
| Toolbar | icons smaller and paler, the inbox one smallest; no magnifier in Search; the field reaches nearly to the window's edge; Edit and Open site have no capsules |
| Get on the locked home | no magnifier, no clear button, no thick focus ring; the found card is grey, not peach, with rows of one line |
| Backup banner | on peach, its buttons without capsules |
| Entry's page | the Notes box and the "Added" line have no space above and below |
| Settings | the Safari row has a "Settings" button where the Swift has help; Brave stands on a line of its own; no separators |
| Edit form | opens with no field in focus (Swift: Site, all selected); the label picker has no chevron |
| Everywhere | segmented controls on a white ground; no shadows, no glass |

- **Words:** "Also used on 1 other logins".
- **While a sheet is open** the "software key" strip is not dimmed. Test folders only.
- **For a screen reader** Get's button is 80 by 18 while the field is empty or after a find, and 96 by 60 after typing. It should be one size.

## Limits, and what was not run

- Pressing Delete through accessibility while it was scrolled out of sight answered 0 and did nothing. Scrolled into sight first, it opened the alert.
- One walk's last lines say FAIL: my own small script, which pressed Lock with a file's page still open. The file was saved.
- Not run: Add vault and a second device in the real bundle.

## Needs the owner

1. The real bundle over the test vault, unlocked with Touch ID: the list, an entry, Settings.
2. A revealed password copied by hand and pasted elsewhere (`secure-mac-3.md`).

`screens-mac-3/`: the two diffs, the three walks, the bundle's checks. SCRATCH, DEV and HOME stand for local paths.
