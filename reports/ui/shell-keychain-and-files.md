# The Mac app's keychain items and files: the Swift, and what Blood has

For session A's real disk and real device keys. Read at vultisig/vulti `3f6bfc16` (paths below are under `apple/`). **Nothing here ran on a Mac.**
The left column's names are the real app's, to compare with: the experiment never uses them (`reports/handoff/mac/APP-IDENTITY.md`).

## What A has to decide or build

1. **A disk over two folders.** The Swift keeps the vault's slots in Application Support and the main vault's files in the app group's folder. The app's `Disk` has one root. Table below: by name, which goes where.
2. **`main/` is not a folder in the Swift.** There `main/vault.bin` is `vault.bin`, directly in the group's folder. A test vault opens in both apps only if the Mac's disk drops `main/`. AutoFill's library (`extensions/fill/fill_ext.blood`) must use the same rule: today it takes the group's folder with `main/` in it. I change it once A has the layer; best is one layer for both.
3. **`Keys` for a Mac does not exist yet.** The parts do (`ui_keys`, `ui_shell.auth`). The quick key half is written for AutoFill (`fill_ext.Quick` over `fill_mac.Live`) and can be taken over; identity, seed and SSH keys are to be joined.
4. **The name of the app's own keychain service.** Proposed: `org.vulti.blood`. Only the shared one (`org.vulti.blood.shared`) has a name in the code.
5. **Times of the slot files.** The Swift gives all of them, and nine files beside them, one time (below). Blood does not: **with a real disk this shows which slots were written last.** The write order is random in both.

## Keychain items

All are generic passwords, never synchronised (`kSecAttrSynchronizable` false), readable when unlocked and on this device only (`kSecAttrAccessibleWhenUnlockedThisDeviceOnly`).
First the data-protection keychain, then the login keychain if the build has no entitlement (`Shared/Core/Identity.swift:48-151`). `ui_shell.keychain.Store` does the same.

| Item (account) | Swift: service, group | Where | What is in it | Blood today |
|---|---|---|---|---|
| `identity.enclave` or `identity.software` | `org.vulti.mac` (`MacShared.swift:34`, `VultiMacApp.swift:208`), no group named | `Identity.swift:228-229, 322-350` | P-256 signing key: the Enclave's handle, access control `.privateKeyUsage` alone (no Touch ID), or 32 bytes | `ui_keys.identity(store, vault_here)`. Not joined to the app |
| `identity.pq` | the same | `Identity.swift:232, 360-370` | ML-DSA seed, 32 bytes, **in the clear in the item** | in `ui_keys.identity`. Not joined |
| `quickkey.enclave` or `quickkey.software` | `org.vulti.shared`, group `<team>.org.vulti.shared` (`MacShared.swift:35-53`). Without the group: `org.vulti.mac` | `DeviceKeys.swift:122-165` | P-256 key agreement: handle, `[.privateKeyUsage, .userPresence]`, or 32 bytes | `ui_keys.quick(store, create)`: the app makes it, AutoFill only loads it. Joined in AutoFill alone |
| `sshkey.` + 32 hex digits (SHA-256 of the public blob, first 16 bytes) | `org.vulti.mac` | `SshAgent.swift:141-191` | a byte (1 Enclave, 2 software), then the key; `[.privateKeyUsage, .userPresence]` | `ui_keys.ssh_new, ssh_keep, ssh, ssh_forget`. Not joined |
| `get.throttle` | as the quick key's | `GetThrottle.swift:33-77`, `AppModel.swift:1143` | JSON: tries left | **joined:** `app.throttle` over `host_mac`, and AutoFill |
| `tailcat.identity` | `org.vulti.mac` | `Tailcat.swift:338, 488-507`, `AppModel.swift:1115` | JSON: node key, pre-shared key, relay | `app.net_identity`, for a store that the caller names. `test_store()` so far |
| `tailcat.identity.iroh` | `org.vulti.mac` | `Tailcat.swift:394-405` | JSON: iroh key. Only in a build with iroh | not wanted: no iroh here |
| `agent-grant` | `org.vulti.mac` | `Mac/AgentService.swift:29`, `AgentRotation.swift:270-322` | JSON: the agent's access, kept over a restart | **missing in the app.** `Store` can hold it as it is |

- **Not on the Mac:** the store with a passcode (`PasscodeKeychain`) is used by the watch alone (`Watch/WatchModel.swift:43`); the identity's copy for extensions (`Identity.swift:256`) by the iPhone alone.
- **Never replaced:** the identity's and the quick key's items are added, not set. A keychain that cannot be read is not an empty one: nothing is made then. `ui_keys` keeps both rules.
- **No group named** means the first of the app's `keychain-access-groups`, by Apple's description. The app has one, the shared one, so its own items may lie in the group that AutoFill can read too, in the Swift as here. To be looked at on the Mac; not changed.
- **CryptoKit stays Swift:** `mac/ui-shell/keys/DeviceKeys.swift` behind `vulti_keys.h`. The app must link it as the extension does (`mac/ui-shell/extensions/build.sh`).

**What `app.device.Keys` needs, call by call**

| Call | From | Missing |
|---|---|---|
| `person` | `ui_shell.auth.ask`: Touch ID, waits, not on the main thread | the check must stay open for the `ecdh` or `ssh_sign` after it, and end with that job. AutoFill's `Quick` shows how. The app's two job threads need one each, or one asks while the other's key works |
| `ecdh`, `public` | `ui_keys.quick`, `Key.agree`, `Key.public` | joining |
| `identity_key`, `sign`, `seed`, `identity` | `ui_keys.identity` gives key and seed; the 2,017 bytes by `vb_mac_own_identity`, as `Soft.of` does | joining, and **a place for `Lost` and `Unavailable`**: the Swift shows them (`AppModel.applyIdentityCheck`) and makes nothing; `Keys` has no way to say either |
| `enclave` | `Key.place` | joining |
| `ssh_make`, `ssh_sign`, `ssh_drop` | `ui_keys.ssh_*` | joining. `ssh_forget` can say that the key is still there |

