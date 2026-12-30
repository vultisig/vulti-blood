# Old and new together: what needs a Mac, a phone or a person's own app

2026-12-27, brought up to 30 December. Text for the coordinating session's queues. **Nothing here has been run.** Test vaults only; the experiment's own ids, folders and keychain items; the released app a person uses is never touched. READ in vultisig/vulti at v26.9 and 3f6bfc16 unless it says otherwise.

What a Mac or a phone is needed for: keys that live in hardware or a keychain, the app group, Bonjour between real devices, the public relay, the system's own AutoFill. Everything else ran on Linux: `report.md`.

## Entries for the Mac

**U1. The Swift app's own folder, opened by the Blood app.** On Linux the vaults were made by the Kotlin engine and laid out under Apple's names; the Swift app's own files were never opened by Blood.
1. Build the released app at each of v26.6, v26.7 and v26.9 as a scratch copy, with an id, a group, a keychain service and an `Application Support` folder of its own (APP-IDENTITY.md). Software keys (`identity.software`, `quickkey.software`) are enough for this step.
2. In each: a one-device vault with a card, an ID with photos, a file of 700 kB, a passkey, a 2FA code, a retired login, two saves made while locked. In 26.7 and 26.9 a second vault too.
3. Quit it. Copy the folders to the Blood app's test folder, with the three keys as its `test-key`. Say for each: is the vault offered, does it open with the code, with the picture key; every entry and file compared (`rows`, `compare`).
4. Change one login of each kind in Blood, quit, copy back, open in the released copy: the same comparison.
Expected, with `vulti-wip/review-upgrade`: all three open by **Unlock**, 26.7 and 26.9 the vault in front; the released copy opens all of it again.

**U2. Old and new on one network.** The released scratch copy and the Blood app, two test vaults: a pairing with the code shown by each side in turn, an unlock from each side, a login changed on both, a lost device replaced, a rename. By Bonjour and then by the public relay, at most two connections. **Both must use one Bonjour type for this**: the experiment has `_vultiblood._tcp`, the released app `_vulti._tcp`; give the scratch copy the experiment's, not the other way round.

**U3. Two vaults.** The Mac's AutoFill extension and the share extension read the vault in front. With two vaults, which one does each of them answer from, before and after the front is changed? Then: a second vault made in the Blood app beside a flat one (`second-vault/`), the released copy started once over the same folders (it moves the flat one into `homes/0`), and the Blood app again: both vaults must still open.

**U7. The move into the app group** (Mac and iPhone, ids `org.vulti.blood.lab` and `org.vulti.blood` alone). A build from before the group with a flat vault, a save made while locked and Get filled; then a build with the branch over it. Before the first unlock the old files are still in the app's own folder; after it `vault.bin`, `main.log`, `inbox`, `quick.bin` and the others of `COPIED` (`core/places.blood`) are gone there, `slots`, `blobs`, `help.json` and `member/blobs` are not; the vault, the save and Get are whole. The same with Delete vault in place of the unlock. **Left on purpose:** the quick key's old keychain item (`quickkey.enclave` under the app's own service); removing it is key handling and waits for the secure session's word.

## Entries for an iPhone, an Android phone, a watch

**U4. iPhone**, as U1 and U2, with the simulator first. Hardware keys need a phone: `identity.enclave` and `quickkey.enclave` cannot be copied, so U1 there means installing over, which is the take-over below and not for now.

**U5. Android**, as U1 and U2, with the released app built under another application id. Its store has other file names than Apple's (table in `report.md`); `core/released.blood` reads them and is called by no build yet. Its keys are in Android's keystore and cannot be copied either.

**U6. Watch.** A watch that helps a vault on a released phone (co-signer), after the phone is on Blood; and the other way round. Not run on Linux: no co-signer was in any of the mixed runs.

## Taking over the real ids: what it would need

A list, not a design. Nobody should begin it from this page.

| | What a released device has | Why it matters |
|---|---|---|
| Bundle ids | `org.vulti.app`; `.autofill`, `.share`, `.safari`, `.watch`; `org.vulti.native-host`, `org.vulti.mcp`. Android `org.vulti.app` | the system gives folders, keychain groups and keystore keys to these ids alone |
| Signing | the same team; on Android the same signing key and a higher version code than 9 | another signature is another app: Android refuses the update, Apple hides the keychain items |
| App groups | iPhone `group.org.vulti.app.shared`; Mac `<team>.org.vulti.shared` | the vault's public half, the quick store and the inbox are there |
| Keychain, iPhone | services `org.vulti.app` and `org.vulti.app.shared`, group `<team>.org.vulti.app.shared` | without the quick key **no slot can be found or opened**: a slot's name and its seal come from it |
| Keychain, Mac | services `org.vulti.mac` (the app's own, an earlier name kept on purpose) and `org.vulti.shared` | the same |
| Accounts in them | `identity.enclave` or `identity.software`, `identity.pq`, `quickkey.enclave` or `quickkey.software`, `get.throttle`, `agent-grant`, `autofill.net.identity`, the network identities | the identity is what the other devices pinned; a new one means pairing again |
| Android | keystore `vulti-identity`, `vulti-identity-pq`, `vulti-quick` or `vulti-quick-tee`; `identity-pq.bin`; files in `noBackupFilesDir/vulti`; preferences `settings`, `throttle`, `generator`, `saveTo`, `help` | hardware keys cannot be moved to another app |
| Linux | `$XDG_DATA_HOME/vulti` with `store`, `secrets`, `secrets.backend` (which key store was chosen: TPM or keyring); the socket in `$XDG_RUNTIME_DIR/vulti` | the choice must be read, not made again |
| Windows | `%LOCALAPPDATA%\Vulti`, and its keys | as Linux; not looked at further |
| On the disk | `homes/0`, `homes/1`, `homes/moved`, `front`; from 26.6 the root | an app that reads only the root offers "Add vault" to a person who has one |
| Going back | the released app must still open what Blood wrote, so nothing may be moved away or written in a form of our own | the bytes hold on Linux (`report.md`); files of Blood's own beside them (`roster.count`, the `.lock` files) have not been shown harmless |
| Bonjour | `_vulti._tcp`, and `NSBonjourServices` in the Info.plist | today's experiment is invisible to released devices, on purpose |
| Browsers | the native host's name and manifest, the extension ids | the released extension talks to the released name only |

Whether the Blood app may read the released app's store at all is the owner's question (`reports/linux/plan.md`).
