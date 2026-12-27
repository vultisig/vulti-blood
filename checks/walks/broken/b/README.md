# Twenty faults in the pages for items, codes, files, notes and health

Each patch breaks one thing a person would see, and the app still builds. For the walks: a model that says nothing here is blind to that kind.

```sh
git apply checks/walks/broken/b/01-count-weak.patch                        # from the top of the repository
sed 's#blood/ui_app/#app/#g' 01-count-weak.patch | patch -p1 -d <workspace>   # in a workspace that is made already
```

"The app's own test" is the one of `blood/ui_app/tests` that fails with it, run on Linux on 27 December 2026; "(new)": there was none until this list was made.
"The model" is what I read in `walker/` at `d5ac598f`, not tried: "no": the walk comes there and the model does not look; "no page": no walk came to where it shows.

| Patch | Kind | What a person sees | The app's own test | The model | What it would take |
|---|---|---|---|---|---|
| `01-count-weak` | a wrong count | Password health says one weak login more than it lists | health: the counts | no | health |
| `02-count-folder` | a wrong count | a folder's row counts one item more than the folder has | folders: in and out | no page | a folder with something in it |
| `03-count-codes` | a wrong count | Import codes says that it brought in one more than it did | import codes | no page | import of codes: it needs a picture or a file |
| `04-list-stale` | a stale row | a save is in the vault, and the list shows what was before until something else fills it | two of held_tests, and one more | no | the list: compare its rows with the entries |
| `05-health-stale` | a stale page | Password health is of the vault as it was when it was first looked at | a login's page | no | health |
| `06-code-shown-late` | a code for the wrong time | in the second half of each minute the page shows the code that has just ended | rest_tests: one picture | no | a login with a setup key, read at two times |
| `07-code-copied-late` | a code for the wrong time | Copy gives the code before the one that is shown | a login's code (new) | no | the same, and what Copy gave |
| `08-file-blob-stays` | a file not removed | a file is deleted, and its sealed bytes stay on the disk | files: an edit | no page | a file: `panel/any` for the stand-in, then the blobs on the disk against the entries |
| `09-photos-stay` | a file not removed | a card is deleted, and its photos stay among the files | a card's photos | no page | a card with photos: `panel/image` |
| `10-note-twice` | saved twice | each save of a new note makes another note | a new note, and two more | maybe | a note typed, left, and counted |
| `11-note-empty-stays` | not removed | a note whose text was taken out stays, empty | a new note | no | a note emptied and left: gone |
| `12-note-last-words` | lost at the end | what was typed in the last second and a half before the note is left is gone | a new note, and two more | no | a note typed and left at once: its text is owed, as a password is |
| `13-item-last-field` | a field lost | the last field of an item (a card's PIN) is never saved | three, on item forms | no | each field of `item` read back |
| `14-past-password` | the wrong value | Copy and Reveal of an older past password give the newest one | past passwords (new) | no | Copy or Reveal of `past:N` |
| `15-file-moved-to-top` | the wrong place | a file that is moved to a folder lands at the top | a file dragged onto a folder, and two more | no page | a file |
| `16-note-not-moved` | a change that is none | Move to does nothing for a note, but its time of change goes on | a note goes where Move to says (new) | no page | Move to, and where the note was to go |
| `17-restore-nothing` | a change that is none | Restore leaves the login retired | the same (new) | no | Restore: the same |
| `18-code-not-removed` | not removed | Remove code and Save: the code is still there | a login's code (new) | no | Remove code, Save |
| `19-delete-neighbour` | the wrong one | Delete takes the entry before the one whose page it is | files: an edit, and one on notes | no | the step Delete allows any entry to go: only the one in `meant` may |
| `20-note-after-lock` | a secret after Lock | a note that was left or open at Lock stays in the memory of the locked app | a note at Lock (new) | no | a note's text with MARK, then Lock: search the memory, or `s.items.note` |

## Which of these pages no walk reaches

From the states that 77 walks named (23,116 steps; one, two and three devices, with faults of disk and network), at the same commit.

- **Never:** a file's page and form, the pictures, a card's or an ID's photos, a CSV or a code from a picture (the panels' stand-in is given no file: write `panel/any`, `panel/image`, `panel/codes`
  and `files/<name>`); a new folder, a folder's rename and deletion, Move to; the page of reused and of weak passwords, "same password as"; Activity; Remove a passkey (there is none:
  another device or the browser makes it); "Add code to" (a setup link opened from outside: `app.setup_link`); half a code from the other device, and a member's ask for one.
- **The empty page alone:** Import codes; a new note, whose text is no field of `Walk.fields`, so nothing is typed in it but what the bar's buttons put there.
- **Reached:** the list, a login, a card, an ID, a network with its QR code, a secret key and their forms, the setup key's sheet, the generator, Password health, Delete.
- A row's menu by the right button is not in the tree: `.Row` messages (`screens/d_rowmenu.blood`) stand for it.