## Files

Folders: **S** = `~/Library/Application Support/Vulti` (`Storage.swift:265-268`), here `Vulti Blood`. **G** = the app group's folder (`MacShared.swift:43-48`), here of `243DQ8379V.org.vulti.blood.shared`.
Without the group G is S (`Storage.swift:244`). Every write is whole or not at all (`.atomic`); `Folder` does that too. The Swift also asks for iOS file protection on most of them; on a Mac I know of no effect.

| Swift | Folder | Line | Name in Blood |
|---|---|---|---|
| `slots/<tag>` | S | `Storage.swift:274, 316` | `slots/<tag>` |
| `slots.<random>`, moved to `slots` once full | S | `Storage.swift:342` | not made so: the fillers are written one by one |
| `no-vault` | S | `Storage.swift:322-334` | none |
| `blobs/<id>`; of members `member/blobs/<id>` | S | `Storage.swift:243`, `BlobStore.swift:16, 50` | `blobs/<id>`; members' none |
| `ssh-keys.json`, rights 0600 | S | `SshAgent.swift:39-49` | `ssh-keys.json`, and `ssh-device`, which the Swift has not |
| `ssh-agent.sock`, `browser.sock`, `agent.sock`, rights 0600, folder 0700 | S | `SshAgent.swift:281, 362, 383`; `BrowserBridge.swift:614-642`; `Mac/AgentService.swift:44` | doors, own names |
| `Vulti Extension`, `Vulti Extension (Firefox)` | S | `Mac/ExtensionInstall.swift:23-24` | `app.extension` |
| `quick.bin`, `quick-memo.bin`, `quick-decoy.bin`, `ssh-root.bin` | **G** | `SharedContainer.swift:28-31`, `QuickTier.swift:183, 216, 220` | the same, at the root; `quick-decoy.bin` none |
| `vault.bin`, `inbox/`, `activity.bin`, `uses.bin` | **G** | `SharedContainer.swift:33-45` | `main/…`; `uses.bin` none |
| `codes-in.json`, `codes-out.json` and its lock, `device-name` | **G** | `SharedContainer.swift:369, 421-422, 607` | `main/…`, lock `.codes-out.json.lock`; `device-name` none |
| `roster.json`, `device.bin`, `device.json`, `main.log`, `inbox.log`, `news.json`, `activity-peers.json`, `pending.bin`, `updated.json` | **G** | `AutoSync.swift:93-99, 244, 379-383, 537` | `main/…`; the last three are not written |
| `done.json`, `peers.json`, `relay.json`, `news-uses.json` | **G** | `LockedInbox.swift:252, 265, 317, 427` | `main/…`; the last two are not written |
| `remind-off`, `remind-asked`, `lost-kept.json` | **G** | `UnsyncedReminder.swift:36-37`, `LostDeviceViews.swift:14` | `main/…` |
| `member/`: `membership.json`, `package.bin`, `blobs.keep`, and a `vault.bin`, `inbox/`, `quick.bin` of its own | **G** | `SharedContainer.swift:313`, `Sharing.swift:320-368` | `main/member/…`, in part |
| `safari.sock` | **G** | `Mac/BrowserService.swift:36-37` | none |
| `help.json` | `~/Library/Caches` | `HelpViews.swift:854` | `help.json` at the root: S would do |
| `vulti-preview/<random>/<name>`, decrypted | temporary folder | `AppModel.swift:3122-3144` | `app.looks`, the same |
| the sharing between accounts | `/Users/Shared/Vulti` | `SharedFolder.swift:34` | none. **Never that path in the experiment** |
| settings | `UserDefaults` of the bundle id | | `ui_shell.settings` |

So a Mac's `Disk` goes by the name's beginning: `main/x` is `G/x`; `quick.bin`, `quick-memo.bin`, `quick-decoy.bin` and `ssh-root.bin` are in G; all else is in S.

**One time for all (`Storage.swift:291-315`).** After each change and each unlock, real or decoy, the slot files are written again in a random order, and then all get one creation and one modification time, with `slots/` itself and
`quick.bin`, `quick-decoy.bin`, `activity.bin`, `uses.bin`, `main.log`, `inbox.log`, `activity-peers.json`, `news.json`, `relay.json`. `app.stored.level` does the first half. For the second `Disk` needs a call
("these files get one time"). The modification time is `Fs.set_times` in std; the creation time is not in std: on a Mac `setattrlist` in C, or `NSFileManager`, which I would add.

**Two programs, one file.** `Disk.alone` locks `codes-out.json`. `main/activity.bin` is there already (`app.lockbox`, since AutoFill's work): read, changed and written with no lock. The app and AutoFill both do it.

**Moving an older place.** `MacShared.migrate` (`:61-101`) and `ui_keys.move` move the quick key and three files from S to G. The experiment starts anew, so it has nothing to move unless a test copy of the Swift is taken over.

## What I would add next, when A says so

| | Size |
|---|---|
| The disk over S and G, one layer for the app and AutoFill, with tests on two real folders and a broken copy | small |
| `Keys` for a Mac over `ui_keys` and `auth`, with the check open per job | middle; needs A's word on `Lost` and `Unavailable` |
| One time for a list of files, creation time too | small |
| The app linked with the CryptoKit file, and `bundle.sh` checked with it | small |
