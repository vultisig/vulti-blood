# Secret fields, posted events, and what is left after Lock (queue entries 33 and 30)

2026-12-27, 08:59 to 09:16 +04, the Mac session. Apple M5 Max, macOS 26.6. vulti-blood main at `afe18832`, nothing of it mended.
Toolkit: `vulti/ui-all` at `5ae75d24` (it holds `d494b014`), unchanged. Blood: the fork's 0.0.23 (`#a6b7e1c4`), std store built from
the same toolkit commit. Test texts and test vaults only. NOT pushed.

## Outcome

- **`probe.sh check` as written, twice: 46 `PASS`, 0 `FAIL`, "all passed", exit 0.** The script's `grep` limit is mended on main.
- **Posted events: the toolkit's field and `NSSecureTextField` end up the same in 11 of 13 cases.** In the other two **the
  toolkit's field drops a character without a sign**: an emoji posted as two events, and U+F8FF.
- **After Lock, the Swift test build still holds the whole password and the whole note**, 1 copy each after 25 s, in 4 of 4 runs.
  That build has the core of attempt 3, older than the core's later mends.
- **After Lock, the Blood app's walk (no window) holds 0 copies of the password, the note and five other secrets**, in 5 of 5 cases.
- **After Lock, the toolkit's probe holds 0 copies of the secret when keys come one at a time.** When a program posts the whole
  text in ONE event, 1 whole UTF-16 copy stays on a stack, for 25 s at least.
- `left.c` compiled and worked on macOS unmended. **sudo asks for a password here and was not used**; see "How it was read".

## Entry 33, step 1

| | |
|---|---|
| clang on `shell_mac.m`, `a11y_mac.m`, `metal_mac.m` | no output |
| Second test command (secret, measure, guard, window host, trap) | 73 of 73 |
| First test command (`mac_smoke_tests`, `mac_shell_tests`) | **35 of 37** |
| `probe.sh check`, two runs | 46 and 0, 46 and 0 |
| 300 letters at once | 2519 and 2502 ms (before: 2501 to 2516), so still about a frame a letter |
| `uisec` as built | 1,693,842 bytes (before: 1,594,834) |

The two failures are both in `mac_smoke_tests` (lines 26 and 79, a clang call that ends with 1). `system-mac-4.md` reports two
failures there with this toolkit commit, from a missing import in the test program `smoke_mac.m`. I did not repeat its mend.

## Entry 33, part 5: the same posted events into both fields

`post.m` posts as `screens-mac/drv.m` does (`CGEventPostToPid`, to my own two programs only). `field.m` is a window with an
`NSSecureTextField`. The fields were tried one after the other. Lengths are characters / UTF-8 bytes.

| Text | How posted | Posted | Toolkit's field | `NSSecureTextField` |
|---|---|---:|---:|---:|
| 12 ASCII | key code 0, one event a UTF-16 unit (`drv.m`) | 12 / 12 | 12 / 12 | 12 / 12 |
| 12 ASCII | the real key codes | 12 / 12 | 12 / 12 | 12 / 12 |
| 12 ASCII | one event for all | 12 / 12 | 12 / 12 | 12 / 12 |
| 20 ASCII | one event for all | 20 / 20 | 20 / 20 | 20 / 20 |
| twelve `a` | a unit each | 12 / 12 | 12 / 12 | 12 / 12 |
| accents and symbols | a unit each | 9 / 17 | 9 / 17 | 9 / 17 |
| accents and symbols | a character each | 9 / 17 | 9 / 17 | 9 / 17 |
| `e` and a combining accent | a unit each | 9 / 11 | 9 / 11 | 9 / 11 |
| `e` and a combining accent | a character each | 9 / 11 | 9 / 11 | 9 / 11 |
| with an emoji | a character each | 10 / 13 | 10 / 13 | 10 / 13 |
| **with an emoji** | **a unit each** (tried twice) | 10 / 13 | **9 / 9** | 10 / 13 |
| **with U+F8FF** (the Apple sign) | a unit each | 10 / 12 | **9 / 9** | 10 / 12 |
| Cmd+A, Delete | | 0 | 0 | 0 |

- `NSSecureTextField` said each time that it holds exactly the posted text. For the toolkit's field the memory search found every
  piece of the posted text in the cases with equal lengths. So the row of `a` (finding 3 of `screens-mac.md`) is gone.
- **Cause, by reading:** `mac_units_utf8` in `pkg/ui/mac/secret_mac.h` leaves out every unit from D800 to F8FF that is not half of a
  pair within one event. A pair that comes in two events is lost, and so is the private-use area, where U+F8FF is.
- **What it means:** a password with such a character is stored one character short, and nothing says so. The function also serves
  real keys, so Option+Shift+K, which types U+F8FF on Apple's layouts, should be lost too. That was not tried.

