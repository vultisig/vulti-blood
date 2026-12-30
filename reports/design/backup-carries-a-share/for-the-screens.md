# A one-device vault without a code: what the screens build on

Decisions 81 and 83. The order of the screens is the table in `../backup-carries-a-share.md`, "As decided", section 1. The core
half is on `vulti-wip/backup-d`; it must not land without the screens, since today's screens would still print a code for a
vault that says it has none. Vaults on two or three devices, their emergency key, and a phone with a watch: unchanged.

## The calls

A fault is `app.call.Fault { tag, why }`; `App.restore_said` and `App.backup_said` turn it into a sentence. "Written": what is on the
disk after a refusal.

| Where | Call | How it fails, and what is written then |
|---|---|---|
| New vault | `app.keys.alone(name, slot, decoy_slot, now)`, as before; now also fills `sealed_code` | as before: `BROKEN "no random bytes"`; nothing written |
| | `Alone.commit(now)`, after the picture was read back | `BROKEN "not written"`: the disk. No vault, or a whole one with its box (tried at every write) |
| New key | `app.renew.reshare(a, b)`, now also `Made.sealed_code`, which goes into `s.alone.sealed_code` (done) | `OTHER "same share"`, `OTHER "vault key"`; nothing written |
| | `Stored.new_keys_boxed(share, roster, [], false, s.alone.sealed_code, s.now)` (done in `commit_new_keys`; in a decoy `new_key_in_decoy`) | `BROKEN "not written"`: the old picture still opens the vault, or the new one does, and then it is the decoy alone that may still have the old one. **Keep the new picture on the screen until this has succeeded; after a refusal say to keep both pictures** |
| Which way in | the locked screen of a one-device vault: **always the same page**, see "What tells a decoy" | |
| | `Stored.picture_only()`: the open vault, or one found by name | never |
| Backup | `app.backup.seal` and `make`, as before: both boxes go in by themselves | new: `OTHER app.stored.LOST`, "the picture no longer opens this vault's backups: make a new key". Rather no backup than one that opens for nobody. Automatic backup fails with it too: show the page below, not "Choose the folder again" |
| Lost boxes | `Stored.boxes_lost`: known from the opening on (`settle_boxes`, in `enter`, `enter_shown` and `commit`). An older build has written the slot | never. If only one of the vault and its decoy has lost it, the vault's opening mends it by itself |
| | `app.backup.proven(open, file, key)`: does this picture alone open these bytes? In a decoy always yes: after its new key the picture shown opens nothing, and a page that says so would tell it. `key` is one read out of a picture (`app.keys.find`), not `alone.picture` | false for any reason. Then the backup is not done: `mark` is not kept |
| First backup | `Stored.owes_backup()`: true until a `mark` is kept (`App.backed_up`); after a new key again; for an empty vault too | never |
| | `Stored.backed_up(mark)`: keeps it, and gives the decoy one if it has none, so that both owe a first backup or neither does | `BROKEN "not written"`: the vault's own mark could not be written. Where only the decoy's could not, it does not fail: the vault's next opening gives it |
| Restore | `app.backup.needs_code(file)`: ask for the code and the picture (released backups), or for the picture alone | `OTHER NOT_BACKUP`, `OTHER "this backup is from a version of Vulti this one can't read"`, `MALFORMED` |
| | `app.renew.restore(file, picture, 0, name, now)`; with a code as before, in either order | `OTHER "these keys weren't made together"`: another picture, or a code where the picture belongs. `OTHER "this backup needs its code"`. `OTHER "this backup is from another vault, or it was changed"`. `OTHER "A vault with this name is already on this device"`. `MALFORMED`: cut or changed. Nothing written in any |
| Reminder | `Stored.asks_picture(now)`: 30 days after the picture was made, or was last shown because the app asked | never |
| | `Stored.picture_seen(now)`, then `save()` | the save: `BROKEN "not written"`; it asks again |

A stand-in that refuses: `Fills(files, left)` in `tests/alone_key_tests.blood` takes `left` writes and refuses each after them; with
`left` 0, 1, 2 .. until the thing succeeds, every write is refused once.

## What tells a decoy

Whoever forces a decoy open may see the pages and the disk, before and after. So:

- The locked screen does not depend on whether the vault has a code. It keeps one quiet line for one, always ("Have a code? Use it"). If it
  went away after "Make a new key" in the vault and stayed after the same in the decoy, it would tell the two apart; if it went away after
  both, someone with a code would find no way in.
