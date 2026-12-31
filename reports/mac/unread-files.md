# Files that cannot be read for a moment

31 December 2026. Over main d1b196c4a.

`Disk.read` gives the same answer, none, for a file that is not there and for one that cannot be read. Where none leads to a write, a clearing or a
new beginning, a read that fails once loses what the file held. `Disk.checked_read` tells the two apart. This is every plain `read` of the app's own
files outside the tests, in `blood/ui_app`, and what was decided for it.

Rule: a file that cannot be read is refused, never taken for one that is not there. Whoever writes, clears or begins anew where there is none asks
`app.stored.sure_read`, or `checked_read` where a refusal is an answer of its own.

## Mended

| Where | What a failed read did | Now | Tried by a test |
|---|---|---|---|
| stored: `find`, `load`, `held_decoy`, `in_slot` | a slot counted as empty | refused, after both slots were looked for | yes |
| stored `newer_in_slot` | a vault being made went over another one's slot | refused | yes |
| devices `free_slot` | a rename took the slot for free | refused | yes |
| stored `set_main` | the vault counted as new here: notes, roster, relay and what came for the lock were cleared | refused, nothing cleared | yes |
| stored `remove_all` | said the main vault's file was gone | said to be there still | the question it asks (`no_main`), and folders below |
| beside `note_seen` | the roster's file written without members, codes and tags; news cleared | not written, nothing cleared | yes |
| beside `keep_empty_log` | an empty log over the log's copy | not written | yes |
| beside `take_records`, `merge_inbox_log` | records that came while locked written over, or removed at the second read | they stay | yes |
| lockbox `load`, `ensure` | a new, empty box over the lock's activity | the event is not recorded, the box stays | yes |
| boxes `keep`, `held` | the other devices' boxes written over | not kept this time, it comes again | yes |
| brought `store`, `refresh` | the number of the last package that was used was forgotten; the package that waits was deleted | not taken now, it waits | yes |
| relay `remember`, `take_lists`, `take_uses`, own uses | what is held for others, and what was used, written over or removed | not written | yes |
| inbox `is_members`, `carried` | a save that waits lost what its note says of it | it waits, and is passed to no device | yes |
| inbox list of saves taken in, `keep_copy` | the list written over; a save that is in the vault taken again | the list stays; the copy is offered again | yes |
| inbox `remember_keys` | the devices' keys written over | not written | yes |
| member `store`, `refresh` | a package counted as taken, was written over or was deleted | it waits | yes |
| member `accept_from` | an empty activity box over the one there | not written | no |
| joined `taken`, accounts `use_offer` | a membership counted as none, one's own vault as another's | refused | no, only `ship_surely` |
| adding `named`, flow `.PairBackup`, restore `receive_backup` | a device with a vault counted as one without | refused | no, only `no_main` |
| work `App.load` | the home offered a new vault | the home says that the storage could not be read | no |
| device_keys `vault_here` | the device counted as one without a vault | as one with | yes |
| ssh `keep`, `clear` | another home's keys written over; names said to be gone | not written; said to be there still | yes |
| fill `store`, locked `with_login` | an empty store for Get, written over the one there | refused; a save goes on without the store | yes |
| fill codes left for the app | written over, or removed unread | they stay | yes |
| devices `keep` | the other devices' answers written over | refused | yes |

"No" is code that needs the toolkit, or a package made by another device: written here, not compiled or not tried here.

## Left as they are

