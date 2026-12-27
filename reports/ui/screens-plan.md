# The app's screens in Blood: how much is done

2026-12-27, 02:30 UTC, main `6d32d275`. Swift read at vultisig/vulti `3f6bfc16`. The app is `blood/ui_app`.

## Answer

**Of 221 features 125 are built, 59 in part, 37 not begun.** How many are finished by the owner's measure (built and checked on a Mac, decision 42)
**is not counted row by row yet**: it is few.

"Built" means: the code is there and its tests pass on Linux, with no window.

**On a Mac** (`reports/handoff/mac/ui/screens-mac.md`, main `39020c0f`; nothing newer has run there): it linked at the first try and its window opens. In the window 7 checks
passed, 1 failed and 3 were not run: the window's size and place, menus, closing and reopening locked, the idle lock, hiding a key in a picture (rows 23, 25, 220, parts of 126 and 221).
With no window, by the scripts: 488 lines good and 2 known, 185 of 185 with two devices, 279 of 283 tests (the 4 by a path too long for macOS).
**It must not be started there in a bundle as written:** it would replace the sockets of the running signed app, and use a real keychain item. The Mac session ran a patched copy.
The failed check: after an unlock the window draws once a second until something else happens.

**It is not for a real vault yet, whatever this table says.** The program runs on a test folder and on keys in memory. The real disk and the device's own keys
are written (`core/places`, `core/device_keys`) and are not joined to the program, nor is the first question for the keys (`Keys.begin`).
Backup, import, export and the emergency key's files go by a stand-in for the file panel: by the code, those buttons open nothing on a Mac.

| Group | Built | In part | Not begun | Rows |
|---|---|---|---|---|
| A: first run, unlock, locked home, list, logins, emergency key, decoy | 43 | 27 | 19 | 89 |
| B: generator, codes, passkeys, items, files, notes, folders, health, activity | 31 | 8 | 9 | 48 |
| C: import, backup, sharing, devices, sync, inbox, co-signers | 18 | 16 | 8 | 42 |
| D: SSH agent, browser, AutoFill, agents, settings, help | 33 | 8 | 1 | 42 |
| **All** | **125** | **59** | **37** | **221** |

How it was counted: A's rows by reading the code today; B's, C's and D's from their reports (`screens-b.md`, `screens-c.md`, `screens-d.md`), and lowered to
"in part" by A where a button leads to a stand-in or cannot be pressed. So it differs from the groups' own counts: B said 28, 8 and 12 of 48; D 33, 9 and 1 of 43,
which has row 211 in it (counted here under B, built by D). Rows 86 and 87 are counted as built, by D's `core/fill`; B had them as another program's.

## Nobody has these


- **16** Unlock by a co-signer (Apple Watch) near by. Needs Bluetooth and a watch.
- **118** Take logins from Apple Passwords' "Export to app". The plan has it as Swift only.
- **172** See the vault's co-signers in Settings. C could take the list.
- **173** Remove a co-signer (it needs a new emergency key). C could take it.
- **174** Add a co-signer (Apple Watch). Needs Bluetooth and a watch.
- **214** On trial: "Use iroh as well as tailcat", with counts of each. Only with iroh.

## Not begun, and who is proposed

