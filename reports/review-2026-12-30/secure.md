# Review of 30 December 2026: secrets in memory, on disk, in logs and crash output ("secure")

State read: `main` at c513f7a1, against 7ce496e4 (28 December). Linux, the 0.0.23 compiler with the pin that `workspace.sh` takes for it (toolkit e83a66ea with
`field-tabs.patch` and `origin.patch`). **shown**: run here. **read**: from the source alone, by three readers and me; what a finding rests on I read again
myself unless it says otherwise. No Mac, no phone and no Windows here: nothing of `ios/`, `mac/`, `android/` or `windows/` was run.
Test vaults only. What would help somebody against a vault is not in this file; it went to the coordinating session by message (marked S1).

## The gates, before and now
| | 28 December | c513f7a1 |
|---|---|---|
| `walk.sh` | 489 good, 0 bad | the same |
| `devices.sh`, two and three devices | 185 and 169, 0 bad | the same |
| `steps.py`: 114 steps, 11 secrets, three counts | 0 and 0 | the same |
| `leftovers.py` | passes | **red: its script presses Link, which the note's bar no longer has** (Command-K alone). With another button in its place: passes, no secret after Lock in 12 runs |
| `onlooker.py`, one and two devices | 0 of 7,378 values | **red: 27 of 7,070**, one cause |
| tests without the tag `slow` | 559 of 559 (27 December, 139c4ff6) | **655 of 664, 9 fail** |
| tests with the tag `slow` | 12 of 12 | 12 of 12 |
| `tests_freed.py` | 0 places | 0 places for all four words, over 664 tests; what the 9 failing ones do after they fail is not looked at |

The nine are of layout and of the keys of the list, none of a secret: `Clear` lies over the Get field at small windows (six of them), a menu's caption
(`menu_caption_tests.blood:25`), the keys in the list (`list_keys_tests.blood:66`), a height (`own_keys_tests`). They fail with THIS compiler and pin; with 0.0.25
`workspace.sh` takes another toolkit (cf3bd4f7), which was not run here: that compiler is not on this machine. For the app's reviewer.

## Findings, the most severe first
**S1. The disk says which vault was open, twice. Regression, shown, mended on a branch.** Two changes write or read a file in one kind of session alone. Before 28
December both kinds did the same. `onlooker.py` found one by itself; the other needed a step that it did not have. Branch `vulti-wip/review-secure`, 2e10685e and a5f319b7: both mended, a
test that is red without, `onlooker.py` with the new step: 165 values without the mend (one device), 0 of 7,811 with it (one and two). Fast tests with it: the same nine fail as
without it, no other.

**S2. "Delete vault" does not reach an older whole copy. New, read.** `mac/ui-shell/keys/TestGroup.h:2`: "Original stores remain for rollback"; `:99-116` copy the vault's files and
Get's store into the app group, and `VBTransferQuick` the quick key's item into a shared keychain group. No code deletes the originals, and the app looks for these names in
the group alone from then on. Only the ids `org.vulti.blood` (iPhone) and `org.vulti.blood.lab` (Mac), and only where a flat vault was. Mend: delete the originals once the copy has
opened, and in Delete vault.

**S3. Windows: a picture with the emergency key in it is encoded without a wipe. New, read.** `windows/ui_shell/pictures_win.blood:53` and `:222` call `image.png_encode`; before, `vp_file` in
`c/pictures.c` wiped its row and its stream. `pkg/image/png/encode.blood` makes the whole filtered raster (`raw`), `row_tmp` and `compressed`, and nothing in `pkg/image` wipes
anything (searched at e83a66ea). The same package now also decodes photos of cards and identity papers and camera frames on Linux
(`desktop/ui_shell/decode_desktop.blood:18, 28`; `linux/ui_shell/on_linux/camera_linux.blood`), and has always encoded the key's picture on Linux. One mend for all: wipe in `pkg/image`.

**S4. iPhone: what is exported lies in `tmp` in the clear while the Files sheet is open. New, read.** `ios/ui_shell/save_stage.blood:19`: the CSV of all logins, the key's picture, a decrypted
file. The folder is 0700 and is cleared after, on going to the background and at the start. No file protection class is set in any Apple folder, so the system's default holds.

**S5. iPhone: Delete vault cannot clear the system's AutoFill list. New, read.** `.ListClear` has no case in `OnPhone.start` (`ios/ui_shell/entry.blood:104-135`): the job is refused. Sites, user names
and credential ids that the extension added stay in the system's suggestions. No password. Android has the case (`phone.blood:490`).

**S6. Android: with a system picker open the vault is not locked. Older than 28 December, read.** `Main.java:81` says nothing of leaving while `Phone.picking`, and the idle check runs only with a
frame (`entry.blood:354-358`), of which none comes out of sight. After a lock out of sight the pictures and the drawn text are let go at the next frame alone (`entry.blood:284`, `:363-366`): new in
it are whole-screen previews of 2048 points. Whether the toolkit frees them with the surface was not looked at.