| Where | Why |
|---|---|
| stored `round`, `same_again` | the file is not written again in this round; nothing is lost |
| stored `drop_old` | the old name's slot stays beside the new one; nothing is lost |
| stored `UNOPENED`, `has_no_vault`, `main_one_device`, `has_main` | shown, or the careful answer. Where one of them led to a write, that place asks for sure now |
| places `put_new`; relay `NAME`, `FILE`; beside `LOG`, `NEWS`; alone_key `marked` | compared before the same bytes are written: they are written once more |
| beside `is_main`, `kept`, `held`, `news_notes`, `drop_inbox_log` | nothing is written, or less is said this time |
| quick `memo`, `there` | the store is made once more, with more uses of the key |
| quick `look` and `find_in`, fill `find_in` and `code_in`, browse, member `queued`, `names`, `updated`, blobs, inbox `items`, `listed`, `opened`, reminder | only shown or looked up: missing this time |
| member `prune`, `waits` | nothing is removed |
| auto, joined `hello`, ssh `load`, `open_share` | nothing is said or offered this time |
| accounts `offers`, `refresh` | the same package once more, which is refused as no newer |
| brought `mark`, `gone` | the number of the package just used is written in any case |
| own_keys | nothing is made then |
| `homes/number`, `homes/unread` | no files: the layers answer for them, and `checked_read` does not know them |
| layers (places, released, orbit_selection, accounts, patient), walk | pass the question on |

Two lose something small, and are left:

- fill `leave_code`: a code that comes back while the file cannot be read goes over older ones. Each lasts a minute, and not writing would lose the new one.
- d_help: a help tip that was put away may come back.

## Folders that cannot be listed, a copy's two files, and the backup written by itself

`Disk.checked_names` is to `names` what `checked_read` is to `read`; every layer of the disk has it. A folder that is not there has nothing in it.

| Where | Now | Tried by a test |
|---|---|---|
| stored `remove_all` ("Delete vault" from the decoy) | what can go goes; where a folder could not be listed, or a file is still there, it is said and not reported as done | yes |
| stored `prepare`, `round` | nothing is saved among slots that cannot be listed, and none is added | yes |
| stored `has_no_vault` | slots that cannot be listed may be a vault's | yes |
| inbox `keep_copy` | what is said of a copy is written before the copy; if either is not written both are taken back and the caller hears it | yes, at each place |
| backup `seal_over`, for the backup written by itself | a file that cannot be read now ends the run and the last backup stays; one that is not there is counted as missing, as before | yes; the screen's part, `write_auto`, not compiled here |

`places.even`, own_keys, member and the blobs' lists still ask `names`: nothing is removed or written over for an empty answer.

## The main vault's file that never reads again

At the first start that cannot read `main/vault.bin` the app says so, and notes it in `main/unread`. A start that reads it, or finds none, takes the note
away. Where a later start, two minutes or more after that first one, cannot read it either, the page that a missing key has is shown, with "Start anew on this device": it moves the old files aside
and deletes none. All of them go or none: on real Windows a file that another program held kept `main` where it was while `slots` went, so what went is put
back now (tried by a test on Linux, and by the Windows session on real x64 and arm64: with the main file held, with a slot held, and with
the file let go before the second try; the old vault opened again each time that it had stayed. Every byte was the same once the file
was free: 24 of 24 on both, red before). On a device with two vaults the message alone is shown, for the page would shut the other one off. The core's part is tried by a test; the page has tests in own_keys_tests, not run here.

## What the app's folder lies on goes away

A file under a drive or a home that has gone away answers "not found", as one that never was. `app.device.stands` tells them apart: the app's folder is
there, or the folder that it is made in is, as on a new device. With neither, a read, a list and a removal have failed, and nothing is written, so that no
new folder is made where the old one was. It is in `Folder`, which the layers of all platforms end in, and before the lock files of `places`.

Tried by a test on a real disk under Linux: the folder above is moved away with the vault open, and back. The Windows session asked real Windows, x64 and
arm64 (0.0.27): for a drive that never was, a disk detached while the program ran and a share that is not there, the root and its parent are both not found;
for an app's folder that is not made yet the parent is there.

Not told apart: an app's folder that was deleted by itself, or a drive that is mounted at the app's folder itself, looks like a new device. At its start on
Linux the app makes the folder above its own, where the account may.

## Found by the walks and in reading after them

The start of the app asks once for the main vault's file, and takes from that answer whether there is a vault and whether it could be read. While it cannot
be read, the files of the SSH agent stay, a save made while locked is refused with that reason, and it goes nowhere but to this device's own vault unless
the person chose otherwise. "Get shared logins" is refused while this device's membership cannot be read. The core's part is tried by tests; the rest has
a test in own_keys_tests, not run here.
