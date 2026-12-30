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
- A Mac, Windows, or the toolkit for 0.0.27, whose styles are other ones: these tests have to run there again.