| # | Feature | Proposed |
|---|---|---|
| 12 | "Software key" mark when the Mac has no Secure Enclave key | A |
| 19 | The camera opens by itself when another device shows a code to scan | A, on the shell's camera view |
| 20 | Allow the camera, or open its settings when it was refused | A, on the shell's camera view |
| 21 | Show this vault's code again to link one more device while unlocked | C |
| 26 | A second copy of the app brings the first to the front and quits | shell |
| 30 | Hold Get for half a second: searches what the decoy vault shows | A |
| 36 | Show a Wi-Fi network's QR code from a found card | A |
| 40 | Drop files on the locked home to save them | A |
| 43 | Leave a shared vault from the locked home | C, with 148 |
| 49 | "2FA by kind" | A |
| 53 | A row's menu: share, decoy, move | A |
| 56 | "Preparing Get and AutoFill" and "Syncing with your other device" lines | A |
| 71 | Two devices changed one login: Update, Keep both or Discard | A, FIRST: without it an edit made while locked cannot be approved |
| 80 | Get a split code: the other device sends its half | B |
| 81 | See the code or the card's CVV here instead ("Show code") | B |
| 82 | Ask the vault's owner for a code (as a member) | B, with C's members |
| 104 | Drop files on the list, a folder, or the Dock icon; "Open With" | B |
| 107 | New note, saved as you type; an empty one goes | B; the text view: system |
| 108 | Format a note: headings, bold, italic, strike, checklist, bullets, numbers, quote, code, link, table | B; the text view: system |
| 109 | Tick a box and open a link in a note | B; the text view: system |
| 110 | Pictures inside a note | B; the text view: system |
| 111 | A note's menu: move, show in decoy, shared, delete | B |
| 130 | A new key picture goes to the other device | C |
| 131 | Make a new code and key (one-device vault); the old key stops working | A |
| 137 | In the decoy, making an emergency key looks the same, but the key is for show | A |
| 139 | Use retired logins as decoys (on by default) | A |
| 142 | Delete vault from the decoy deletes everything on this Mac | A, being built now (decision 42) |
| 148 | Take shared logins by scanning someone's code | C |
| 149 | Share with another account on this Mac; "Use" or "Not now" there | C |
| 153 | A member edits a shared note, or opens a shared file | C |
| 157 | "‹name› will refresh its key" question | C |

## In part, and what is missing

