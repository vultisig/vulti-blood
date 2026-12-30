# The tests that search the memory: their limits, and what the old one hid

2026-12-30, Linux, compiler 0.0.23. The secret in these tests is 900 bytes with 60 marks in it. Every limit was "fewer than 20 marks more", which hid 18 pieces of a network's password
(mended by 4b9c4879). Now each is what a clean run has, and no more.

## What was still there

| Where | Before | What it was | Whole secret? | Now |
|---|---|---|---|---|
| A network's page, before its code is asked for | 3 pieces | 22 bytes in one piece, the first of the password, in the unused bytes of a style of the page | **yes, of a password of up to 22 bytes** | 0 |
| The same with the code shown, and after it | 5, then 6 | more copies of that same style | the same | 0 |
| An open note, after Lock | 5 to 7 in some runs, in most 0 | about 110 letters of the note in UTF-16, in the unused bytes of a job that was given back | a short note, yes | 0 |
| The wipes "what sign-in found" and "the codes the system lists" | 5 and 8 | the test's own: it made the secret and then the struct on the same stack | (the test's) | 0 |

**The page.** `item_title` packed the whole item, its secrets with it, for the core to read its title out of. It was called for each item's row and page, in each frame. So this was not the
Wi-Fi page's alone: keys, passphrases, cards. Now the title is taken as it is; an item without one is named from its fields that are not secret, and only a card from its number, after which the
stack is written over (`core/listing.blood`, `title_of`; `inbox` and `ssh` had copies of the same code). The page also copied each secret field to draw a mask for it, and no longer does. That
second copy was not seen to leave anything.

**The note.** `std.utf16` makes its units in a list of 1,024 on the stack and leaves them there. The job that saves the note was made on that stack next. `pictures` and `title_of` now write over the
stack (`core/note_text.blood`), and `opening` wipes the title it compares. It was there each time; mostly something else lay over it before the search came.

## The limits

`before`: with the page or the vault open. 40 runs of all five tests: 40 passed. Optimised (`--release`): one run, passed. All fast tests: 795 of 795.

| Test | Was | Is | Broken copy that fails |
|---|---|---|---|
| join code: the page | at least 60 | exactly 120, the vault's and the save's | the title is made of the whole item |
| join code: code shown; closed again | < before + 20 | <= before | the stack that made the code is left |
| join code: the item saved | < before + 20 | <= before | the item that was saved is left |
| join code: when that is written | <= before | <= 60 | none of its own |
| join code: after the next change | < 20 | 0 | the record that the save replaced is left |
| join code: closed | < 20 | 0 | none of its own: nothing is left to find by then |
| a note at Lock | < 20 | 0 | the open note's text is left; the records that the session has read are left |
| Wi-Fi scanned: in the form | 55 to 79 | exactly 60 | what was scanned is left |
| Wi-Fi scanned: given up | < 20 | 0 | the form is left |
| decoy: each switch | < before + 20 | <= before | the entries are left |
| decoy: closed | < 20 | 0 | none of its own: the same one fails earlier |
| 41 wipes | < 20 each | 0 each | a field of what was found is left |

`blood/ui_secure/app/limits_broken.py` makes the broken copies and runs them.

## What these tests cannot see

- A piece of 14 bytes or fewer, or one without a whole mark in it.
- A block that was given back unwiped and is used again before the search. Two broken copies stayed green for that (the replaced record's wipe, the saved note's), and were changed for ones that
  keep the secret. `freed.c` looks at each block as it is given back and does see them; it found the note's.
- A copy on the stack that nothing picks up. The title's old code, put back one function further in, stayed green.
- A Mac or Windows: these tests have not run there.

## On Blood 0.0.27

The proposed pins: compiler `vulti/targets-0.0.27` 0dda65b32, built here (SHA-256 `eb60a19b…538f`, as published), toolkit `vulti/ui-0.0.27` 2579547b5. Main as of 15:26 UTC with this branch.

**A third leak, seen on this version alone.** The decoy test failed in 12 of 40 runs: 8 bytes of a password, from its 9th on, in a list of the vault's entries that had been given back.
For the system's list of passkeys the core reads all entries into a list, wipes each one's texts and gives the list back. An entry without a passkey, a file or an item has in the bytes of that part
what lay on the stack when it was made, there a piece of the password read just before. No wipe of a text reaches that.

Mended with 0.0.27's `std.mem.wiping`, which zeroes what is given back: around each call of the core that goes through `app.call.answer`, and the end of an object (`app.call.end`), and where the app's own
lists of entries go. `core/given_back.blood` is that; on an older compiler, which cannot, it gives back as before, and `on_27/given_back.blood` stands in its place from 0.0.27 on.
The test's program, run by itself: something left in **31 of 100 runs before, 0 of 120 after**.

What ran on 0.0.27 with the mend, on Linux only:

| Check | Result |
|---|---|
| Fast tests | 814 of 814 with main as of 942288ecf; on 0.0.23, where the mend does nothing, 811 of 811 with the earlier main |
| The five memory tests, optimised build | passed, run twice with the mend, the second time with main as of 942288ecf |
| The five memory tests, ordinary build | before the mend 28 of 40 runs passed; with it 40 of 40, and 20 of 20 more with main as of 942288ecf |
| The walk through the app | 489 passed, 0 failed, with main as of 942288ecf |
| `steps.py` (114 steps, 12 secrets) | 0 left, with main as of 942288ecf |

**What it costs**, release builds, 10,000 logins, medians of 6 runs each, a shared machine: the first step of an unlock 148 ms before and 191 ms after; a cleared search 1.4 and 2.7 ms to the drawing;
saving a new login 769 and 843 ms until all is done; locking 139 and 152 ms. The second step of an unlock (1,229 and 1,180 ms) and opening a login did not get slower. Nothing else moved by more than 1 ms.

Not run: a Mac, Windows, a phone.

- The broken copy "the page's title is made of the whole item" stays green there: the piece it leaves is not picked up by this toolkit's styles. The other nine turn their test red.
- Still open: a short user name, 1 to 4 places, after a browser's request to a locked app (`leftovers.py`). Giving the list of jobs back zeroed did not change it, and is not in.
