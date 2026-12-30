# New messages between devices, as they are (30 December 2026)

Three messages and one code text that the released app does not have. Written from the code on main; nothing here is a proposal. No cryptographer has seen them.
Whether they stay is the owner's.

| What | Where | Who sends it, when | What is in it |
|---|---|---|---|
| Code text `VULTI-RESTORE-1:` + an ordinary Add device code | `core/adding.blood` (`RESTORE_PREFIX`, `Adding.code`) | Shown by a device that reads a backup of a vault whose keys it does not have | The offer of purpose Add device, with "restore" where the vault's name stands |
| `restore_request` | `core/adding.blood`, step `Invite` | The device that shows that code, after the `hello` of the one that scanned it, inside the encrypted session | `vault`: the vault's public key, out of the backup's head |
| `restore_vault` | step `InviteCheck` | The device that has the vault, only if that key is its vault's own | `vault`: the vault's name |
| `help_done` | `screens/d_help.blood` (`help_message`) | A device of the vault, in each automatic sync and when a help sheet was read | `topics`: names of help sheets, of ten known ones |

Added on 30 December up to `1101dbe5`, past the gate:

| What | Where | What is in it |
|---|---|---|
| `message_piece` | `core/link.blood`, `Channel.send_whole` | A message of over 700,000 bytes in pieces of 256 KiB, each sealed by itself: `at`, `size`, `data`; 32 MiB at most. **Not agreed first**: a released device passes it over |
| `blob_have` | `core/auto.blood`, `offer_files` | `ids`: the files that this device has of the vault, to a device of the roster, also while locked; at most 4,096 |
| `log_blocks_v1`, `restore_three_v1` | `core/adding.blood`, fields of `confirmed` and `done` | Agreed: the vault's log in blocks of 16 KiB with an acknowledgement for each four; a restore onto three devices goes on over the first session |

**What is different from Add device.** There the vault's device shows the code and the new one scans it. Here the new device shows it and the vault's device
scans it, so the two sides of the handshake are the other way round. From `restore_vault` on it is Add device as it was. The vault's owner has started
Add device first, on the old devices, and pressed "Scan backup QR"; anywhere else the text is refused with a sentence (`flow.blood`, `answer_code`).

**No new message in the second way** (`App.pair_recovered`): a new phone that has the backup and its recovery keys opens the vault in memory, shows an
ordinary Add device code, and writes to its disk only what the pairing gives.

**No primitive, derivation or format of the handshake changed.** The purpose byte is Add device's; there is no separate one for the reversed way.
That is a question for the cryptographer: one purpose now has two directions, told apart by a prefix that stands outside the offer. Whether the transcript should name the direction was not looked at.

## A Blood device beside a released one

| Case | What happens | How it is known |
|---|---|---|
| The released app scans `VULTI-RESTORE-1:…` | Its code is refused before any connection: the offer does not begin as one | Read: `split_qr_route` and the offer's first bytes. **Not run** |
| A released device gets `help_done` in a sync | Passed over: messages of unknown names are (the released protocol's rule) | Read in its protocol text. **Not run against its app** |
| A released device never sends `help_done` | The sheets are shown again on the Blood device, nothing else | Read |
| Ordinary pairing, unlock and Add device, both ways | The messages and their fields are the released ones | The pairing core against the Rust: 10 of 10 (the core review's harness). Two and three **Blood** programs: `devices.sh`, in the gate. **A Blood program against the released app: not run** |

**So: do a Blood device and a released one still pair and sync? By reading, yes; by a run of the two apps, not shown.** What it takes: the released app's own
session code (Swift, or the desktop's Kotlin) in a harness beside a Blood program, one pairing with the code shown by each, one unlock, one sync with an
edit on each side. The released Mac app must never be the one a person uses.