| # | Group | Feature | Missing |
|---|---|---|---|
| 4 | A | Make a one-device vault: this Mac with a QR code (and passphrase) or a picture key, both checked before the vault is saved | the keys are made and checked; saving and choosing the image go by the stand-in panel |
| 5 | A | Make a two-device vault with an emergency key | the picture key on every device; a code is offered instead (130) |
| 8 | A | Join as a new device by scanning the code of the first | no camera view: an image alone |
| 10 | A | "No vault on this device. Create one with that name?" (only on a Mac with no vault at all) | no "Create one with that name?" |
| 11 | A | Identity problem banner, "Make a new key" | the keys' layer tells a lost identity; no screen, and `Keys.begin` is not called |
| 14 | A | Unlock with another device: this Mac scans the code | no camera view: an image alone |
| 15 | A | Unlock a one-device vault: scan its QR code and type the passphrase, or use its picture key | "Choose your key" is there and cannot be pressed; no camera view |
| 17 | A | A code read from a picture or a dropped image instead of the camera | a drop is not joined to the window; reading a code in a photo is not asked of the Mac here |
| 18 | A | "Not a Vulti code" for any other code; a note for a passkey sign-in code | no line for a passkey sign-in code |
| 32 | A | A copied secret leaves the clipboard after 60 s, and at quit | cleared after 60 s by the toolkit; at quit not checked |
| 34 | A | Edit a login while locked | the edit is kept for approval, and the screen that approves it (71) is not there |
| 35 | A | Get a card, an ID, a Wi-Fi network or a secret key | the CVV of a card |
| 37 | A | A found file: "Unlock to open"; a file shared with me: Open, Save | the file's name alone: no "Unlock to open"; a shared file: 153 |
| 38 | A | See the one-time code of a found login, with its countdown | a code that needs two devices (80) |
| 39 | A | Add while locked, from +: login, note, card, file, ID, Wi-Fi, secret key | "Save to" shared logins; the note's format bar |
| 54 | A | The pill: this vault, shared, decoy, and "with me" | "decoy" and "shared" stand on the rows; the pill over the list does not |
| 57 | A | How the devices are linked (local, direct or relay), at the foot | the way (local, relay) is said in the Inbox, not at the foot of the list |
| 68 | A | When and where it was used | the uses in the vault are read; this device's own are not checked to be written and shown |
| 70 | A | Other two-factor way (text message, email, app, key) and where it goes | shown, not edited |
| 76 | B | Add a code with the camera or a picture of the QR | no camera view: an image alone |
| 79 | B | Keep the code split over two devices, or whole on one ("Code on one device") | the switch is there; this device's half is not in the locked store yet (B has it) |
| 84 | B | Import codes: Google Authenticator by camera or picture | no camera view: an image alone |
| 93 | B | Add a Wi-Fi network, by hand or from its code | no camera view: an image alone |
| 102 | B | A file not on this Mac yet says so and is fetched from another device | the page says so; that it is fetched is not shown |
| 105 | B | Add pictures from a file, Photos, or an iPhone's camera | no Continuity Camera |
| 114 | B | Move a file or folder, by menu or by dragging | no dragging |
| 115 | C | Import passwords from a CSV file | the file panel or the Trash is a stand-in: `Panels`, a test folder. by the code, nothing opens on a Mac |
| 116 | C | Import while locked: the file waits for the unlock | a file opened with the app (Open With) is not taken |
| 117 | C | Move the CSV to the Trash afterwards | the file panel or the Trash is a stand-in: `Panels`, a test folder. by the code, nothing opens on a Mac |
| 119 | C | Export everything as CSV | the file panel or the Trash is a stand-in: `Panels`, a test folder. by the code, nothing opens on a Mac |
| 120 | C | Save an encrypted backup | the file panel or the Trash is a stand-in: `Panels`, a test folder. by the code, nothing opens on a Mac |
| 121 | C | Restore from a backup into the open vault | the file panel or the Trash is a stand-in: `Panels`, a test folder. by the code, nothing opens on a Mac |
| 122 | C | Automatic backup to a folder (one-device vault): change folder, include files, stop | the file panel or the Trash is a stand-in: `Panels`, a test folder. by the code, nothing opens on a Mac |
| 124 | C | Restore on a new device from a backup and the emergency key or another device | the file panel or the Trash is a stand-in: `Panels`, a test folder. by the code, nothing opens on a Mac |
| 125 | A | Choose the key's form: a picture, or a QR with a passphrase of 8 or more | a picture for a vault of two or three devices (130) |
| 126 | A | Hide the key in a gallery picture or one of your own | the gallery is there; a picture of one's own is not |
| 127 | A | Save the key image: file, drag out, or full screen | the file panel or the Trash is a stand-in: `Panels`, a test folder. by the code, nothing opens on a Mac; no dragging out, no full screen |
| 128 | A | Check that the saved key works | the check works on an image, which comes by the stand-in panel |
| 132 | A | Keep the backup and key: the last pages of a one-device setup | its two backup buttons are there and cannot be pressed |
| 133 | A | Open the vault with the emergency key: scan, choose or drop, then the vault's name | "Choose your key" cannot be pressed; no drop, no camera view |
| 134 | A | "Opened with your key": what to do next | one line, not the page |
| 138 | A | Show an entry in the decoy | the mark is there; no way to turn it on or off |
| 144 | C | Share or stop sharing one entry | not in the row's menu (53) |
| 145 | C | Show a share code (QR, Copy code, Send code) | "Send code…" cannot be pressed: no share menu in the shell |
| 152 | C | A member's edits and new logins come back to the owner | at a scan alone, not by automatic sync |
| 156 | C | Join an existing vault as the new device | no camera view: an image alone |
| 165 | C | Sync away from home, over tailcat or iroh | tailcat ran here by itself; iroh is not in |
| 167 | C | Files follow the sync, with progress | files go; their progress is not shown |
| 168 | C | A device left behind by a key change is told so | it is refused and told; no banner |
| 169 | C | Inbox: what arrived, what waits, and the connections with their last try | the devices tried in vain, with their last try |
| 177 | D | Make an SSH key on this Mac (Secure Enclave, Touch ID) | made in memory: the Secure Enclave's layer is there and not joined to the app |
| 189 | D | Fill a one-time code; ask the other device or the owner for it | asking another device or the owner for the code |
| 197 | D | Fill a one-time code (macOS 15 or newer), waiting for the other device | a code that needs two devices finds nothing yet (79) |
| 212 | B | Last 100 events of this vault | not written: a locked code given, a device added, the decoy's count |
| 213 | D | Settings page | the decoy's switch (139) |
| 215 | D | Help topics, and (?) buttons that go after "Got it" | screenshots are not shown |
| 216 | D | Vulti Help window (Command-?) | screenshots are not shown |
| 219 | D | Eleven languages, light and dark | dates in UTC, "2 hours ago" in English alone; the menus' words are provisional |
| 221 | D | Keys: Return for the main button, Esc for Cancel, note shortcuts | a note's shortcuts, with the notes |

