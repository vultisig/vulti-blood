# A backup that opens with one key

A design for the owner to choose from, 30 December 2026. No code, no format is changed by it. "The code" is the QR text under its passphrase, "the picture" is the picture key (SPEC 6.18).

> 1. **Choose D, for one-device vaults, offered and not silent:** the backup also carries both key shares, each sealed under the picture's 128-bit key. Backup + picture then opens. It is made of parts the released core already has, the file alone stays closed, and 26.6 to 26.9 still read it.
> 2. **Not A** (a passphrase that can be guessed goes to the cloud and onto the device, and three things are still needed) **and never B** (the file becomes half the vault).
> 3. **"Vice versa"**, backup + code with its passphrase and no picture, needs a new code on paper. Do it second, after a cryptographer has seen both.

The price of D in one sentence: **whoever has the backup and the picture has the vault, for good.** Someone who keeps the picture in the photo library of the same cloud account as the backup folder has given that account everything.

## Where it stands

A vault opens with two matching shares and its data. A one-device vault has three shares: the device (1), the code (4), the picture (5). The picture holds no share but a random key `K`; share 5 lies sealed under `K` on the device and inside the code. So today a new device needs backup + paper + passphrase + picture: four things. The backup carries no share.

## The choices

| | The backup also carries | Opens on a new device with | The holder of the cloud file alone |
|---|---|---|---|
| Today | nothing | paper, passphrase, picture | has nothing to try |
| **A** | the code, exactly the bytes of the QR | passphrase, picture | can guess the passphrase at leisure; a hit gives one share |
| **B** | share 4 open, or the passphrase; share 5 as in the code | picture, **or the device** | has one share already |
| **C** | share 5 under the passphrase | passphrase alone, with A | guesses the passphrase and has **the vault** |
| **D** | shares 4 and 5, each sealed under `K` | picture | meets a random 128-bit key: nothing to guess |

**A.** The passphrase is 8 characters or more, and its strength is not measured (SPEC 6.18, limits). PBKDF2 with 2^20 rounds makes a guess dear on a phone, not on graphics cards: my estimate, not measured, is some thousands a second each. A common phrase falls. What it gives is share 4, so the picture or the device is still needed. But the automatic backup writes the file after each change, so the code's bytes must also lie on the device: **a stolen device whose lock is passed, and a guessed passphrase, are then the vault;** today the thief needs the paper too. Gain: no paper. Still three things.

**B.** What stands between the holder of the file and the vault:

| Vault | What is left |
|---|---|
| One device | the picture, or the device. The passphrase protects nothing any more |
| Three devices | **any one of the devices.** Two of three has become one of three. Today one device alone gives only Get |
| Two or three devices with an emergency key | any one device. And backup + that key does **not** open: both are share 4. It would need a further share |

**C, the "vice versa".** Share 5 may not lie under the passphrase alone (above). The paper must take part. The clean way is on top of D: a new code that holds share 4 and `K`, under its passphrase. Then paper + passphrase opens both boxes in the backup, and so does the picture. That is a new version of the code: released apps say it is no key, and people must make a new code. Until then backup + code + picture stays as it is.

**D.** `HiddenPicture.seal` already takes share 4 as well as 5: same cipher, same derivation, same 145 bytes, a fresh nonce. The device keeps the box of share 4 beside the one of share 5 it has. That gives a thief of the device nothing: device + picture opens the vault today. Both boxes can be made only while `K` is in memory, when the code and the picture are made. So **a vault that exists gets it at its next "Make a new code and key"**, not before.

*Vaults on two or three devices:* the picture is one share there, and the backup would have to carry a second, dealt at export to a new number (5) by all devices. Released devices cannot take part in that. Not now: their other devices are their way back.

## What holds for A and D alike

**It cannot be taken back.** The vault's key and secret never change (SPEC 6.8), and two old keys still pair (6.27). An old file with its old picture opens every later backup of that vault too, also after a new code and picture were made (run: it does). Today that takes the paper and the passphrase as well. The app must say so where one makes new keys: delete the old backups, destroy the old picture. A cloud folder keeps old versions.

**The automatic backup** puts the file into a cloud account and renews it there by itself. For D the folder's page must therefore say: "This backup and your picture key open the vault. Never keep the picture in this account." The app cannot check it, and the reader that finds a key in a picture is open source: every picture in an account can be tried. The switch belongs in the backup step, with today's file as the other choice.

**The decoy.** Its backup must have the same addition, of the same length, or its absence tells which vault is the real one. It can carry **the same boxes as the real one**: the decoy lies under the same threshold key, so the same keys open it (run: a decoy's backup with the addition opens, and shows the decoy). Two consequences, both true today: the two files show that they belong together, by the public key at their start, and whoever opens the decoy's backup holds the shares that open the real one. Random bytes instead would show at the first try with the right picture. Both files must gain the addition in the same moment.

**Mixed fleet.** Run with the unchanged cores of 26.6, 26.7, 26.8 and 26.9, and with the Blood library; each opened, or refused, the same:

| Where the addition stands | Released 26.6 to 26.9, and Blood today |
|---|---|
| a new member in the public part's JSON (1,687 bytes with A and D both; at most 4,096) | **open it**, and ignore the addition |
| a new member in the sealed header | open it; of no use, as the header opens last |
| after the files | open it; but nothing ties it to the header |
| after the JSON of the public part | refuse: "not a Vulti backup" |
| version 3 | refuse: "from a version this one can't read" |

So: the public part's JSON, version 2 as it is. The header's seal covers it, so a changed addition is noticed once the vault is open. A released device restores such a file as today, with code and picture. A backup of a released device has no addition: Blood asks for the code, as today. If a released app writes over the automatic backup, the addition is gone without a word; the Blood app should show what its last backup needs.

## For the cryptographer

1. D: is a backup + 128 bits, with no device and no passphrase, acceptable as the whole of a vault's protection?
2. Two boxes under one `K`: one derived key, two random 12-byte nonces, the key's number in the associated data. Today `K` seals one share.
3. The addition is read before anything vouches for it. A changed box can only fail; for A, the cipher does not commit to its key.
4. No way to revoke (above). Would a new vault secret with new keys be worth its cost?
5. The code that holds `K`, and the decoy with the real boxes.
6. The sentences in SPEC 6.17 that then no longer hold: "A backup supplies no share", "opens only with two shares of this vault".

## What was run, and what not

The program and the patch of the writer are in `backup-carries-a-share/`: a one-device vault, its code and a real picture (hidden and read back), seven files, a decoy's and one made after new keys, read by each release's own core. From the file alone, A (with passphrase and picture) and D (with the picture) each opened the vault, using only functions 26.9 has. The apps' screens were not run: `Backup.swift` and `Backup.kt`, the same in all four releases, read the head and then the listed files, and the program does the same. Not run: iOS and Android themselves, vaults on two and three devices (by reading), the cost of guessing.
