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

The proposed pins: compiler `vulti/targets-0.0.27` 0dda65b32, built here (SHA-256 `eb60a19b…538f`, as published), toolkit `vulti/ui-0.0.27` 2579547b5. All of it on Linux.

**A third leak, seen on this version alone.** The decoy test failed in 12 of 40 runs: 8 bytes of a password, from its 9th on, in a list of the vault's entries that had been given back.
For the system's list of passkeys the core reads all entries into a list, wipes each one's texts and gives the list back. An entry without a passkey, a file or an item has in the bytes of that part
what lay on the stack when it was made. No wipe of a text reaches that.

**It was there every time.** The test sees it only when nothing has used the block again. `blood/ui_secure/app/pieces.py` looks at each block as it is given back, for any 8 bytes of the tests' passwords:
without the mend 80 of 80 runs give the piece back, all at that one place (`identities_`), and the open note's test does too. With it: none in the four tests. Blood's cache of blocks has to be on for that,
as it is in the app; `freed.c` turned it off until now, and saw nothing.

**Only in ordinary builds.** All of this is of builds without the optimiser. In an optimised one, which is what ships, `pieces.py --release` finds nothing even without any mend, in the app and in the core's library
(`mac/blood-ffi/freed/pieces.sh`, 0.0.23 and 0.0.27). What is wrong is in the source, and the optimiser's choices hide it.

**The mend at its source.** The core's reader of an entry (`mac/blood-ffi/wire.blood`) took two absent texts as `optional_text` gave them back, with what the stack had in their unused bytes: the password had just been read there.
Now they are set only when they are there. That alone gives 0 places in `pieces.py`, needs nothing of the compiler, and so holds for 0.0.23, for wasm and for the library too.

**Beside it, on 0.0.27.** `std.mem.wiping` zeroes what is given back. It is used for lists of entries alone, where they are wiped already: `mac.wire.wipe_all`, sync's two, and the app's own
(`core/given_back.blood`). `on_27/lists.py` puts it into the workspace's copy of the core, so the core's own files are as they were. A first mend had it around every call of the core, and cost 40 ms at each unlock:
that zeroed the log too, which is still encrypted then.

Fast tests, `pieces.py`, the walk, `steps.py` and `leftovers.py` ran on the last state, 41d811ea6; the 20 runs and the broken copies before the last merges of main.

| Check, on 0.0.27 with the mend | Result |
|---|---|
| Fast tests | 818 of 818 (0.0.23, where the mend does nothing: 815 of 815, before the last merge of main and that of the list of jobs) |
| The five memory tests | 20 of 20 runs, ordinary build; 1 of 1 optimised |
| `pieces.py` | 0 places in 4 tests; without the mend 2 of them fail |
| `limits_broken.py` | 10 of 10 broken copies are seen |
| The walk through the app | 489 passed, 0 failed |
| `steps.py` (114 steps, 12 secrets) | 0 left |

**The page's title.** The broken copy "made of the whole item" stayed green on 0.0.27. The piece is left on the stack there too; that toolkit's styles do not carry it along, and the search's own room lay over it.
A test of its own now looks at the stack itself ("the title of an item leaves nothing of its password, on the stack either"), and that copy fails it on both versions.

**A user name after a browser's request to a locked app** was in 1 to 4 places: `clone` of a text of up to 23 bytes lies in the struct, and each move leaves it. They have blocks of their own now, and are wiped with the passwords.
`leftovers.py`: 0 after find, save, edit and code. After a query 2, on purpose: the half of the login's code is held for a minute with the name, in case the page uses it. 0 after that minute.

**A file's name, in 4 of 96 runs after Lock.** Found by `leftovers.py` in the last run, and older than this branch: `App.hand_out` gave the list of jobs back with what the jobs taken out of it had left there. It goes back
zeroed on 0.0.27: `freed.c` finds 0 places with that name in that walk (1 before), and 0 of 144 runs have it. Since then a job's file has its texts in blocks of their own, which the job wipes: 0 of 96 runs on 0.0.23, and 0 of 96 on 0.0.27.

**What it costs.** Medians of 9 runs, release builds, 10,000 logins, ms, one shared Linux machine, before that last change. "Settled": nothing left to do on any thread.

| Step | 0.0.23 | 0.0.27, no mend | with it |
|---|--:|--:|--:|
| unlock 1, settled | 151 | 151 | 151 |
| unlock 1+2, list drawn | 1295 | 1303 | 1275 |
| search cleared, drawn | 1.5 | 1.4 | 1.4 |
| login opened, settled | 717 | 680 | 652 |
| new login saved, settled | 723 | 694 | 704 |
| lock, settled | 28 | 27 | 27 |

Lists of entries are zeroed at the cost of a few ms. Won back by asking for the log and the vault's contents with room for them at once: a room too small was asked for again four times as large, and zeroed and wiped as a whole.

The released app was timed on a Mac (Apple M5 Max, `reports/handoff/mac/baseline-mac.md` and `baseline-mac-2.md`), from source 3f6bfc16, which is not exactly 26.9, with a real window; so was ours on 0.0.23, without one.
At 10,000 logins, released app and ours: unlock 1 268 and 38 ms; unlock 1+2 5,414 and 338; search cleared 122 and 0.7; a save until idle 2,759 and 396; lock 90 (drawn) and 36 (settled). The mend has not been timed there.

**Which builds have it.** The mend at its source: all, the core's library too. The zeroed lists: all that begin with `blood/ui_app/workspace.sh`, on 0.0.27; on wasm `std.mem.wiping` does nothing.

Not run: a Mac, Windows, a phone.