## Every row

**b** built, **p** in part, **–** not begun.

| Section | Built | In part | Not begun | Rows |
|---|---|---|---|---|
| First run and setup | 6 | 5 | 1 | 1 b, 2 b, 3 b, 4 p, 5 p, 6 b, 7 b, 8 p, 9 b, 10 p, 11 p, 12 – |
| Unlock and lock | 6 | 4 | 5 | 13 b, 14 p, 15 p, 16 –, 17 p, 18 p, 19 –, 20 –, 21 –, 22 b, 23 b, 24 b, 25 b, 26 –, 27 b |
| Locked home and Get | 6 | 6 | 4 | 28 b, 29 b, 30 –, 31 b, 32 p, 33 b, 34 p, 35 p, 36 –, 37 p, 38 p, 39 p, 40 –, 41 b, 42 b, 43 – |
| The list and search | 9 | 2 | 3 | 44 b, 45 b, 46 b, 47 b, 48 b, 49 –, 50 b, 51 b, 52 b, 53 –, 54 p, 55 b, 56 –, 57 p |
| Logins and editing | 11 | 2 | 1 | 58 b, 59 b, 60 b, 61 b, 62 b, 63 b, 64 b, 65 b, 66 b, 67 b, 68 p, 69 b, 70 p, 71 – |
| Passwords and generator | 3 | 0 | 0 | 72 b, 73 b, 74 b |
| One-time codes | 5 | 3 | 3 | 75 b, 76 p, 77 b, 78 b, 79 p, 80 –, 81 –, 82 –, 83 b, 84 p, 85 b |
| Passkeys | 3 | 0 | 0 | 86 b, 87 b, 88 b |
| Cards, IDs, Wi-Fi and secrets | 9 | 1 | 0 | 89 b, 90 b, 91 b, 92 b, 93 p, 94 b, 95 b, 96 b, 97 b, 98 b |
| Files, pictures and notes | 5 | 2 | 6 | 99 b, 100 b, 101 b, 102 p, 103 b, 104 –, 105 p, 106 b, 107 –, 108 –, 109 –, 110 –, 111 – |
| Folders | 2 | 1 | 0 | 112 b, 113 b, 114 p |
| Import and export | 0 | 4 | 1 | 115 p, 116 p, 117 p, 118 –, 119 p |
| Backup | 1 | 4 | 0 | 120 p, 121 p, 122 p, 123 b, 124 p |
| Emergency key | 3 | 7 | 3 | 125 p, 126 p, 127 p, 128 p, 129 b, 130 –, 131 –, 132 p, 133 p, 134 p, 135 b, 136 b, 137 – |
| Decoy vault | 2 | 1 | 2 | 138 p, 139 –, 140 b, 141 b, 142 – |
| Sharing | 5 | 3 | 3 | 143 b, 144 p, 145 p, 146 b, 147 b, 148 –, 149 –, 150 b, 151 b, 152 p, 153 – |
| Devices and joining | 7 | 1 | 1 | 154 b, 155 b, 156 p, 157 –, 158 b, 159 b, 160 b, 161 b, 162 b |
| Sync | 3 | 3 | 0 | 163 b, 164 b, 165 p, 166 b, 167 p, 168 p |
| Inbox and reminders | 2 | 1 | 0 | 169 p, 170 b, 171 b |
| Co-signers | 0 | 0 | 3 | 172 –, 173 –, 174 – |
| SSH agent | 6 | 1 | 0 | 175 b, 176 b, 177 p, 178 b, 179 b, 180 b, 181 b |
| Browser extension | 11 | 1 | 0 | 182 b, 183 b, 184 b, 185 b, 186 b, 187 b, 188 b, 189 p, 190 b, 191 b, 192 b, 193 b |
| AutoFill (system) | 3 | 1 | 0 | 194 b, 195 b, 196 b, 197 p |
| AI agent tools | 10 | 0 | 0 | 198 b, 199 b, 200 b, 201 b, 202 b, 203 b, 204 b, 205 b, 206 b, 207 b |
| Health report | 4 | 0 | 0 | 208 b, 209 b, 210 b, 211 b |
| Activity | 0 | 1 | 0 | 212 p |
| Settings, help and the app itself | 3 | 5 | 1 | 213 p, 214 –, 215 p, 216 p, 217 b, 218 b, 219 p, 220 b, 221 p |

