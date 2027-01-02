# The backup, the picture key and a passphrase

For the owner and a cryptographer. A design for decisions 122 and 124: nothing is built, nothing was run for it. It stands on
`backup-carries-a-share.md` and section 11.3 of `reports/production/for-the-cryptographer.md`.

## In plain words

**Today** a one-device vault's backup and its picture key together are the whole vault. **With this** they also need the passphrase, or the
device where it was set. Every day nothing changes: device and picture key.

| Someone has | They get |
|---|---|
| the backup and the passphrase | nothing; without the picture not even a way to test a guess |
| the picture and the passphrase | nothing: the shares are in the file |
| the backup and the picture | guesses at the passphrase, each slowed as for the code today |
| all three; or backup and picture at the device, past its lock | the vault |

**1. What the backup holds.** The same two shares as now, each in a box whose key comes from the picture's key *and* the passphrase. Nothing
tells which of the two was wrong, so the page says "the picture or the passphrase does not fit".
*The order of the pages:* the picture is saved first, when no passphrase exists. Until the passphrase is set everything is in
memory alone; the vault is first written after that, as today it is first written after the picture was read back. Share 4 is never written under the
picture's key alone: an old copy of the slot would undo the gain. If the app closes in between, nothing was made, and the page says that the picture
just saved is of no use. "Make a new key" likewise: the old pair holds until the new one is whole.

**2. The same device.** Kept is not the passphrase but what the slow calculation makes of it (`F` below).

| Device | Where | Released by |
|---|---|---|
| Mac, iPhone | Keychain, this device only | Touch ID, Face ID or the passcode, asked by the system |
| Android | the app's folder, under a Keystore key | fingerprint or screen lock. **Gone when the app is removed** |
| Windows with Hello | a file under the account's protection | Hello, but asked by *our app*: another program of that account is not held back |
| Windows without Hello, Linux | nowhere: nothing there asks for the person | the passphrase is typed |

Never synchronised, and kept only where the device has a passcode: when that is turned off the system drops it, and the passphrase is typed.

An erased or replaced device is another device. The vault's name is typed at a restore as today; the file does not hold it.
**After any restore** the vault has new keys, as today: a new picture is saved, and a passphrase set, on the same two pages, before it takes anything in.

**3. The passphrase.** The app proposes five words of its own list (2,048 words, 55 bits): at an assumed 10,000 guesses a second per graphics
card, some 57,000 card-years on average; four words, 28. One's own is allowed: 12 characters or more, not the vault's name, not a common
password. It may still be guessed in hours by someone with backup and picture, and the page says so.
It changes only with "Make a new key", which makes a new picture too. So the two are always a pair, and the file says which: "Opens with the
picture key and passphrase of 2 January 2027." Older backups keep the older pair. Forgotten with the device in hand: make a new key, nothing is lost.

**4. The automatic backup** asks for nothing: the boxes are made once, lie in the slot as today's do, and are copied into each backup.

**5. The decoy.** Its file and slot have the same fields and lengths. "Make a new key" does the same work there, slow calculation included. What
is kept on the device for an older key stays, in either vault, so the number of items tells only how many keys were made; all go when the
device's vaults are deleted. What its slot keeps after a new key is still to be settled, before anything is built.

**6. Two and three devices.** Their emergency key is one share, number 4, and needs a surviving device, which already has that share
sealed. Putting it in the file adds nothing. For "all devices lost" the file needs a second share, 5, dealt by all devices together, each on a
version that knows how. One on 26.9 deals to the devices and 4 alone: the making must stop and name it. It also changes the promise: today
no file opens such a vault with every device gone. So: a later step of its own.

