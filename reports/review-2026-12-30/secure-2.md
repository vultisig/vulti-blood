# Secrets, second look: what main got after c513f7a1, and the phones' toolkit

Branch `vulti-wip/review-secure`, with main d550741f in it. Linux only: no Mac, no phone, no PC with Windows. Test vaults only.

## Read

- In full: the changes of `linux/`, `windows/ui_shell`, `android/` (Blood and Java), `ios/ui_shell` (`entry.blood`, `main.m`, `workspace.sh`), `blood/net`;
  of `blood/ui_app`: `state`, `work`, `groups`, `core/patient`, and the screens for pictures, files, scans, notes, browsers, ways in, fields.
- By search alone (secrets, copies, logs, disk): the lists, menus, folders, help and look of `blood/ui_app/screens`.
- What came after b2dcff01 (files between devices, a second vault, messages in pieces, the card's face, the network's code on its page): `core`, `flow`,
  `state`, `work`, `vaults`, `card_face` in full; of the other screens and `ios/` the changed lines that touch a secret, the disk, the clipboard or a log.
- Not read: `mac/`, `web-demo/`, and tests.

**Two things in them show what they should not** (below: a decoy's foot, a network's code). What else was mended is older.

## Found and mended

| | Where | State |
|---|---|---|
| The network's identity lay in an open file | Linux, Android (Windows: its own session) | in each platform's own store: `production/doors.md`, last section |
| A revealed password stayed as text, and as the picture of its line, in the text cache after it was hidden | Android toolkit | vultisig/blood `vulti/phone-forget-0.0.25` |
| At a lock the words of earlier frames stayed in the host's text caches: the app asks for them to go, and the phones' hosts did nothing | Android and iOS toolkit | the same branch; the iOS half is not compiled |
| The bytes behind a QR code went back to the allocator as they were. Now with every frame, since a network's code is on its page | `core/qr.blood` | 13 places before (`steps.py`, a pattern of its own), 0 after |
| A card's digits, in the blocks that a growing text left behind | `last_four` | read, not measured: the search looks for whole numbers |

## Looked at in the Android toolkit, and as it should be

- What is typed and pasted: the array that Java made is overwritten once Blood has it (`view_event`), so is a copy to the clipboard, and the text that
  is put together with the icons (`vk_prepare_text`).
- The clipboard: marked as sensitive, cleared after its time and at a lock, only while it is still ours. Android gives an app in the background no look at it.
- A secret field: a password keyboard with no learning; a composition is dropped (`Scene`, not the keyboard); a reader gets no text of it.
- `FLAG_SECURE` on the app's windows, but not in a build that can be debugged.

## Open, small

- A Java `String` cannot be overwritten: what the keyboard sends, and what is drawn or measured, stays until the collector has run. So does the last line that was drawn,
  in one scratch bitmap.
- Two fields of the same kind, one after the other: the keyboard is not started anew between them, so a word that it still composes could land in the second one.
- `deleteSurroundingText` presses Delete as often as the keyboard asks, without a limit.

## The two-vault Home and the files between devices (55191fde, f23f4254, 1101dbe5)

- **A tell, mended:** with the decoy open, the list's foot said "Files 2/7" and a device's name while the vault's devices sent one another files, and the
  screen stayed awake. Those are never the decoy's own. Test red before (`attachment_tests`).
- **`main/file-ids`, a tell on the disk, mended.** I first judged by reading that it told nothing new. That was wrong, and a run shows it (`ui_secure/app/files_tell.py`: a
  file in the vault, in its decoy, in both, in neither, each opened by either name): with a file in the decoy alone the list said "none" beside the file on the screen, which
  proves the decoy. The list is now kept in memory from when the vault was last open, and never written; one that is there goes at any unlock. 8 of 8 cases
  had it before, 0 after. The price: a device that was restarted and not opened since offers no files by itself; an open one still asks it for what it lacks.
