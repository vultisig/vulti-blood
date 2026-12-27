# Screens C: devices, setup, backup, import and export

Group C's rows of `screens-plan.md`. Everything here RAN on Linux with no window, unless it says otherwise. **Nothing here has run on a Mac, and no run has gone over a network**: devices talk by a stand-in, a folder or memory (`app.link.Shelf`, `Wire`).

## What is there

| Rows | State |
|---|---|
| 120-124 Backup, automatic backup, restore | built. Restore on a new device too (docs/SPEC.md 6.27) |
| 115-119 Import and export | built. 116 is in the Swift only the exchange token that waits; 118 is the Swift's alone |
| 5, 6 A vault made on two or three devices | built, host and guest. Missing: "The picture on every device" after two; the key is offered as a code there |
| 154-162 Devices | built: the list, Add device in a vault of one, two and three, by the other device or the emergency key; Replace device; a device left behind comes back; "SSH keys for two devices will stop working"; rename on one, two and three. Missing: "<host> will refresh its key" (`Repin`), the watch |
| 163-168 Sync | the link after an unlock, to one device or two. **Automatic sync** (`core/auto`, `core/beside`, `core/brought`): built for a vault's own devices: two open ones are linked; an open one brings a locked one what Get finds, counts and lists what it has not seen, and takes in its saves; two locked ones carry each other's saves, files and records, and what a third has not seen, used or done. Missing: see "Automatic sync" |
| 169 Inbox | built: the tray with its count on the locked home and over the list; the page with Recent Activity, Pending Items and Connection. What changed on the other devices is counted and listed. Also what a locked device tells of a login used on it. And the devices dialled in vain, each with what became of the last try, and what to do about it |
| 170 The daily reminder | built: the switch in Settings, the one question, the times. The notification itself is `ui_shell.reminder`'s |
| 34, 39, 171 Saves while locked | `core/inbox.blood`: `add`, `take` at each unlock. The row that waits is built. The line "Saved. Joins the vault at next unlock." comes with the locked forms (34, 39): whoever saves there calls `app.inbox.add`, then puts `.Sharing { work: .Unsynced }` on `todo` |
| 143, 144, 150, 151 Sharing, the owner's pages | built: Settings' row, the pane with Everything and each kind, a kind's list, a member's page with its own choice, Remove; "Shared" on an entry's page and row. Missing: other accounts on this Mac (149), the row's menu and the "shared" pill over the list |
| 145, 146, 147, 152 Sharing with another person's device, the owner's side | built (`core/share.blood`, `screens/share.blood`): the code, Copy code, "Share with <name>?", the package, the files after it, the picture with its three steps, and what the owner's page says then; a member that comes back delivers its saves. **"Send code…" is there and cannot be pressed:** `ui_shell` has no share menu. |
| "A member" and "A member, while locked", the owner's side | built (`core/auto.blood`): at an open device a member's saves join, and it gets a package at each change of what it is given; at a locked one they are carried. A bot's asks go to group D. A member's ask for a code (row 82) is group B's, not joined yet |
| 148, 153 What this device does as a member | not yet |
| 172-174 Co-signers | not begun. 174 needs Bluetooth and a watch |
| The way there (Bonjour, tailcat) | joined: `app.link.Real` over `blood/net/road`, asked for with `VULTI_NET` (`l` the local network, `t` tailcat, `lt` both). `pair.sh` 185 of 185 and `trio.sh` 169 of 169 over the local network, in a namespace with loopback alone, RAN here; by tailcat the networking session ran them. Without `VULTI_NET` the program has the folder. Automatic sync goes over the road too (networking's patch); networking ran it, 26 of 26 lines each in four ways |

## How it is made

- Each run is a file of its own with no screen in it: `core/setup`, `core/adding`, `core/renaming`; `core/pair` has the handshake and the session of two guests through their host. Every message is one step, so nothing waits on the drawing thread.
- A run has its own copy of the vault, read from its slot. What the open vault saved meanwhile is read again before the run writes.
- `core/keychange` keeps the share from before a key change until every device has its new one. An unlock uses it with a device that was left behind.

## Automatic sync

A session is a state machine of its own (`app.auto.Run`), one step for each message, looked at once in every round. Records from another device join the open vault, or lie beside it
(`main/inbox.log`) until the next unlock. `Link` has four calls for it, `auto`, `met`, `done` and `tried`; `Real` answers them by the road since networking's `auto.patch`.

**For a device that is not there** (`core/relay`, `core/boxes`): a locked device says what it last saw (`asks`); an open one answers each ask with a list sealed to that device, and keeps such lists
ready for when it locks; any device carries them. A login copied, shown or filled on a locked device is told to the others (`uses`), and its activity box goes from one to the next until an open one
reads it. The app and AutoFill's extension both write some of them: each is read and written under one lock (`app.beside.change`, `app.relay`).
Files `main/relay.json`, `news-uses.json`, `uses.bin`, `device-name` and `activity-peers.json`, named and laid out as the Swift app's by READING; not compared with some it wrote.
What two devices sign with an SSH key, and what became of a bot's ask, goes over every way to the vault's own devices, links and sessions (`App.pass_own`), and first over one that has just opened.

Not there: the two queues, so that what a person waits for passes a long log (it goes first at the start of a session, and in its turn later).
**The devices' addresses** (`core/addresses`) go with an unlock by a code and with a session's first message, are passed on, and the newest wins. A setup and Add device do not say them yet: the first
unlock or session after them does. This device does not say since when it has its own (`tc_at`), which the Swift app reads as "now".
A session leaves out what is not built: a Swift device reads each of these as "not said".

## The emergency key as a picture, on every device (row 130)

After a setup of two devices the sessions stay open while the key's screens are on. Either device hides the key in a picture; the other gets it, reads it, and shows it only if it holds this
vault's key. No device goes on until all have it, and a check on one is the check of both. `core/picture_link.blood` is the messages and their rules, for a host with any number of guests;
`screens/key_pictures.blood` the screens. An export (D's run, `d_export.blood`) starts the same with `App.begin_pictures`,
on two devices and on three: there it ends with Done, but for a vault on two, where the host checks the key, and a guest too if it made the picture (`checkIfMade`).

- **The messages are the Swift app's**: `picture_made`, `picture` (pieces of 262,144 bytes, `n` and `seq`), `picture_got`, `picture_everywhere`, `key_checked`, each field read against
  `PictureKeyLink` (EmergencyKey.swift 243-706 at `3f6bfc16`) and docs/APP-PROTOCOL.md. READ: no Swift app was at the other end.
- **Checked:** the link with three devices, pieces that are missing, repeated or mixed, and the screens at the four windows and three zooms (6 fast tests); two slow ones where a key is really hidden and
  found; `picture.sh`, two programs, 38 of 38 lines in 23 s with a release build; 21 broken copies, all caught.
- **Not checked:** three programs at once with a picture; a JPEG made by macOS and read back by the other side (here the copy that goes over is a PNG, about 4 MB); the picture drawn in a window.
- Two pieces go in a round of a tenth of a second, so a PNG of 4 MB takes a second to leave.

## Checks

| | |
|---|---|
| App tests, all groups | 282 of 282 fast on `e8a8b71f`, and the 6 slow ones, each alone in a release build: 25 to 97 s with the compiling. Restoring a vault takes less than before: its pictures are 256 wide now, not 512 |
| Three devices as three programs (`trio.sh`): made on three, two and a third, renamed; an unlock after each | 169 lines, 0 wrong |
| `walk.sh`, `pair.sh`, `trio.sh` | on `e8a8b71f`: 488 good and the 2 known; 185 of 185; 169 of 169; and on `6515c2f6` 489 of 489, 185, 169. The 7 slow tests on `1d0d6df2`: all good. Pair and trio over the local network too (loopback alone) |
| Broken copies (`sharing-broken.sh`) | 61 of 61 caught, the whole list on `5a85b78a`. Two full runs that day found three lines that no test noticed: a banner too low, since the lines over the list scroll now (it has a test of its own); a limit of a sheet's width that `sheet` keeps itself (removed); and a second Lock in one turn, which cannot fail any more since Lock goes on when its last write is refused (281fc47f; removed) |
| Layout | nothing clipped and nothing over anything at six window sizes, text 0.75 to 1.6. Frames were **not** compared with the Swift app's pictures |
| Inbox and reminder | 4 tests, at the four window sizes and three zooms; 17 of 17 broken copies caught; two more screens in the screen reader's sweep, no fault |
| Automatic sync | 21 tests (`auto_tests`, `beside_tests`, `relay_tests`): two and three devices in one program, each with its own disk and keys; strangers, another vault, silence, noise, a full disk, files whole and in pieces, what goes by way of a third device; 58 of 58 broken copies caught, not all on one day |
| The user checks | 2 tests (`checks_tests`): the window goes on while the check is up; no and Cancel change nothing; 3 of 3 |
| Sharing, the owner's pages | 3 tests (`share_tests`), four more screens in the screen reader's sweep, no fault; 9 of 9 |
| Sharing with another person's device, the owner's side | 3 tests (`share_host_tests`) against a stand-in for the other device, written from `ShareGuest`; every screen at the window sizes and zooms; 14 of 14 broken copies caught. The package was opened by this core alone, never by a Swift app: `reports/handoff/mac/ui/screens-c-share.md` asks the Mac for that |
| A member in automatic sync | 3 tests (`member_tests`): at an open device, at a locked one, with a wrong key; what it says in the name of a device of the vault changes nothing, and nothing for those goes to it; 12 of 12 |

| This device as a member | 3 tests (`joined_tests`) and 2 (`with_me_tests`): two apps in one program, each with its own disk and keys; 12 of 12 and 11 of 11 broken copies caught. No Swift app has shared with it: entry `screens-c-share.md`, section 2 |
| The devices dialled in vain | 3 tests (`tries_tests`): three devices, each end of a try; 7 of 7 broken copies |
| A first sync's progress (167) | 1 test: from whom, a bar and a count over the list, part by part; an ordinary sync shows nothing; 4 of 4. The window is drawn between the parts now, where a first sync held it until all was in. It costs 2 ms a sync with 10,000 entries (release, here). The Swift app has no progress for files, only this |
| A device whose key changed (157) | 3 tests (`refresh_tests`), after `apple/Harness/RefreshTest.swift`: asked for, Cancel, Continue, both roles, a new P-256 key and a stranger refused, the decoy writes nothing; 11 of 11. The rules of `Repin` are unchanged. As in the Swift app the code of an unlock pins nobody now, and each side looks at the other's whole identity after the handshake, before `finish` or before anything that opens the vault. Not run against a Swift device |
| The open vault's code for one more device (21) and the list's foot (57) | 4 tests (`link_code_tests`): three devices, the vault stays open and both links stay; a newer link to the same device replaces the older; a stranger; 5 of 5 |
| "Send code…" | 1 test (`share_host_tests`): the code goes once to the system's menu, at the button; 3 of 3 |
| The system's panels and Trash | the tests of backup, import, export and the key's files, by `app.host`; 4 of 4. Not run on a Mac |

**The messages** are the Swift app's by reading: each `send` and `next` of Setup.swift, AddDevice.swift, EmergencyKey.swift and Unlock.swift, line by line. **No Swift device has answered one yet.** `reports/handoff/mac/ui/screens-c.md` asks the Mac for a record of what the Swift engines send, and `blood/ui_app/scripts/wire` lays this app's beside it.

## The forms that only the Swift app sent

The Mac's entry 22 laid what the Swift engines sent beside what this app sends: 27 kinds on both sides, 0 wrong, and 11 forms of six kinds that only
Swift sent. Each traced to its line, by READING, at `3f6bfc16`:

| Form | From | Here |
|---|---|---|
| `confirmed` with no `name` | a device with no name to say (Setup.swift 377, AddDevice.swift 395) | read; the name is looked for and may be missing |
| `roster` with `emergency`; and with `key_id`, `one_device` (3 forms) | Add device from a vault opened with its key (EmergencyKey.swift 1035 to 1042) | read (`Adding.new_roster`), and sent by Add device with the key |
| `done` with `key` and `partial` | the same, a one-device vault (EmergencyKey.swift 1080) | read and sent (`Adding.last`, `tell_done`) |
| `delta` with `n` | an open link says how many changes come (Link.swift 335) | read without `n`: nothing here shows the count |
| `dealing` with `shares`; `dealings` with `shares` | **a new emergency key** made with the other devices (EmergencyKey.swift 748, 922) | **not built**: row 130's run |
| `done` with `key.qr` and `key{}`, with and without `all`; `done` with `picture_key` and `partial` (3 forms) | its end (EmergencyKey.swift 845 to 850) | **not built**: the same run |

So nothing that this app takes part in today meets a form it does not know. A Swift device that makes a new emergency key and asks a Blood device for
its part cannot be helped by it yet.

## Known gaps

- Row 168 asked for a banner when a device missed a key change. The Swift app has none: it says one sentence at the unlock (Unlock.swift 383-432), and so does this app.


- The window looks every 100 ms while it waits (row 9 of `reports/net/for-the-app.md`).
- An SSH ask does not make this device dial the others at once; it goes when there is a way. The Swift app is the same.
- The activity record `device_added` is not written.
- **The inbox:** the core's own test vectors aside, its files were not compared with some the Swift app wrote. `main/roster.json` and the files beside it have not been compared with some it wrote either.
- **How the link goes** ("Connected (local)"): the road says it, "" until it knows; then nothing is said of it. The side that dialled tells the other with its `ping`, as there.
- Dates are in UTC, and "2 hours ago" is said in English alone, the day itself in other languages. `app.host` has the system's; not joined yet.
- **Still on the drawing thread:** the records of a restored backup and of other devices are put into the log beside the window or in small parts; what is written in the vault's activity (`app.shares.note`) still reads the vault again in the turn that asks, for group D's calls. This group's own go with the change they tell of.
- **The picture of a share:** the other device's ring does not swell while it is waited for, as the Swift app's does.
- **The identity on the relay** (`core/net_identity.blood`): the Swift app's account and form (Tailcat.swift:338, 487). `main` reads it before the road opens, and the layer keeps a new one in the round it comes. **The program is for test vaults, so its store is a STAND-IN, a file in the test folder beside its other keys** (`net_identity.Paper`, under a service name of its own); with a real vault it is `ui_shell`'s keychain and the Swift app's service. One difference: when the keychain does not answer at the start, the identity made for that run is not kept, so that it cannot take the place of one that is there. The Swift app would try to write its new one.

- The Swift app clears Get when a shared note's form is closed, Cancel too (RootView.swift 960); here Cancel leaves what was found, as it does for a login.
- "with me" stands in a row of its own over the list: the row of pills it belongs to (All, shared, decoy) is not here yet.

## For the owner

0. **A locked device counts its own late saves as changes from elsewhere**, in the Swift app and so here: what it saves after its `device_hello` is not in `mine` (AutoSync.swift 1624, 1826), so once the
   open device has taken it, the count and the list on the locked home include it until the next unlock. READ there, seen here in a test. `device_more` could carry `mine`; that changes a message, so it is not done.

   **An activity box that changes during a session goes with the next one alone**, there and here: a device sends its boxes when the other says what it has, and the other says that when its own changed.
   So a login used on a locked device that stays connected reaches an open one after the next connection, not at once. Sending a changed box unasked would do it, and an app of today would take it; not done, since it changes who speaks.

1. **Rename in the Swift app can lose a vault.** A device can hold more than one vault (docs/SPEC.md). A device that takes part in a rename writes the renamed vault
   into the slot of the new name without looking whether another vault is there (`VaultStore.copy`, Storage.swift:768; only the device that starts the rename looks,
   `RenameHost.checkFree`). If that device has another vault under exactly that name, that vault's copy on it is written over. A vault on this device alone is then gone but
   for a backup; one on several devices is still on the others. It needs the same name to be chosen for both, and nothing says so on any screen. READ, not run.
   Here such a device refuses before anyone has written. The messages are the same.
   **Mixed:** a Blood device that takes part refuses, the Swift device that started says the other device stopped, and the vault keeps its old name everywhere. A Swift
   device that takes part in a rename started here does as it does today: this app cannot see what that device has.
2. **A code that was refused is used up**, as in the Swift app: a device that is not one of the vault's and answers an unlock code ends that unlock. Whoever sees the code can do that. No change proposed.

3. **In the Swift app "Make key" does nothing after Add device.** A one-device vault that gets its second device makes a new key and shows the form with Picture chosen, but no picture key exists in that run
   (`setupPicture` and `pictureLink` are both nil: AppModel.swift 1656-1672, EmergencyModel.swift 484-498), so the button returns without a word. The QR code works. READ, not run.
   Here that form offers the code alone. A picture there would need `picture_key` in Add device's messages.

## Saves, unlock and Lock at 10,000 logins (decision 45)

One command times our side with the steps and logins of `reports/handoff/mac/baseline-times.md`: `sh blood/ui_app/compare.sh <vulti-ui, release> <new folder>`, then `python3 reports/handoff/mac/baseline-time/summary.py <new folder>/results.tsv`.
Not in it: a window, the graphics card, the keychain, Touch ID. The other device answers over a folder. So its launch line is not to be set beside the Swift's.

Linux, 4 cores, release, median. 1,000 logins: 5 runs before and after. 10,000: ONE run before, 3 after. "Behind" is work on another thread after the window has shown the step.

| | 1,000 before | after | 10,000 before | after |
|---|---|---|---|---|
| Code answered to list shown | not timed | 162 ms | not timed | 1.2 s |
| the same, until all is written (behind) | 427 ms | 294 ms | 4.7 s | 2.4 s |
| A login opened, its use written (behind) | 229 ms | 106 ms | 2.4 s | 0.87 s |
| A new login written (behind) | 236 ms | 109 ms | 3.0 s | 1.04 s |
| Lock | 45 ms | 6 ms | 583 ms | 28 ms |

Where it went: the vault, its decoy and the activity were each written in a round of their own over all slots, with the changed file written twice in each; a new login's use and an unlock's line made a save of their own; Get's store was built twice for each change, and each time counted its sites by a second rebuild.
Now all is settled in memory and written in one shuffled round, each slot's file once. What is sealed, and how, is as it was.

The three runs at 10,000 after were not alike (a login opened 0.83, 0.87 and 1.33 s).

One writer in the slots' folder at a time (a lock beside it, `slots.lock`): two saves at once lost one's change in the test before. Every slot's file has the same rights, 0600.

Checks: 487 fast tests, 11 slow ones, 17 broken copies new or aimed again, all caught (`tests/one_round_tests.blood`, `tests/quick_sites_tests.blood`). The files were not compared byte by byte with those of the old way: the core draws the nonces. Nothing of this was timed on a Mac.

**For the owner**
- Every slot's file, changed or not, is written alike: its bytes are put in order before its name (F_BARRIERFSYNC on a Mac), so that after a power cut each file is whole, old or new; another slot may be a second real vault. After the last one the app waits once for the medium (F_FULLFSYNC of the folder), and only then is the save done. By secure's advice: a full flush at the changed file alone would single it out, to whoever watches and perhaps in the file system's own records. That F_FULLFSYNC of one thing empties the whole of the drive's cache is Apple's description; it was not tested. The log's copy may be of the save before after a power cut. secure read the change: whoever watches the folder learns nothing new by it.
- With no random bytes for the order a save is refused before anything is written.
- A later share in the slot (a key change by another copy) is looked for only when the file's length or its first or last 64 bytes, nonce and tag, are not those this app wrote or read last. One who changes the middle of the file on purpose makes it unreadable, as before, and the next save now writes over it, where before that save was refused.

## A second and a third device: what a sync leaves in freed memory

2026-12-27, Linux x86-64, the app at 31e80414 with `--symbols`, a build without optimisation. Three programs over a folder: A and B make a vault, A saves a login whose password comes from a file, C is added, B unlocks with C.
On B and C the login is opened, revealed, its password copied, Edit opened and left; B then saves another password over it. `freed.c` looks at every block as it is given back, for 12 characters in a row of the first password.

| Looked for | A | B | C |
|---|---|---|---|
| the password | 0 places | 0 | 0 |
| control: the login's site, which is no secret | 76 | 144 | 131 |

So a save, a new device's copy of the vault, a sync and a page on the other side give back no copy of it.

The same with files and another person, main cefe68c6. A and B make a vault. A imports a CSV with the password and moves it to the Trash, saves a backup, exports everything as CSV, restores the backup, shares everything with C, which is no device of the vault, and locks.
C finds the login with Get. Looked for: 8 characters in a row of the password in freed blocks, and the whole password in all of A's writable memory.

| Looked for | A | C |
|---|---|---|
| the password in freed blocks | 0 places | 0 |
| control: the login's site | 122 | 18 |
| the password in A's memory: before the import, vault open, after Lock | 0, 3, 0 | |

A first control found nothing: it asked for 12 characters of a word of 11. With 11 it finds the above.
NOT looked at: the stack by itself, C's memory after its Get, a backup's restore on a new device, files and notes, an optimised build.