## Entry 30: known texts left after Lock

UTF-8 / UTF-16 copies, by `left`, in all memory the program can write. The password has 17 characters, the note 14, the user name 16.

**The Swift test build** (`a3/pr`, id `org.vulti.blood.second`, one login). "Looked at": its page, Reveal, Edit, Cancel.

| Run | Text | Open | 2 s after Lock | 25 s after Lock |
|---|---|---:|---:|---:|
| Only opened, 1st / 2nd run | password | 2/0, 2/0 | **1/0, 2/0** | **1/0, 1/0** |
| | note | 2/0, 2/0 | **1/0, 2/0** | **1/0, 1/0** |
| | user name | 13/0, 13/0 | 7/0, 10/0 | 7/0, 7/0 |
| Looked at, 1st / 2nd run | password | 4/0, 4/0 | **1/0, 1/0** | **1/0, 1/0** |
| | note | 2/2, 2/2 | **1/0, 1/0** | **1/0, 1/0** |
| | user name | 15/0, 15/0 | 7/0, 7/0 | 7/0, 7/0 |

- All are in heap memory (kind 2, `MALLOC_SMALL`). Whether a copy is in a live or a freed block, and whether it is Swift's or the
  core's, was not looked into. This build's core is attempt 3's; `core-from-main.md` found that newer cores leave less.
- The scripts of the searched runs hold neither text. The probe itself keeps "host|user name" for each row of the list, so **some of
  the user name's copies are the probe's own**, not the app's.

**The Blood app, `walk`, with no window and no bundle** (built from main, `leftovers.py` with `left` in the place of `/proc`).
Before it, `walk.sh` went 489 lines well and 0 not. Held open, the search found every text it looks for.

| After Lock | password, note, card, key, its passphrase, code's secret, file | user name | file name |
|---|---:|---:|---:|
| only opened | 0 each | 0 | 1 |
| page, Reveal, form | 0 each | 3 | 1 |
| and copied | 0 each | 4 | 2 |
| a login saved again | 0 each | 2 | 1 |
| locked right after Save | 0 each | 2 | 1 |

`leftovers.py` ends with 0; the user name and file name are within what it calls known.

**The toolkit's secure probe in its window**, searched from outside:

| Run | Text | Held | 2 s after Lock | 25 s after Lock |
|---|---|---:|---:|---:|
| Typed key by key, two runs | secret | 1/0 | **0/0** | **0/0** |
| The same, revealed and shown | secret | 1/0 | **0/0** | **0/0** |
| A note's text, revealed and shown | secret | 1/0 | **0/0** | **0/0** |
| One event for the whole text | secret | 1/2 | **0/1** | **0/1** |

- The last row's copy is on a stack (kind 30). `secure.md` names it as a known limit: such an event's text is a string of the system's.
  The toolkit's own buffers there are wiped, by reading. New is that it outlives Lock on the stack.
- The plain field Name keeps its text, 10 to 12 copies: this probe's Lock does not empty it.
- Beside it: an `NSSecureTextField` typed into and then emptied by hand still had 2 whole UTF-16 copies one second later (one try).

**These tables are not a like-for-like race:** the Swift app ran with its window and an older core, the Blood app without a window.

## How it was read

- Without sudo, `left` reads a program that carries the entitlement `get-task-allow`. So **copies** of the three programs, all started by
  me, were signed again ad hoc with that one entitlement; their code is the same. macOS asked nothing.
- `left` was not tried on a program without it, since macOS may then show a password window.
- `left.c` as written gave right counts on a test window. `left_c.diff` adds three things in a scratch copy: a page-by-page retry
  where a block cannot be read, how much could not be read (0 KiB every time), and the kind of memory of each hit.
- `leftovers_mac.diff` makes `leftovers.py` run on a Mac. Both diffs are offers for main.

## Not run

- **The Blood app in its window**: queue entry 34 forbids the bundle, and I had no proof that a window without one keeps to its own folder.
- The Swift build on the newest core, and the Swift app worked by a person's mouse.
- Step 13 (long list with VoiceOver), section 3, and part 5's "with a person".

## Needs the owner

1. Step 13: turn VoiceOver on and scroll a long list; as smooth as before, nothing missing?
2. Part 5: a password manager's "type" command, Option+E then E by hand, one layout that is not Latin; and Option+Shift+K.
3. Only if you want programs searched that were not signed again (a test build, never the real app):
   `sudo SCRATCH/mac3/e33/left/left <pid> "<path of its program>" < SCRATCH/mac3/e33/left/texts`

## Left on this Mac

My programs have ended; the test vaults and key pictures are deleted. The signed Vulti Blood app was left alone. The clipboard was not
written; once I piped it into a byte count whose result was thrown away, a slip. Raw output and sources: `secure-mac-2/`.