## Built

| # | Group | Feature |
|---|---|---|
| 1 | A | "How Vulti works" sheet on the first start |
| 2 | A | Choose how many devices the vault gets: one, two or three (three recommended) |
| 3 | A | Name the vault, typed twice, with a warning that the name can't be recovered |
| 6 | A | Make a three-device vault |
| 7 | A | See each step of joining, with the device names |
| 9 | A | Cancel a setup or any other run half way |
| 13 | A | Unlock with another device: this Mac shows the code |
| 22 | A | Lock button |
| 23 | A | Locks after 15 idle minutes (10 more while a question waits, not during a run) |
| 24 | A | Locks when the Mac sleeps, the screen locks or the account switches |
| 25 | A | Locks when the window closes, and quits unless the SSH agent is on |
| 27 | A | Add device locks the open vault first, and the run goes on |
| 28 | A | Get: type a site, app or file, one device check, see the login |
| 29 | A | Get finds nothing: "None found", Add, or "Try the full site" |
| 31 | A | Reveal and copy from a found card |
| 33 | A | Get slows down after many misses or many hits |
| 41 | A | Scan, Unlock and Add vault buttons; the version at the foot |
| 42 | A | Several vaults on one Mac: each opened by its typed name, none of them listed |
| 44 | A | The list, in letter sections, with a letter grid from 40 rows |
| 45 | A | Search |
| 46 | A | Passwords or Files |
| 47 | A | Sort by name, newest, recently changed, label, user name, or retired |
| 48 | A | Show only one kind: passwords, files, 2FA, cards, IDs, Wi-Fi, notes, secrets |
| 50 | A | Recently used at the top |
| 51 | A | Several accounts of one site under one row |
| 52 | A | Groups by label or user name that fold; Show more |
| 55 | A | The + menu |
| 58 | A | Add a login |
| 59 | A | See a login |
| 60 | A | Edit a login |
| 61 | A | Delete a login |
| 62 | A | Retire a login, and restore it |
| 63 | A | Notes on a login |
| 64 | A | Other addresses of the same login |
| 65 | A | Label, from the list or "Your own" |
| 66 | A | Quick access on or off for one login |
| 67 | A | Password history |
| 69 | A | Open the site |
| 72 | B | Generate a password |
| 73 | B | Choose words (2 to 5), numbers and special characters |
| 74 | B | Strength of a password |
| 75 | B | See and copy a login's code, with its countdown |
| 77 | B | Add a code by typing the setup key |
| 78 | B | Remove a code |
| 83 | B | Add a code from an otpauth link opened on the Mac |
| 85 | B | Import codes from an Aegis, 2FAS or otpauth file |
| 86 | B | Create a passkey on a site |
| 87 | B | Sign in with a passkey |
| 88 | B | See that a login has a passkey, and remove it |
| 89 | B | Add and edit a card, with its network |
| 90 | B | Scan a card from a picture |
| 91 | B | Add an ID, with date pickers |
| 92 | B | Scan an ID from a picture |
| 94 | B | Show a Wi-Fi network's QR code |
| 95 | B | Add a private key or an API key |
| 96 | B | See, reveal and copy an item's fields |
| 97 | B | Delete an item |
| 98 | B | Up to four photos on an item |
| 99 | B | Add a file |
| 100 | B | A file over 16 MB is refused |
| 101 | B | Preview, open in Quick Look, and export a file |
| 103 | B | Rename, edit or delete a file |
| 106 | B | Look through pictures: arrows, Left and Right, Esc |
| 112 | B | Make, rename and delete a folder |
| 113 | B | Go in and out of folders |
| 123 | C | "No backup yet" banner, with Back up and "Not now" |
| 129 | A | "Saved on my other device", and "not saved" banner until checked |
| 135 | A | Add a device after opening with the key |
| 136 | A | Replace a lost device with the emergency key |
| 140 | A | Any other valid name opens the decoy vault; it looks like a real one |
| 141 | A | What is done in the decoy goes in its own activity |
| 143 | C | Choose what is shared: everything, or by kind |
| 146 | C | "Share with ‹name›?" Share or Don't |
| 147 | C | Progress of a share, files after |
| 150 | C | What a member may see and change: one page per member |
| 151 | C | Remove a member |
| 154 | C | The vault's devices, with last sync |
| 155 | C | Add a third device, or replace one |
| 158 | C | "SSH keys for two devices will stop working" question |
| 159 | C | Rename the vault |
| 160 | C | "Hasn't synced in a month. Still have it?" |
| 161 | C | Where the key is stored |
| 162 | C | Delete the vault from this Mac, by typing DELETE |
| 163 | C | Devices sync by themselves when both are open on the same network |
| 164 | C | Locked devices sync too: Get finds what the other just saved |
| 166 | C | After an unlock the link stays open and carries each change |
| 170 | C | Remind me about unsynced passwords (daily at 10:00, once a save is 12 hours old) |
| 171 | C | "Saved. Joins the vault at next unlock." and the row that waits |
| 175 | D | Turn the SSH agent on; the line for ~/.ssh/config, with Copy |
| 176 | D | Menu bar item while the agent is on; opens at login |
| 178 | D | Make an SSH key that two devices sign with |
| 179 | D | Paste an existing SSH key; copy the public key |
| 180 | D | Sign in to a server with a key on this Mac |
| 181 | D | Sign with two devices: "Sign once", "Allow for 15 minutes", Decline |
| 182 | D | Steps to add the extension, per browser |
| 183 | D | Fill a login from the popup or with Shift-Command-L |
| 184 | D | Search and copy in the popup |
| 185 | D | Add or edit a login in the popup |
| 186 | D | "Save?" after signing in with a new password |
| 187 | D | Generate a password in the page |
| 188 | D | Fill a card (vault unlocked) |
| 190 | D | Save a 2FA code from the page's QR or setup key |
| 191 | D | Fill on another address adds it to the login |
| 192 | D | Safari extension: the same popup |
| 193 | D | Only Vulti's own signed helpers may talk to the app |
| 194 | D | Turn Vulti on for Safari and apps |
| 195 | D | Fill a password in Safari or an app |
| 196 | D | A warning when the site is only similar; search for another |
| 198 | D | Connect Claude Code, Codex or another agent by the bundled helper |
| 199 | D | Allow an agent: which logins, for how long |
| 200 | D | Banner while an agent has access; End |
| 201 | D | An agent changes a password: start, fill, commit or abort |
| 202 | D | An agent checks that a login still works |
| 203 | D | An agent sorts logins: label, site, user name, second factor, note, retire |
| 204 | D | An agent moves a secret out of notes, converts an entry, adds a secret |
| 205 | D | An agent lists and settles pending saves |
| 206 | D | A bot asks for logins: allow for a day, week, month or year, or decline |
| 207 | D | Each bot's logins: ask first or always available; end access |
| 208 | B | Reused, weak and to-change passwords, with counts |
| 209 | B | Not used in six months, with Retire |
| 210 | B | Change password on the site |
| 211 | B | Check passwords against known breaches |
| 217 | D | Docs, Privacy, Terms and Version |
| 218 | D | Error message in one alert |
| 220 | D | Window at least 460 by 600; no "New" menu item |

