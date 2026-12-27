# The Mac app's keychain items and files: the Swift, and what Blood has

For session A's real disk and real device keys. Read at vultisig/vulti `3f6bfc16` (paths below are under `apple/`). **Nothing here ran on a Mac.**
The left column's names are the real app's, to compare with: the experiment never uses them (`reports/handoff/mac/APP-IDENTITY.md`).

## What is built, and where A calls it

Compiled for macos-arm64 up to Apple's linker, tested on Linux over made-up keychains and real folders. **Nothing of it ran on a Mac, and the app does not use it yet.**

| | |
|---|---|
| The disk: `app.places.Two(own, group)` (`core/places`) | On disk the Swift's layout; the app's names stay. `main/x` is `x` in the group's folder. AutoFill's library uses the same layer |
| The keys: `app.device_keys.Real(all, mine, own, shared)` (`core/device_keys`) | over `ui_keys` and the keychain. `on_mac/keys_mac` has Touch ID (`Touch`), the two stores (`own()` is `app.own_name.ID`, `shared()`) and the two folders (`folders(home)`) |
| One time for the slots: `app.places.even()` | creation, modification and access time, by `setattrlist` (`ui_shell.times`) |
| CryptoKit's Swift file | `workspace.sh` builds it on a Mac and puts `ui_keys` beside the app, so the app's own build links it |