- "Make a new key" in a decoy (`new_key_in_decoy`) leaves the same files, the same fields and the same pages as in the vault (test). The decoy
  gets a box that opens for nobody. The vault keeps its keys, and its code if it has one.
- `main/alone.bin` says in the clear that this device has a one-device vault without a code; it is a copy of `main/vault.bin`. It is the same
  whichever of the two is opened. It is written, too, when a decoy beside a vault **with** a code makes a new key; so it does not prove that the
  vault has none.
- Any page for `boxes_lost` and `owes_backup` comes in the decoy by the same calls. `owes_backup` is false in a decoy that made no new key of its own: a
  vault in use has had its first backup, so a decoy that asked for one would be known by it (found by the walk of a decoy, 30 December).

## Secrets

| Value | Whose |
|---|---|
| `Alone.picture`, `Alone.code` (share 4, which nobody sees any more), `Made.*` | numbers of the core's objects; `Alone.end`, `Made.end` |
| the key read back out of the picture | the screen's: `app.call.end`. For `opens_with` it lives from the check until the first backup is saved, and no longer: end it at Lock, Cancel, the end of the app |
| the picture's pixels, with the key in them | as today: wiped by the job |
| the file's text before the key's check, `Alone.sealed_code`, `sealed_spare`, `Stored.boxes`, a backup | no secrets |

`key_share` after `commit` stays share 4, as today: Add device and Make a new key need it.

## What I would do on the pages

1. **Saved in two places.** Count the saves that succeeded; "Next" at two. Then the check, which reads one of them. The app cannot
   see where they went, so the text asks.
2. **The vault is written after the check**, then the backup page, without "Not now". An app closed there finds `owes_backup()` at the
   next opening and shows that page before the list. In a decoy only after a new key that was made there.
3. **The proof.** After the backup is saved read the file back from where it went, if the system lets the app, and ask `opens_with`.
   With the bytes in memory alone it proves the sealing and not the disk.
4. **The reminder** comes over the open list, at most once in a session, never on the locked screen. The vault is opened with the picture each
   time, so that does not count: it is the other copy that nobody looks at. A picture of another vault, or none found: "Make a new key"
   is offered at once, because it works only while the vault is open.
5. **A lost picture alone is a lost vault, with the device in hand.** The warning says that, once, on Your key.

## Texts, in English

| Page | Text |
|---|---|
| How many devices, one | This computer and a picture key / Use the picture each time you open the vault |
| Your key, before | Your key / Choose a picture to hide it in |
| Your key, made | This picture opens your vault. Save it in two places, away from this device. |
| the warning, once | Without this picture nobody can open this vault, not even on this device. |
| its buttons | Save to Files / Save a second copy / Next |
| Check | Check your key / Choose or drop one of the copies you saved |
| a wrong one | That isn't this vault's key |
| Back up | Back up your vault / If this device is lost, the backup and your picture bring the vault back. |
| | This backup and your picture open the vault. Never keep both in one place or one account. |
| | Back up automatically… / Save a backup… |
| the proof failed | This backup does not open with your picture. Save it again. |
| Second device | as it is, with Not now |
| Make a new key | Make a new key / Making a new key / New key checked |
| | Your old picture still opens your old backups, and any backup made later. Delete the old backups. Destroy the old picture. |
| on a vault with a code | Your code stops working on this device. |
| not written | Could not save the new key. Keep both pictures. |
| Settings, one device | This is the vault's only device. Only a backup and your picture bring it back. |
| Add a second device | Adds a second device. Needs only the new one. Your picture stops working. |
| after Device added | Your vault is on two devices now, and your old picture no longer opens it. Delete the old backups. |
| Restore | Restore it from a backup and your picture |
| | (after it) SSH keys that Vulti signs with are not in a backup. Make new ones. |
| the reminder | Do you still have both copies of your picture? / Without one of them this vault cannot be opened again. / Check a copy / Later |
| boxes lost, a page before the list | This vault's backups no longer open with your picture. An older version of Vulti changed the vault. Make a new key now, then a new backup. |
| its buttons | Make a new key / Later (no backup is made until then; it comes again at the next opening) |
| locked, one device, under Open with your key | Have a code? Use it |
| none left | Make a new key now, while the vault is open. |

"Your QR code" and what goes with it, "Make a new code and key" and "Only a backup and the code and the key bring it back" stay for vaults that
have a code (`picture_only` is false and `boxes_lost` is false).
