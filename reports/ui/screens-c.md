# Screens C: devices, setup, backup, import and export

Group C's rows of `screens-plan.md`. Everything here RAN on Linux with no window, unless it says otherwise. **Nothing here has run on a Mac, and no run has gone over a network**: devices talk by a stand-in, a folder or memory (`app.link.Shelf`, `Wire`).

## What is there

| Rows | State |
|---|---|
| 120-124 Backup, automatic backup, restore | built. Restore on a new device too (docs/SPEC.md 6.27) |
| 115-119 Import and export | built. 116 is in the Swift only the exchange token that waits; 118 is the Swift's alone |
| 5, 6 A vault made on two or three devices | built, host and guest. Missing: "The picture on every device" after two; the key is offered as a code there |
| 154-162 Devices | built: the list, Add device in a vault of one, two and three, by the other device or the emergency key; Replace device; a device left behind comes back; "SSH keys for two devices will stop working"; rename on one, two and three. Missing: "<host> will refresh its key" (`Repin`), the watch |
| 163-168 Sync | the link after an unlock alone. Automatic sync: not begun |
| 143-153 Sharing, 169-171 Inbox and reminder, 172-174 Co-signers | not begun. 174 needs Bluetooth and a watch |
| The way there (Bonjour, tailcat) | not begun; the list of what is needed is in `reports/net/for-the-app.md` |

## How it is made

- Each run is a file of its own with no screen in it: `core/setup`, `core/adding`, `core/renaming`; `core/pair` has the handshake and the session of two guests through their host. Every message is one step, so nothing waits on the drawing thread.
- A run has its own copy of the vault, read from its slot. What the open vault saved meanwhile is read again before the run writes.
- `core/keychange` keeps the share from before a key change until every device has its new one. An unlock uses it with a device that was left behind.

## Checks

| | |
|---|---|
| App tests, all groups | 118 of 118, and the 2 slow ones |
| Three devices as three programs (`trio.sh`): made on three, two and a third, renamed; an unlock after each | 169 lines, 0 wrong |
| `walk.sh`, `pair.sh` | 487 good and the 3 known; 185 of 185 |
| Broken copies (`sharing-broken.sh`) | 45 of 45 caught. Two were missed when first written, a stranger's roster and a banner too low: a test was added for the one, the other change was too small to see and was made larger |
| Layout | nothing clipped and nothing over anything at six window sizes, text 0.75 to 1.6. Frames were **not** compared with the Swift app's pictures |

**The messages** are the Swift app's by reading: each `send` and `next` of Setup.swift, AddDevice.swift, EmergencyKey.swift and Unlock.swift, line by line. **No Swift device has answered one yet.** That needs the transport, and then a Mac step.

## Known gaps

- `tc` and `tcs` (the devices' addresses) are neither sent nor read; those a vault has are kept.
- A message with a `t` that is not known ends a run; the protocol passes over it.
- The activity record `device_added` is not written.
- Dates are in UTC, and "2 hours ago" is said in English alone, the day itself in other languages. `app.host` has the system's; not joined yet.
- The CSV import's save and the merge of a restored backup run on the drawing thread. Not measured with a large vault.
- File panels and the Trash still go by `app.device.Panels`, not `app.host`.

## For the owner

1. **Rename, where this app is stricter.** In the Swift app a device that takes part in a rename writes over whatever its slot of the new name has in it (`VaultStore.copy`, Storage.swift:768; only the host looks first). Another vault there would be lost. Here such a device refuses before anyone has written. The messages are the same. Whether that can happen in practice depends on a device having two vaults.
2. **A code that was refused is used up**, as in the Swift app: a device that is not one of the vault's and answers an unlock code ends that unlock. Whoever sees the code can do that. No change proposed.