## OUT OF DATE: the plan of 2026-12-26

Kept for its line numbers of the Swift. What it says of what is built, tested, measured or missing is no longer so.

### The order

1. **Join what has landed:** `blood/ui_shell` and `blood/ui_keys` behind `app.device.Keys`, `Panels`, `Pictures`; then `secure`'s field behind
   `app.typed` and its clipboard behind `Board`; `system`'s menus and drop.
2. **Work beside the window** (a task, its answer as a message): hide, find and stretch a key, open, the quick store, health.
3. **The transport**: `blood/net` (tailcat) and Bonjour behind `app.link.Link`. The messages are the Swift app's already, so a Blood device
   and a Swift device can then be paired with each other. That is the first check to make.
4. **What the first vault still lacks:** auto-lock, backup, restore on a new device, vaults set up on two and three devices, activity, the inbox of
   locked saves, a new code and key, rename.
5. **Files, folders, pictures; then notes.**
6. **Sharing, automatic sync, co-signers, the SSH agent, agents.** Each is mostly model and little screen.

### The hard ones

- **The note editor** (107 to 110, 221). The Swift app lays its own format over Apple's text engine (`NSTextView`). `ui` has a field of one
  line. Either an `NSTextView` is embedded (`system`: a native view in a window) or an editor of our own is written: selection, undo,
  input methods, spelling, screen readers. I would embed. No other part of the app is worth an editor of its own.
