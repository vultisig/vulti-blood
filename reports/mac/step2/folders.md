# Step 2: names of folders and files

7 calls of vulti-ffi's `list_model.rs` over `blood/list_model` (at 3f6bfc16): `foldersInOrder`, `foldersInside`, `folderMoved`, `folderNamed`, `fileType`, `fileSize`,
`titleLetter`. `mac/blood-ffi/folders.blood`, `schema/6-folders.toml`, `broken/folders.txt`, `mac/differential/src/folders.rs`. Swift generated, never compiled.

`mac/differential/run.sh 1 folders`: 70,400 cases for each of seeds 1 and 2, on Blood's own back end and on clang, some 15,240 damaged arguments a run: **0 wrong, 0 traps.**
9 of 9 broken copies caught, at least one a call. Deepest stack 14 KiB of 512.

- `folderNamed`'s `same` goes over as a frame, so that none and an empty name stay two things, as in the Rust.
- Not here: the calls of `EntryIndex`. It is an object, and comes with the handles.
- Not checked: speed, arm64, memory left behind (folder and file names).

For the owner: a folder may be named with an invisible character alone (U+200B), as `../older/list_model.md` says.