**7. Versions, and vaults that exist.** 26.6–26.9 pass over the new member, as over today's: they can take the logins into the same vault when it is
open, and cannot restore from the file alone (so since decision 81). 27.x before this does the same, but wrongly says "this backup needs its
code". The new version reads every kind made so far.
An existing vault moves when its owner makes a new key: offered, not forced. **What never changes is the vault's public key and master secret**,
so an older backup and its picture still open, and with them every later backup. The passphrase protects an existing vault only once those
older files are gone, a cloud's earlier versions too; an old copy of the device's slot is like
such a file. The same after a change of passphrase, and the page says it: "An older backup with its picture still opens this vault, and newer
backups too." Whoever changes it because it leaked needs a new vault and an import, until question (e) below is answered.

## The bytes

    F   = PBKDF2-HMAC-SHA256(passphrase in its one form; salt 16 random bytes; 2^20 rounds), 32 bytes     as the code's today
    K   = the picture's 16 bytes                                                                          as today
    key = HKDF-SHA256(no salt; input F || K; info "vulti/emergency/key/v3"), 32 bytes                     new label, new input
    box = 5 (1) || nonce (12) || ChaCha20-Poly1305(key, nonce, epoch || s || k_s || r_s, AAD) || tag (16)     145 bytes; 5 is new
    AAD = "vulti/emergency/key/v3" || share number (1) || 5 (1) || log2 rounds (1) || salt (16) || since (8, big-endian) || p3 as in the file

    public part: {"p3":..,"wrapped_m":"..","locked":{"log2":20,"salt":"<hex>","since":<seconds>,"keys":["<share 4>","<share 5>"]}}

- **New and unavoidable:** the label, box number 5, the member `locked`, and the same fields in the slot. No new primitive. The backup stays version 2.
- Today's member `keys` is left out: with it the picture alone would open the file.
- Share 5 for every day stays under `K` alone in the slot. Share 4 is never written so.
- **One form.** The same é or Japanese word can be different bytes on two systems, which would show years later. The five words: small letters, one space
  between. One's own: trimmed, and in the first version only the letters, digits and signs of ASCII. Others need one normal form (NFKC), which we do
  not have; each system's own may differ. To be written with known answers, or left out: for the owner.
- A reader takes 2^20 to 2^24 rounds and refuses others before it calculates.
- `F` on the device is named by the salt. It opens nothing without picture and backup, but allows guesses at the passphrase.
- Not taken: a box under the passphrase around one under `K`. The file alone would then let anybody test guesses.

**For the cryptographer:** (a) `F || K` as HKDF's input, both of fixed length; (b) two plaintexts under one key with random nonces, as today;
(c) PBKDF2 rather than a function that needs memory, because we have it; (d) `since` readable in the file; (e) should a new key bring a new
master secret, so that older pairs stop working?

## What speaks against it

1. **A third thing to lose.** Forgotten passphrase and lost device is a lost vault, with backup and picture in hand. Nobody can help.
2. **What is never used is forgotten.** "Only needed on a different device" is true, and puts its first use years later, on the worst day. I expect
   more people to lose a vault this way than through an opened cloud account; I have no numbers.
3. Kept beside the picture, the passphrase protects little.
4. The same-device way helps less than it sounds: a lost, broken or erased device never has it.

**I recommend it,** for one reason: backup and picture may well lie in one cloud account, and today that account is then the vault. But only with a
remedy for 2: the question after 30 days asks for the picture *and* the passphrase. Together they open the box in the slot, so nothing more is
stored. Whoever has forgotten it makes a new key while the device still works.

**The smallest version that gives what was asked:** one-device vaults, new ones and at "Make a new key"; five words proposed, one's own allowed;
changed only with the picture; the same-device way on Mac and iPhone first, typed elsewhere; the 30-day question for both, as a condition; vaults on several
devices unchanged.

**For the owner:** may the passphrase be left out (I would not offer it)? Should a vault on several devices ever open with all of them gone (6)?

**Read, not run:** the code for boxes, code, backup and export. **Assumed, not measured:** the guesses per second, and what each system's store
keeps when an app is removed (on an iPhone to be tried).