- **`blob_have` of a locked device** goes only over a link whose key is in the vault's own roster: not to members, not to who shares. It lists ids of sealed
  files. A locked device now fetches what such a device names, up to 4,096 files: one of the vault's own devices, taken over, could fill the disk.
- **Two vaults:** a change begins only from the locked home, with no job, save, link or panel left; so Lock is always before it. `active-vault` and `home.json` say
  which home is in front and its colour, nothing of a decoy.
- **The card's face:** to a reader the holder, the date and the last four digits; the number and CVV are secret text.
- **To mend, by the screens' session:** the page of a network shows its join code at once since 31db50a2, with the password masked above it. It is to be
  covered until the person asks.

## What the searches see of the stack

A search that runs on the stack it looks at writes over what lies just below its caller.

- **The pictures' probe did that**, and looked at 96 KiB alone; its "0 on the stack" of this morning showed nothing. Now each call runs in a process and on a
  stack of its own, read from outside, for two pictures of one size; what differs is the picture's. The marked codecs leave 1 to 32 bytes (lengths), the plain
  ones 4 to 14,609. A copy without the wipe of the stack is caught in 12 of 14 calls; the two others fail early, and plain ones leave 4 bytes there.
- **`leftovers.py`, and `steps.py` for what stays after a step,** read a process that waits, from outside, with all its stacks. They write over nothing. But
  the app has gone on by then: what they do not find on a stack may have been there a moment before.
- **`steps.py`, "freed" and "inline",** look from inside at each call of the allocator: at the block, and at the frames above, which are still in use. They say
  nothing of what a call that has ended leaves below. For the core that is the residue programs' to say.
- **`linux/dumps.py`** looks at files, not at memory.

## The username that stays after Lock

- **Everyday use, 6 places:** in the toolkit's tables of the last two frames, inside `Style`. What lay on the stack where a style was made stays in the bytes of
  its parts that are not there, and goes along with each copy; rows behind those of now keep it. Mended on vultisig/blood
  `vulti/forget-styles-0.0.27`: at a lock those tables get new blocks and the old ones are zeroed. Red before (3 of 3 planted copies), 115 toolkit tests green. The first version trapped as a window closed
  (`pkg/ui/app`, 51 tests, not run by me); the toolkit's session mended that, and what counts is in `vulti/ui-0.0.27` 518400d1d. In the app on
  Blood 0.0.27: 6 places before, none after, in all everyday cases.
- **After a browser's request to a locked app, 1 to 10 places:** the emptied places of the lists of jobs (`hand_out`, `system.begin`). Not mended. With 0.0.27: those
  lists made anew under `std.mem.wiping` once the app is locked and idle. It costs a few small allocations at a lock, nothing while the app is used.
- **The file's name was none of the app's:** the test's own list of a folder. The search leaves it out now, and allows no other.

## 194 copies of a network's password on Blood 0.0.27

`wipe_copies_tests`, "a network's join code", allows 139. Not copies: pieces of the password in the unused bytes of `Style`, in the same four tables. The function that
made the code left them on the stack, and the styles made there next picked them up. It is 0.0.27's toolkit that shows it (its `Style` is larger); it was ours to leave. The stack is written over
now once a code is made (`qr.encode`, `wifi_code`). The test passes on 0.0.27; the app there: 489 of 489 lines, 114 steps with nothing freed as it was.

## Run, on this branch with main d550741f in it (Linux, Blood 0.0.23)

| | |
|---|---|
| The walk; two and three devices | 489 of 489 lines; 185 and 174, none failed |
| `steps.py`: 114 steps, 12 secrets | 0 freed as they are, 0 pages that leave more |
| `leftovers.py` | after Lock no password, key, code, card number, note or file name; **a username in up to 10 places** (below) |
| `onlooker.py`: 8,432 values on the disk | 0 tell the vault from its decoy; the new `main/file-ids` is among what it reads |
| The app's fast tests | 773 of 773 |
| `checks/linux/identity.py` | 6 of 6; the app before: 2 fail |