**On a Mac the app provides** (in place of `Folder` and `Guarded`; each thread its own `mine`, the window's too):

```
let (own, group) = app.keys_mac.folders(home)
let all = std.sync.Shared.new_mutex<app.device_keys.All>(app.device_keys.All.new())          // at the end: All.wipe
provide { ui_shell.keychain.Sec, ui_shell.keychain.Items.Live, ui_keys.Swift, ui_keys.Keys.Live, ui_shell.auth.Ends, ui_shell.jobs.Entry, ui_shell.times.Sys, ui_shell.times.Times.Live, app.keys_mac.Touch } {
provide { app.places.Two(own, group), app.device_keys.Real(all, mine, app.keys_mac.own(), app.keys_mac.shared()) } { ... } }
```

`mac/ui-shell/device/probe.blood` does just that, with two tasks.

**The calls that are A's to add.** In memory they do nothing, so they can go in now. A call that is forgotten makes a key fail, never work unasked.

| Call | Where |
|---|---|
| `Keys.begin(app.device_keys.vault_here())` | at the start, in a job, before any key is asked for. `Unavailable`: again every two seconds, and nothing is shown of it (`AppModel.swift:1172-1187`). `Lost`: "This device's key is missing, so your other devices can't reach it. Make a new key, then add this device again with Add device." on every screen (`Identity.swift:412`); the person's yes is `begin(false)`, and if that gives `Unavailable`: "This device's keychain can't be written now. Unlock it and try again." |
| `Keys.done()` | at the end of every job: once, in `jobs.run` |
| `Keys.keep()` | when the vault is open: in `open_with`, after `enter`, in the same job; and in every job that only asks and leaves the key's work to another (`groups/sharing` `.Person` after a yes) |
| `Keys.let_go()` | in `App.lock` and `App.close`, and where a run ends that never opened a vault |
| `app.places.even()` | at the end of `app.stored.level`; after every unlock, **a decoy's too** (`AppModel.swift:1899`); after a `.Quick` job (`UnlockedDevice.swift:803`), where `even` alone is right: `level` there could put an older slot back over a save of another thread |

`create` asks for Touch ID on the thread that draws (`work.blood`, "Add vault"): the window stands still meanwhile. It should be a job.
A `.Quick` job without a kept check fails with "device key". The Swift asks "Update quick access" then (`QuickTier.swift:933`); with `keep` at each opening it does not come to that.

**Where this is not the Swift**

| | Swift | Here |
|---|---|---|
| CryptoKit opens the identity but gives no public half | the core fails when it is used | `Unavailable`, -26275. Nothing is made |
| Rights of a new file | 0644, but for two | 0600 for all: std's own. Stricter; who reads what: below |
| Files the Swift has not | | `roster.count` in the group's folder, `ssh-device` in the app's: below |

Keys, their form, their access classes, their names within a service, and when one is made are otherwise the Swift's.

**A lost identity and a deleted vault are as in the Swift.** A quick key is made where there is none, also when the identity is lost (`AppModel.swift:1118-1122`). `vault_here` is its rule (`:1175-1176`), with the note `no-vault`: written
when the main vault is deleted (`Storage.swift:615`), gone when a vault is saved (`:480`). Both are done in `app.stored` already, in `saved` and `remove`: **A has nothing to call for it.** The decoy's Delete vault, once it is built, must write it too (`:797`).

**Who reads which file, now that all are 0600.** Every reader runs as the same account, and 0600 lets that account's programs read. By the code; not tried on a Mac.

| Program | Files of the app it opens |
|---|---|
| The app | all |
| AutoFill's extension | in the group's folder, as traced on Linux while it did everything it does: `quick.bin`, `vault.bin`, `activity.bin`, `uses.bin`, `roster.json`, `peers.json`, `device-name`, `inbox/`, `codes-in.json`, `codes-out.json` and its lock. The app group's entitlement lets it in, not the rights |
| Safari's extension | none: a socket in the group's folder |
| `vulti-mcp`, `vulti-native-host`, the SSH client | none: the sockets `agent.sock`, `browser.sock`, `ssh-agent.sock`, which are 0600 in the Swift too (`blood/helpers` has no other path of the app) |
| The browsers | the extension's folders and the host files, which `app.extension` writes by itself, 0644 |
| Another account of this Mac | none. In the Swift only `/Users/Shared/Vulti` is for it, which is not built here |

**The two files of our own**

| | Holds | Why the Swift needs none |
|---|---|---|
| `roster.count` | how many devices the main vault has, as digits. The locked home shows "Open the vault with your key to see it" for a vault on this device alone | it counts the roster in `roster.json` (`Storage.swift:806`). Ours was made before that file was kept |
| `ssh-device` | this device's number in the vault, as digits, for the agent while locked | it takes it from `roster.json` too (`Mac/SshAgentService.swift:52`) |

Neither is secret. **A Swift app over these folders is not confused by them:** it opens every file at the top of both by its name, and lists only `slots/`, `inbox/`, `blobs/` and `drops/` (all of `contentsOfDirectory` and `enumerator` under `Shared/Core` and `Mac` were looked at).
Nor by the lock or a half-written `.<name>.blood-tmp-…`, which is beside its file: in `slots/` one left by a crash would count there as one filler more, in both apps. Since `roster.json` is kept now, A could take both numbers from it and drop the two files.

## Keychain items

All are generic passwords, never synchronised (`kSecAttrSynchronizable` false), readable when unlocked and on this device only (`kSecAttrAccessibleWhenUnlockedThisDeviceOnly`).
First the data-protection keychain, then the login keychain if the build has no entitlement (`Shared/Core/Identity.swift:48-151`). `ui_shell.keychain.Store` does the same.

| Item (account) | Swift: service, group | Where | What is in it | Blood today |
|---|---|---|---|---|
| `identity.enclave` or `identity.software` | `org.vulti.mac` (`MacShared.swift:34`, `VultiMacApp.swift:208`), no group named | `Identity.swift:228-229, 322-350` | P-256 signing key: the Enclave's handle, access control `.privateKeyUsage` alone (no Touch ID), or 32 bytes | `ui_keys.identity(store, vault_here)`, in `Real` |
| `identity.pq` | the same | `Identity.swift:232, 360-370` | ML-DSA seed, 32 bytes, **in the clear in the item** | the same |
| `quickkey.enclave` or `quickkey.software` | `org.vulti.shared`, group `<team>.org.vulti.shared` (`MacShared.swift:35-53`). Without the group: `org.vulti.mac` | `DeviceKeys.swift:122-165` | P-256 key agreement: handle, `[.privateKeyUsage, .userPresence]`, or 32 bytes | `ui_keys.quick(store, create)`: the app makes it (`Real`), AutoFill only loads it |
| `sshkey.` + 32 hex digits (SHA-256 of the public blob, first 16 bytes) | `org.vulti.mac` | `SshAgent.swift:141-191` | a byte (1 Enclave, 2 software), then the key; `[.privateKeyUsage, .userPresence]` | `ui_keys.ssh_new, ssh_keep, ssh, ssh_forget`, in `Real` |
| `get.throttle` | as the quick key's | `GetThrottle.swift:33-77`, `AppModel.swift:1143` | JSON: tries left | **joined:** `app.throttle` over `host_mac`, and AutoFill |
| `tailcat.identity` | `org.vulti.mac` | `Tailcat.swift:338, 488-507`, `AppModel.swift:1115` | JSON: node key, pre-shared key, relay | `app.net_identity`, for a store that the caller names. `test_store()` so far |
| `tailcat.identity.iroh` | `org.vulti.mac` | `Tailcat.swift:394-405` | JSON: iroh key. Only in a build with iroh | not wanted: no iroh here |
| `agent-grant` | `org.vulti.mac` | `Mac/AgentService.swift:29`, `AgentRotation.swift:270-322` | JSON: the agent's access, kept over a restart | **missing in the app.** `Store` can hold it as it is |

- **Not on the Mac:** the store with a passcode (`PasscodeKeychain`) is used by the watch alone (`Watch/WatchModel.swift:43`); the identity's copy for extensions (`Identity.swift:256`) by the iPhone alone.
- **Never replaced:** the identity's and the quick key's items are added, not set. A keychain that cannot be read is not an empty one: nothing is made then. `ui_keys` keeps both rules.
- **No group named** means the first of the app's `keychain-access-groups`, by Apple's description. The app has one, the shared one, so its own items may lie in the group that AutoFill can read too, in the Swift as here. To be looked at on the Mac; not changed.
- **CryptoKit stays Swift:** `mac/ui-shell/keys/DeviceKeys.swift` behind `vulti_keys.h`.

## Files

Folders: **S** = `~/Library/Application Support/Vulti` (`Storage.swift:265-268`), here `app.own_name.NAME`. **G** = the app group's folder (`MacShared.swift:43-48`), here of `243DQ8379V.<app.own_name.SHARED>`.

**The names (`core/own_name.blood`, 2026-12-27).** All of them are in that one file: `Vulti Blood Screens`, `org.vulti.blood.screens`, `….shared`, `com.vulti.blood.screens.host`. So the app of the screens shares nothing with the first experiment app until the owner says that it
replaces it; then the four lines change and nothing else. A bundle of another id is refused at the start, and a group of another app counts as none. **Still in common with the first app:** the Bonjour type `_vultiblood._tcp`, and the browser extension's id.

**Sockets.** The Swift removes whatever socket is at its place. Here one goes only if an earlier run of this app made it and is over: whoever listens holds `<socket>.lock` (flock) and has written into it which file its socket is. That a socket does not answer says nothing: on macOS a living app with a full queue refuses as a dead one does (`screens-mac-2.md`, finding B). Any other socket is left alone (`ui_shell.door.listening`, EADDRINUSE), the app goes on without that door and says so in English (`app.system.TAKEN`): **a text that i18n does not have, for the owner.** At the end the app
removes only the socket it made. The lock also keeps two starts in the same moment apart. **On the day this app takes the first one's name:** quit that one first; a socket it left by a crash is not ours, so the line stays until `browser.sock` and `agent.sock` are deleted by hand.
Without the group G is S (`Storage.swift:244`). Every write is whole or not at all (`.atomic`); `Folder` does that too. The Swift also asks for iOS file protection on most of them; on a Mac I know of no effect.

| Swift | Folder | Line | Name in Blood |
|---|---|---|---|
| `slots/<tag>` | S | `Storage.swift:274, 316` | `slots/<tag>` |
| `slots.<random>`, moved to `slots` once full | S | `Storage.swift:342` | not made so: the fillers are written one by one |
| `no-vault` | S | `Storage.swift:322-334` | `no-vault` |
| `blobs/<id>`; of members `member/blobs/<id>` | S | `Storage.swift:243`, `BlobStore.swift:16, 50` | `blobs/<id>`; members' none |
| `ssh-keys.json`, rights 0600 | S | `SshAgent.swift:39-49` | `ssh-keys.json`, and `ssh-device`, which the Swift has not |
| `ssh-agent.sock`, `browser.sock`, `agent.sock`, rights 0600, folder 0700 | S | `SshAgent.swift:281, 362, 383`; `BrowserBridge.swift:614-642`; `Mac/AgentService.swift:44` | doors, own names |
| `Vulti Extension`, `Vulti Extension (Firefox)` | S | `Mac/ExtensionInstall.swift:23-24` | `app.extension` |
| `quick.bin`, `quick-memo.bin`, `quick-decoy.bin`, `ssh-root.bin` | **G** | `SharedContainer.swift:28-31`, `QuickTier.swift:183, 216, 220` | the same, at the root; `quick-decoy.bin` none |
| `vault.bin`, `inbox/`, `activity.bin`, `uses.bin` | **G** | `SharedContainer.swift:33-45` | `main/…` |
| `codes-in.json`, `codes-out.json` and its lock, `device-name` | **G** | `SharedContainer.swift:369, 421-422, 607` | `main/…`, lock `codes-out.lock` |
| `roster.json`, `device.bin`, `device.json`, `main.log`, `inbox.log`, `news.json`, `activity-peers.json`, `pending.bin`, `updated.json` | **G** | `AutoSync.swift:93-99, 244, 379-383, 537` | `main/…`; the last two are not written |
| `done.json`, `peers.json`, `relay.json`, `news-uses.json` | **G** | `LockedInbox.swift:252, 265, 317, 427` | `main/…` |
| `remind-off`, `remind-asked`, `lost-kept.json` | **G** | `UnsyncedReminder.swift:36-37`, `LostDeviceViews.swift:14` | `main/…` |
| `member/`: `membership.json`, `package.bin`, `blobs.keep`, and a `vault.bin`, `inbox/`, `quick.bin` of its own | **G** | `SharedContainer.swift:313`, `Sharing.swift:320-368` | `main/member/…`, in part |
| `safari.sock` | **G** | `Mac/BrowserService.swift:36-37` | none |
| `help.json` | `~/Library/Caches` | `HelpViews.swift:854` | `help.json` at the root: S would do |
| `vulti-preview/<random>/<name>`, decrypted | temporary folder | `AppModel.swift:3122-3144` | `app.looks`, the same |
| the sharing between accounts | `/Users/Shared/Vulti` | `SharedFolder.swift:34` | none. **Never that path in the experiment** |
| settings | `UserDefaults` of the bundle id | | `ui_shell.settings` |

`tests/places_tests.blood` has every name with its place. A new name goes by the same rule without a change; add it there.

**One time for all (`Storage.swift:291-315`).** After each change and each unlock, real or decoy, the slot files are written again in a random order, and then all get one creation and one modification time, with `slots/` itself and
`quick.bin`, `quick-decoy.bin`, `activity.bin`, `uses.bin`, `main.log`, `inbox.log`, `activity-peers.json`, `news.json`, `relay.json`. `app.stored.level` does the first half, `app.places.even` the second. **Until A calls it, a real disk shows which slots were
written last.** The time is the newest that any of them has, where the Swift takes the clock's.

**Two programs, one file.** The app and AutoFill both read, change and write four files. Without a lock two at the same moment can lose one line; the Swift has one for the first alone.

| File | Held in | Still to be held, in the app |
|---|---|---|
| `main/codes-out.json` | `add_piece`, `take_pieces` | |
| `main/uses.bin` | `app.relay.add_own` | `app.beside.note_main`, where it removes the file |
| `main/roster.json` | `app.beside.note_mine` | `note_main`, `note_have`, `take_news` (all in `core/beside`), and whatever else ends in its `put(m)` |
| `main/activity.bin` | group D does it | |

The pattern: the reading AND the writing inside one call, and nothing slow in it.

```
pub fn note_have(c: app.session.Contents, now: u64) needs { app.device.Disk } { app.device.Disk.alone(ROSTER) { put_have(c, now) } }
fn put_have(c: app.session.Contents, now: u64) needs { app.device.Disk } { let .Some(m) = kept() else { return }; ...; put(m) }
```

**Never one inside another of the same name, or it waits for itself for ever.** The lock's name is the file's without its ending: `device.bin` and `device.json` have one lock, `roster.json` and `roster.count` too.

**Moving an older place.** `MacShared.migrate` (`:61-101`) and `ui_keys.move` move the quick key and three files from S to G. The experiment starts anew, so it has nothing to move unless a test copy of the Swift is taken over.