- **The camera** (14, 19, 20, 76, 84). `blood/ui_shell/camera.blood` is written and not joined; a view of it must lie in the window. Until then an image is dropped.
- **Automatic sync** (163, 164). No screen of note, and the largest model of the app.
- **The extensions** (86, 87, 182 to 197) are other programs. This app only has their pages.
- **Rows out of view.** `ui` draws, and tells a screen reader, only what is in view; `a11y` has it.

### The 33 top-level states

| Met | States | Now |
|---|---|---|
| Starting | loading, locked | **there** |
| A first vault | vaultName, emergencyForm, emergencyKey, emergencyPicture, checkKey, keepBackup, secondDevice, unlocked | **there** |
| Opening it | keyOpen, emergencyOpen, noSuchVault, hosting, scanning (no camera), working, failed, finished | **there**; approve is shown as working |
| A second device | showQR | **there** |
| No vault here | restoreOffer | the line alone; restoring is not built |
| Setup on several devices | setupQR, pictureMadeOn, noPictureHere, checkScan | not yet |
| Questions in a run | approve, refreshAsk, rootLossAsk | not yet |
| Sharing | sharing, shareAsk | not yet |
| A watch | addDeviceChoice, addWatch, spareKey, codeOpen | not yet; needs `shell`'s Bluetooth |

### The views

`struct …: View` in `apple/Shared/UI` and `apple/Mac`: 159 by my count (the brief says 157). "There" is by reading, in the shape the first path needs.

| File | Views | There | Left |
|---|---|---|---|
| RootView | 26 | 15 | asks (codes, SSH, members), shared files, sharing's lines, drop |
| Common | 11 | 10 | ButtonPair |
| EmergencyViews | 24 | 13 | watch, picture on the other device, export, full screen |
| VaultViews | 36 | 13 | files and folders, usage, sharing, SSH, activity, backup, rename |
| ItemViews | 8 | 5 | scans, the Wi-Fi code |
| HealthViews | 11 | 3 | groups, breaches, change password |
| HelpViews | 12 | 1 | all help |
| Notes, photos, files, import, inbox, backup, agents, bots, extension, lost device, camera, menus | 31 | 0 | all |

### What differs from the Swift app where it is built