**S7. A crash can write the open vault to disk on Linux. Older, read.** No `PR_SET_DUMPABLE` and no `RLIMIT_CORE` in `linux/`, `blood/`, `desktop/`; decision 63 asks for it and Windows has it
(`no_dumps`). New: a camera driver and more picture decoders run in that process.

**S8. The network identity is a plain file on Android, Linux and Windows. Older, read.** `net_identity.Paper`, whose own comment says "STAND-IN for the keychain ... Never a real vault's"
(`blood/ui_app/core/net_identity.blood:53`), is in `linux/ui_shell/on_linux/real_app.blood:29`, `windows/ui_shell/real_app.blood:73` and `android/ui_shell/entry.blood:141`. New: `apk.sh --sideload` makes an APK for
download with it, and refuses the test keys but not this.

**S9. iPhone: the limit on lookups has no clock. Read.** `.Boot` has no answer in `ios/` (every other host has one), so what was used up does not come back; and the count lies in a file of the app's
instead of the item that AutoFill shares (`entry.blood:192`). It refuses too much, not too little, but the two count apart.

**S10. Windows: the reader of cards leaves the picture and its lines. New, read.** `c/pictures.c:256`: the `SoftwareBitmap` is let go unwiped, `:274` each line as Windows' own string. The bitmap can be
wiped; the strings cannot, which should be written down.

**S11. The build that may be photographed is told by its name alone. New, read.** `own_name.blood:34` allows screenshots where the identity is `org.vulti.blood.restoremac`, a name that stands nowhere else in the tree: no
script makes that build. The folder comes from another constant, so changing the identity alone would open the usual vault with screenshots allowed. No switch reaches a normal build. No test.

**S12. Two parts that no app uses yet** (`blood/net/iroh/node/outbox.blood:95, 126`, `stream/app.blood:31`) drop frames unwiped, where `frame_port.blood` wipes them. Told by a reader; probably sealed bytes. Before it is wired in.

## Wipes removed or weakened
`git diff` over all folders, every removed line with a wipe in it: each was moved or has one as strong in its place, but S3. `blood/ui_app/screens/key_drag.blood` is better than before (one copy fewer).

## New ways of a secret
- Pairing from a backup (`adding.blood:577-617`, `VULTI-RESTORE-1:`): the vault's name goes to the new device in a message inside the paired channel. The code of Add device has had the name
  before, so nothing more is told. The buffers of that message are not wiped.
- Export makes the picture and the QR of one share in one go (`export.blood:315`).
- Paste of a code, Take Photo, Wi-Fi Join: the buffers that are ours are wiped. Join goes to NetworkManager over D-Bus, no command line. Its packed text may leave a short password on the stack (a reader's, not run).
- A second vault on a Mac: the files are apart and bound to their folder. The device's identity, its quick key and `ssh-keys.json` are shared by both.

## The owner's rule on cryptography
No change of a primitive, format, derivation, nonce, parameter or random number found in `android/`, `ios/`, `mac/`, `linux/`, `windows/`, `blood/net`, `blood/ui_app` or `mac/blood-ffi` (there only `gather.py`). Key handling: S2 copies the quick
key's item; no key is made or used in another way.

## Tests and checks
None in this area was weakened, skipped or taken out. The changed expectations are of layout and wording; some broken copies in `broken.sh`, `sharing-broken.sh` and `items_broken.txt` went or were rewritten with the screens (not run).
The eight broken copies of `onlooker_broken.py` still find their places; they were not built again. `tests_freed.py` and `steps.py` do not look into `pkg/image`: a check for S3 is missing.

## Documents
- `docs/APP-PROTOCOL.md`, where the comments of the code point, lies with the released app, not here. No document of this repository describes the three new messages `help_done`, `restore_request` and `restore_vault`, or the envelope `VULTI-RESTORE-1:`.
- The comment "isolated Restore build" (33f5e371) names a build that the tree cannot make (S11).

## Re-use
- `leftovers.py` needs another way to a sheet over a note, or it covers nothing after its second part. It is in no gate.
- One wipe in `pkg/image` serves four hosts (S3).
- `no_dumps` exists for Windows alone (S7).

## Not checked
Anything on a device; speed and size (no table of this area); the compiler 0.0.25 and its toolkits, in which `vulti/apple-*`, `vulti/cloud-*` and `vulti/ios-paste-0.0.25` lie: how they wipe typed text, what they tell a screen
reader and how they mark the clipboard needs its own review. In `verification/` and most of `checks/` only a search for secrets. The middle of some test files on every platform.
