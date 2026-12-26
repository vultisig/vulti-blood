# The Mac app on the Blood core: where it stands

**An experiment. Nothing ships, no cryptographer has read the code that joins the ports, and no Swift was ever compiled.** Linux x86-64 only.

69 functions of vulti-ffi and the 4 methods of `LoginImport` are answered by one Blood library of 75 exports (`mac/blood-ffi`), each compared with vulti-ffi at
`3f6bfc16`, on two seeds and two back ends: 0 wrong, 0 traps. Of the 294 calls the app makes that leaves some 220.

| Group | Calls | Cases, two seeds, one back end | Broken copies | Report |
|---|---|---|---|---|
| slice: passwords, codes, health | 11 | 522,438 | 13 of 13 | `first-pass.md` |
| entries: labels, second factors, uses | 14 | 240,232 | 17 of 17 | `step2/entries.md` |
| files: sealing, sites, a backup's length | 16 | 565,000 | 25 of 25 | `step2/files.md` |
| items: typed items, ID scans, gallery | 14 | 452,193 | 20 of 20 | `step2/items.md` |
| folders: names of folders and files | 7 | 140,800 | 9 of 9 | `step2/folders.md` |
| imports: logins from a file, a new login | 11 | 248,835 | 17 of 17 | `step2/imports.md` |

Not done of step 2: authenticator exports (`parseCodeExport` and its like), `loginsCsv`: they wait for `code_import` and `csv`.

**Older ports at `3f6bfc16`:** totp, health, usage, login_page, password_import, list_model, and the Public Suffix List (`older/`). Still being checked: code_import, item, csv, merge,
picture, picture_key, picture_gallery.

**Next:** step 4 on `std.hot` handles (decision 22): unlock, setup and reshare, emergency, co-signers, SSH.