**Looks**
- Drawn by `ui`: one line height, no springs, no blur, no segmented controls; the symbols are SF Symbols by name, so a Mac must show whether each is there.
- The QR code is plain squares, without the shield in its middle. The picture with the key is not shown, only a sign for it.
- Menus are drawn by the app inside its window. An error is one alert over any screen.
- Dates are in UTC and in one form for all languages.

**Doing**
- All work is on the thread that draws. The Swift app has most of it beside the window.
- A secret field can only be typed into, erased from the end, and replaced as a whole: no cursor, no paste, no input methods.
- One second device can be added to a vault on one; a vault of two or three is not extended. Its new emergency key is offered as a code, not as a picture.
- No time limits on a run and no pings on the link: a device that vanishes is noticed only by the person.
- A device whose identity key changed is refused, not asked about (`Repin`). A share from before a key change is not kept (`PrevShare`).
- The link sends summaries, not sketches, and JSON frames, not raw ones. The Swift app reads both.
- Get has no held Get, no record in the activity. A card's CVV half is not kept, so Get does not mention it.
- No auto-lock, no lock on sleep, no activity (so the decoy's activity is not kept either), no backup, no help.
- The files of the slots are all written again at each save, in an order that says nothing; the Swift app also gives them one time.

**The 4 script lines that fail:** "Backup and export" and "Activity" (not built), a new note (not built), and Unlock with no vault on the device. The last is
right: by the Swift source (`showUnlock`) that button is not there either.

### Tests

| | |
|---|---|
| Windowless tests (`test.sh`) | **21 of 21**: 2 of a vault and its keys, 3 of the QR code, 14 of screens (one sends every message to every screen), 2 of two devices in one program |
| Broken copies (`broken.sh`) | **25 of 25 caught**, each breaks one thing |
| Scripts, one device (`walk.sh`) | 486 lines good, 4 not |
| Scripts, two programs (`pair.sh`) | 185 good, 0 not |
| QR codes (`qr-check.sh`) | 97 codes of npm's encoder, 21 to 161 modules: read, and made again module for module under its mask |
| Words (`words.py`) | 179 texts, all in the app's own tables |
| Traps | none in any run |

What each screen tells a screen reader is in `reports/ui/walk/`, to be laid beside the Mac's runs. Two faults were found by these tests and mended: a change made
at the same moment on both devices did not reach the other one, and with no window host the window's loop never ended.
Get's first walk said "well" for every line and had found nothing, since the Mac's script only shows; `scripts/got.txt` now says what must be there.

### Speed and size

4 cores of a shared Xeon at 2.1 GHz, release, no window: what the thread that draws is held by.

| | One login | 10,000 logins |
|---|---|---|
| Make a code from its passphrase | 0.17 s | |
| Hide the key in a picture | **58 s** | |
| Read a picture key | 0.9 to 1.1 s | |
| Open | under 0.05 s | **7.0 to 8.1 s**, of which about 2 the quick store |
| Save one login | under 0.05 s | **3.7 s**, of which about 3.1 the quick store |
| Password health | under 0.05 s | 3.5 s |
| Lock | under 0.05 s | 0.4 s |
| Scroll, search, sort | under 0.05 s | under 0.05 s |

Most of an open is the core's check of every record (3.4 s of it in `reports/mac/speed.md`, where the Rust takes 6.2). The quick store is written whole after each change, as in
the Swift app, which does it beside the window; it is also counted twice here, for its filler.

**Stripped, Linux x86-64: 6,545,672 bytes**, everything in it: core, screens, toolkit. A program of one button and one field on the same toolkit is 1,037,096, so core and
screens are about 5.5 million together. Beside it: the Swift app's own code is 8,337,868 (arm64, screens and models, without its core). Different processors
and different contents: only a Mac build compares them. Get, Add device and the link added 449,112.

### The prototype, `blood/ui_proto`

Back to life on today's ports and Blood 0.0.23: **6 of 6** windowless tests, compiled for macos-arm64 (105 objects), not linked. Two things look different: lists by folder and label
have no letter headings, and "Weak." is a sentence of its own. Its lock file, which held 0.0.22, is gone. `ui_app` takes its place from here.
