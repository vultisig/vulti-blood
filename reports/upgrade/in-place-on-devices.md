# The update in place, rehearsed: Mac, then iPhone, then Pixel (decision 102)

2027-01-01. What is shown, what each device has to show, and the way back. Test vaults in an app of its own, "Vulti Upgrade Test", `org.vulti.blood.upgrade`; `org.vulti.app` is not touched. **The Mac is done but for its last round and the cleaning up: nothing was lost in what was compared, there and back, and after five kills (`in-place-mac.md`, with what it does not cover). No iPhone and no Pixel yet.** Android's part: branches `android-slot-key`, `android-takes-over`.

## Shown on Linux, with the real 26.6, 26.7 and 26.9 (`checks/upgrade`: `first_start.py`, `spoil.py`, `names_test.py`, `phone_names_test.py`)

Software keys; Apple's folders laid out by us from the released engine's bytes, and the released desktop app's own store. No Swift ran.

| | Outcome |
|---|---|
| First start, a wrong passphrase, and out | two small files are new (`device-name`, `had-vault`), no slot is written; the released version shows all |
| The vault opened | one slot has other bytes, its own; every other, a second vault's too, is byte for byte as it was; the released version shows all |
| One login saved; then 99 more | the same; the released version shows every value of before and all 100 |
| All of it, one vault and two, from 26.6, 26.7 and 26.9 | 135 of 135 checks with Apple's names, 105 of 105 with the desktop's |
| Killed 12 times at a moment by lot; a disk with no byte left; one byte of the slot changed | the released version shows all after each kill and after the full disk; the damaged slot stays shut in both and nothing is written; with the folder's copy put back both open it: 18 of 18 |
| Another device of the vault on the released 26.9, beside one of ours whose folder is damaged (its slots cut, emptied, gone, changed by a bit or mixed up; five other files the same way) | every entry there is byte for byte as before, open and after a lock; a login saved on a device with damaged slots still arrives; with the good folder back ours opens |
| A folder of ours put back that is older than what the others have; two logins saved with it alone; then they meet | both devices have all of it, from before and after: nothing is undone and nothing is hidden |
| The names | read from v26.9's sources by a check (`release/released.py`), the scratch 26.9 and the scratch Blood made by one rule; 8 broken copies seen |

## Which devices can be lost (the released 26.9, run: 19 of 19)

- **One device alone:** a backup, the code with its passphrase, and the picture key restore it on an empty device. The picture alone does not.
- **One of three spoilt:** the other two open the vault by a code and take a new device. No key is needed.
- **Two of three spoilt:** the third opens it with an **emergency key**, and takes a new device. Without one it opens nothing and **the vault is lost**; a backup has no key in it. Three devices have no emergency key until somebody makes one (Settings, Export emergency key, all three there), and it ends when a device is added or replaced or a later one is made.
- So the second device is updated only when the first is known good.

## For the person, before the real app's turn

Before you update: save a way back.
1. In the Vulti you have now, open Settings, Backup and export, and choose Save encrypted backup. Keep the file somewhere other than this device.
2. Check your keys. Three devices: make an emergency key now, with all three there, and keep it away from them: without it, losing two devices loses the vault. Two devices: have your emergency key at hand. One device: have your QR code, its passphrase and your picture key. If you make a new emergency key, the older one stops working.
3. Update ONE device first. Leave the others as they are until this one has opened the vault, saved a change and shown it on another device.

If anything looks wrong after the update, don't change anything and don't update the other devices. Close the new Vulti and tell us.

## What 26.9 keeps outside the vault, and whether Blood reads it after the update (read in both sources, not run)

| | Mac | iPhone |
|---|---|---|
| Limit on lookups (a must) | yes | no: a file of its own in the app; the AutoFill sheet reads it. In work for 4465 |
| Lock settings (a must) | none exist: 15 minutes in both | the same |
| Device, quick and SSH keys; the network's identity, so that the others find it at once | yes | yes |
| Addresses of the others, reminders on or off, waiting saves, activity | yes | yes |
| Generator, save to shared, breach check, help seen | yes | no: they begin anew |
| Device name | read, then written over with ours | the same |
| Bots' access and what was allowed while locked; a running agent's access | no | no |
| Browser extension | the host file is written again with our ids: the released extension is refused until ours is there | |
| iroh turned off | no, on purpose: it is on | the same |

Windows and Linux: nothing of 26.9 is read yet, not the store, the keys nor the settings. A build in the released app's place is refused there. A piece of work of its own each.

## The steps, the same on each device

1. **26.9 as the scratch app**, from its tag, unchanged but for the names (`checks/upgrade/scratch.py`), hardware keys. In it a test vault of every kind, a second vault, a save made while locked. `snap`.
2. **Blood over it**, same id, signer and groups, a higher number. Started and closed without an unlock: `told` must say that no slot changed. Then the vault opened: every entry and file compared. `told`: one slot.
3. **In use:** Get, AutoFill, a passkey, a 2FA code; a login saved; a second device on the scratch 26.9 gets it, and gives one.
4. **Back:** 26.9 over it again (a Mac: the app replaced; a phone: 26.9 with a number above Blood's). Everything compared again, with what Blood saved. Then Blood once more.
5. **Broken on purpose:** the app killed five times in its first start; the folder put back (`back`) and opened by 26.9. Last, the scratch app's folders, snaps and keys taken away.

Each is done only when the one before is whole. Anything lost, or a vault that does not open: stop, keep the folders, write.
