# The ledger: how far each platform is

Built by `checks/ledger/build.py` from main 1ad837e4 (2026-12-30T07:40:59+00:00); do not edit. Released app: vultisig/vulti `3f6bfc16`. Every cell with a value has its file and commit in `ledger.tsv` and in the source lists below.

**Reading it.** *yes* needs a cited line that is still in the repository; *part* is some of the feature; *no* is a cited failure or difference; *no evidence* is neither. A test is cited, not rerun by this script. An emulator is not a device; a run of the Swift app over the Blood core is not a run of the Blood app. *Fully evidenced* is yes in all five.

**Looks right** (decision 61): on the Mac, looks like the released Mac app; on every other platform, draws as the Blood Mac app does, not as that platform's released app. **Faster** is against the released app of the platform. Linux desktop: the cloud machines are the target (decision 60). Windows: a run under Wine is not a run on Windows.

**The bar is the released apps** (decision 67), and they differ from the pin `3f6bfc16` the rows were read at. Only differences a session has written down are counted (so far rows 72-114 and 208-212, `reports/ui/screens-b.md`).

## Counts (yes, +part)

| Platform | Rows in scope | Built | Tested on Linux | Run on a Mac / device | Looks right (see key) | Faster than the released app | Fully evidenced |
|---|--:|--:|--:|--:|--:|--:|--:|
| Mac app | 219 | 209 (+9) | 136 (+79) | 33 (+72) | 0 | 0 (+7) | 0 |
| iOS app | 201 | 6 (+178) | 3 (+7) | 0 | 0 | 0 | 0 |
| Android app | 196 | 7 (+171) | 3 (+13) | 0 | 0 | 0 | 0 |
| Apple Watch app | 10 | 0 (+4) | 0 (+4) | 0 | 0 | 0 (+2) | 0 |
| Wear OS app | 10 | 0 (+4) | 0 (+3) | 0 | 0 | 0 (+1) | 0 |
| Safari extension | 30 | 0 (+1) | 0 (+1) | 0 | 0 | 0 | 0 |
| AutoFill | 20 | 3 (+9) | 2 (+10) | 0 | 0 | 0 | 0 |
| Chrome extension | 29 | 5 (+5) | 0 (+11) | 0 | 0 | 0 | 0 |
| Web demo | 221 | 158 (+51) | 110 (+37) | 0 | 0 | 0 | 0 |
| Linux desktop | 203 | 11 (+182) | 9 (+172) | 11 (+14) | 0 | 0 | 0 |
| Windows desktop | 204 | 2 (+193) | 0 (+13) | 0 (+36) | 0 | 0 (+6) | 0 |

The web demo is held against the whole list (it is no released app).

## The ten rows furthest from done

### Mac app

| # | Feature | built | linux | mac | looks | faster |
|---|---|---|---|---|---|---|
| 214 | On trial: "Use iroh as well as tailcat", with counts of each | no | no evidence | no evidence | no evidence | no evidence |
| 192 | Safari extension: the same popup | part | no evidence | part | no evidence | no evidence |
| 86 | Create a passkey on a site | part | part | no evidence | no evidence | no evidence |
| 87 | Sign in with a passkey | part | part | no evidence | no evidence | no evidence |
| 168 | A device left behind by a key change is told so | yes | no evidence | no evidence | no evidence | no evidence |
| 39 | Add while locked, from +: login, note, card, file, ID, Wi-Fi, secret key | part | part | part | no | no evidence |
| 165 | Sync away from home, over tailcat or iroh | part | part | part | no evidence | no evidence |
| 82 | Ask the vault's owner for a code (as a member) | part | yes | no evidence | no evidence | no evidence |
| 116 | Import while locked: the file waits for the unlock | part | yes | no evidence | no evidence | no evidence |
| 118 | Take logins from Apple Passwords' "Export to app" | part | yes | no evidence | no evidence | no evidence |

### iOS app

17 rows are level at the bottom; the first ten by number.

| # | Feature | built | linux | mac | looks | faster |
|---|---|---|---|---|---|---|
| 16 | Unlock by a co-signer (Apple Watch) near by | no evidence | no evidence | no evidence | no evidence | no evidence |
| 116 | Import while locked: the file waits for the unlock | no evidence | no evidence | no evidence | no evidence | no evidence |
| 118 | Take logins from Apple Passwords' "Export to app" | no evidence | no evidence | no evidence | no evidence | no evidence |
| 174 | Add a co-signer (Apple Watch) | no evidence | no evidence | no evidence | no evidence | no evidence |
| 214 | On trial: "Use iroh as well as tailcat", with counts of each | no evidence | no evidence | no evidence | no evidence | no evidence |
| IOS-3 | Set up a one-device vault that an Apple Watch opens when near, with its code as fallback | no evidence | no evidence | no evidence | no evidence | no evidence |
| IOS-4 | After that setup, make a spare picture key in case the phone is lost | no evidence | no evidence | no evidence | no evidence | no evidence |
| IOS-5 | Scan a card or ID with a live camera frame; the photo is kept with the item | no evidence | no evidence | no evidence | no evidence | no evidence |
| IOS-6 | Join a saved Wi-Fi network from its detail or found card | no evidence | no evidence | no evidence | no evidence | no evidence |
| IOS-7 | A Vulti code read by the Camera app (vulti.org/c link) opens in Vulti | no evidence | no evidence | no evidence | no evidence | no evidence |

### Android app

17 rows are level at the bottom; the first ten by number.

| # | Feature | built | linux | mac | looks | faster |
|---|---|---|---|---|---|---|
| 16 | Unlock by a co-signer (Apple Watch) near by | no | no evidence | no evidence | no evidence | no evidence |
| 37 | A found file: "Unlock to open"; a file shared with me: Open, Save | no evidence | no evidence | no evidence | no evidence | no evidence |
| 40 | Drop files on the locked home to save them | no evidence | no evidence | no evidence | no evidence | no evidence |
| 90 | Scan a card from a picture | no | no evidence | no evidence | no evidence | no evidence |
| 106 | Look through pictures: arrows, Left and Right, Esc | no | no evidence | no evidence | no evidence | no evidence |
| 174 | Add a co-signer (Apple Watch) | no | no evidence | no evidence | no evidence | no evidence |
| 214 | On trial: "Use iroh as well as tailcat", with counts of each | no | no evidence | no evidence | no evidence | no evidence |
| 216 | Vulti Help window (Command-?) | no evidence | no evidence | no evidence | no evidence | no evidence |
| AND-3 | Set up a one-device vault that a Wear OS watch opens when near, with its code as fallback | no | no evidence | no evidence | no evidence | no evidence |
| AND-4 | After that setup, make a spare picture key in case the phone is lost | no evidence | no evidence | no evidence | no evidence | no evidence |

### Apple Watch app

| # | Feature | built | linux | mac | looks | faster |
|---|---|---|---|---|---|---|
| 217 | Docs, Privacy, Terms and Version | no evidence | no evidence | no evidence | no evidence | no evidence |
| 219 | Eleven languages, light and dark | no evidence | no evidence | no evidence | no evidence | no evidence |
| WATCH-1 | Watch app: one status screen for co-signing (ready, helped, what to fix, open Vulti on the iPhone) | no evidence | no evidence | no evidence | no evidence | no evidence |
| WATCH-2 | Helps only when close by, checked by radio distance | no evidence | no evidence | no evidence | no evidence | no evidence |
| WATCH-3 | Helps only while worn and unlocked; says so when locked or without a passcode/screen lock | no evidence | no evidence | no evidence | no evidence | no evidence |
| WATCH-4 | Haptic tap on a question, and on yes or no | no evidence | no evidence | no evidence | no evidence | no evidence |
| 80 | Get a split code: the other device sends its half | part | part | no evidence | no evidence | no evidence |
| 173 | Remove a co-signer (it needs a new emergency key) | part | part | no evidence | no evidence | no evidence |
| 16 | Unlock by a co-signer (Apple Watch) near by | part | part | no evidence | no evidence | part |
| 174 | Add a co-signer (Apple Watch) | part | part | no evidence | no evidence | part |

### Wear OS app

| # | Feature | built | linux | mac | looks | faster |
|---|---|---|---|---|---|---|
| 217 | Docs, Privacy, Terms and Version | no evidence | no evidence | no evidence | no evidence | no evidence |
| 219 | Eleven languages, light and dark | no evidence | no evidence | no evidence | no evidence | no evidence |
| WEAR-1 | Watch app: one status screen for co-signing (ready, helped, what to fix, open Vulti on the phone) | no evidence | no evidence | no evidence | no evidence | no evidence |
| WEAR-2 | Helps only when close by, checked by radio distance | no evidence | no evidence | no evidence | no evidence | no evidence |
| WEAR-3 | Helps only while worn and unlocked; says so when locked or without a passcode/screen lock | no evidence | no evidence | no evidence | no evidence | no evidence |
| WEAR-4 | Haptic tap on a question, and on yes or no | no evidence | no evidence | no evidence | no evidence | no evidence |
| 80 | Get a split code: the other device sends its half | part | no evidence | no evidence | no evidence | no evidence |
| 173 | Remove a co-signer (it needs a new emergency key) | part | part | no evidence | no evidence | no evidence |
| 174 | Add a co-signer (Apple Watch) | part | part | no evidence | no evidence | no evidence |
| 16 | Unlock by a co-signer (Apple Watch) near by | part | part | no evidence | no evidence | part |

### Safari extension

29 rows are level at the bottom; the first ten by number.

| # | Feature | built | linux | mac | looks | faster |
|---|---|---|---|---|---|---|
| 28 | Get: type a site, app or file, one device check, see the login | no evidence | no evidence | no evidence | no evidence | no evidence |
| 31 | Reveal and copy from a found card | no evidence | no evidence | no evidence | no evidence | no evidence |
| 34 | Edit a login while locked | no evidence | no evidence | no evidence | no evidence | no evidence |
| 38 | See the one-time code of a found login, with its countdown | no evidence | no evidence | no evidence | no evidence | no evidence |
| 50 | Recently used at the top | no evidence | no evidence | no evidence | no evidence | no evidence |
| 72 | Generate a password | no evidence | no evidence | no evidence | no evidence | no evidence |
| 73 | Choose words (2 to 5), numbers and special characters | no evidence | no evidence | no evidence | no evidence | no evidence |
| 75 | See and copy a login's code, with its countdown | no evidence | no evidence | no evidence | no evidence | no evidence |
| 82 | Ask the vault's owner for a code (as a member) | no evidence | no evidence | no evidence | no evidence | no evidence |
| 171 | "Saved. Joins the vault at next unlock." and the row that waits | no evidence | no evidence | no evidence | no evidence | no evidence |

### AutoFill

| # | Feature | built | linux | mac | looks | faster |
|---|---|---|---|---|---|---|
| 50 | Recently used at the top | no evidence | no evidence | no evidence | no evidence | no evidence |
| 188 | Fill a card (vault unlocked) | no evidence | no evidence | no evidence | no evidence | no evidence |
| 189 | Fill a one-time code; ask the other device or the owner for it | no evidence | no evidence | no evidence | no evidence | no evidence |
| 191 | Fill on another address adds it to the login | no evidence | no evidence | no evidence | no evidence | no evidence |
| 219 | Eleven languages, light and dark | no evidence | no evidence | no evidence | no evidence | no evidence |
| AF-4 | Code field: a nearby watch gives a split code at once (Android) | no evidence | no evidence | no evidence | no evidence | no evidence |
| AF-5 | iOS 26.2+: the system's "save password" opens a prefilled Vulti save form, with Generate | no evidence | no evidence | no evidence | no evidence | no evidence |
| AF-6 | Passkeys are offered in the system sheet by name while Vulti is locked (Android, iOS, Mac) | no evidence | no evidence | no evidence | no evidence | no evidence |
| 28 | Get: type a site, app or file, one device check, see the login | part | part | no evidence | no evidence | no evidence |
| 33 | Get slows down after many misses or many hits | part | part | no evidence | no evidence | no evidence |

### Chrome extension

18 rows are level at the bottom; the first ten by number.

| # | Feature | built | linux | mac | looks | faster |
|---|---|---|---|---|---|---|
| 28 | Get: type a site, app or file, one device check, see the login | no evidence | no evidence | no evidence | no evidence | no evidence |
| 31 | Reveal and copy from a found card | no evidence | no evidence | no evidence | no evidence | no evidence |
| 34 | Edit a login while locked | no evidence | no evidence | no evidence | no evidence | no evidence |
| 38 | See the one-time code of a found login, with its countdown | no evidence | no evidence | no evidence | no evidence | no evidence |
| 50 | Recently used at the top | no evidence | no evidence | no evidence | no evidence | no evidence |
| 72 | Generate a password | no evidence | no evidence | no evidence | no evidence | no evidence |
| 73 | Choose words (2 to 5), numbers and special characters | no evidence | no evidence | no evidence | no evidence | no evidence |
| 75 | See and copy a login's code, with its countdown | no evidence | no evidence | no evidence | no evidence | no evidence |
| 82 | Ask the vault's owner for a code (as a member) | no evidence | no evidence | no evidence | no evidence | no evidence |
| 171 | "Saved. Joins the vault at next unlock." and the row that waits | no evidence | no evidence | no evidence | no evidence | no evidence |

### Web demo

12 rows are level at the bottom; the first ten by number.

| # | Feature | built | linux | mac | looks | faster |
|---|---|---|---|---|---|---|
| 11 | Identity problem banner, "Make a new key" | no | no evidence | no evidence | no evidence | no evidence |
| 16 | Unlock by a co-signer (Apple Watch) near by | no | no evidence | no evidence | no evidence | no evidence |
| 26 | A second copy of the app brings the first to the front and quits | no | no evidence | no evidence | no evidence | no evidence |
| 116 | Import while locked: the file waits for the unlock | no | no evidence | no evidence | no evidence | no evidence |
| 118 | Take logins from Apple Passwords' "Export to app" | no | no evidence | no evidence | no evidence | no evidence |
| 165 | Sync away from home, over tailcat or iroh | no | no evidence | no evidence | no evidence | no evidence |
| 172 | See the vault's co-signers in Settings | no | no evidence | no evidence | no evidence | no evidence |
| 173 | Remove a co-signer (it needs a new emergency key) | no | no evidence | no evidence | no evidence | no evidence |
| 174 | Add a co-signer (Apple Watch) | no | no evidence | no evidence | no evidence | no evidence |
| 193 | Only Vulti's own signed helpers may talk to the app | no | no evidence | no evidence | no evidence | no evidence |

### Linux desktop

| # | Feature | built | linux | mac | looks | faster |
|---|---|---|---|---|---|---|
| 20 | Allow the camera, or open its settings when it was refused | no evidence | no evidence | no evidence | no evidence | no evidence |
| 149 | Share with another account on this Mac; "Use" or "Not now" there | no | no evidence | no evidence | no evidence | no evidence |
| 214 | On trial: "Use iroh as well as tailcat", with counts of each | no evidence | no evidence | no evidence | no evidence | no evidence |
| LIN-1 | Join on a Wi-Fi item: adds the network and connects (NetworkManager) | no evidence | no evidence | no evidence | no evidence | no evidence |
| LIN-2 | Take Photo: the computer camera takes a picture for Files | no evidence | no evidence | no evidence | no evidence | no evidence |
| LIN-3 | Scan can read a code picture pasted from the clipboard | no evidence | no evidence | no evidence | no evidence | no evidence |
| LIN-4 | Menu bar (File, Vault, Help) with Ctrl+N, Ctrl+F, Ctrl+L and Ctrl+, shortcuts | no evidence | no evidence | no evidence | no evidence | no evidence |
| LIN-5 | vulti-agent: a windowless sharing member with its own MCP tools, for an AI agent on a server | no evidence | no evidence | no evidence | no evidence | no evidence |
| LIN-6 | Browser extension also registered for Flatpak Chromium browsers | no evidence | no evidence | no evidence | no evidence | no evidence |
| 211 | Check passwords against known breaches | no | part | no evidence | no evidence | no evidence |

### Windows desktop

| # | Feature | built | linux | mac | looks | faster |
|---|---|---|---|---|---|---|
| 20 | Allow the camera, or open its settings when it was refused | no evidence | no evidence | no evidence | no evidence | no evidence |
| 214 | On trial: "Use iroh as well as tailcat", with counts of each | no evidence | no evidence | no evidence | no evidence | no evidence |
| WIN-1 | Join on a Wi-Fi item: adds the network and connects (Windows WLAN) | no evidence | no evidence | no evidence | no evidence | no evidence |
| WIN-2 | Take Photo: the computer camera takes a picture for Files | no evidence | no evidence | no evidence | no evidence | no evidence |
| WIN-3 | Scan can read a code picture pasted from the clipboard | no evidence | no evidence | no evidence | no evidence | no evidence |
| WIN-4 | Menu bar (File, Vault, Help) with Ctrl+N, Ctrl+F, Ctrl+L and Ctrl+, shortcuts | no evidence | no evidence | no evidence | no evidence | no evidence |
| WIN-5 | vulti-agent: a windowless sharing member with its own MCP tools, for an AI agent on a server | no evidence | no evidence | no evidence | no evidence | no evidence |
| WIN-6 | Window is left out of screenshots and screen sharing while it shows secrets | no evidence | no evidence | no evidence | no evidence | no evidence |
| WIN-7 | Copied secrets are kept out of Windows clipboard history and cloud sync | no evidence | no evidence | no evidence | no evidence | no evidence |
| 1 | "How Vulti works" sheet on the first start | part | no evidence | no evidence | no evidence | no evidence |

## Mac app: every row

| # | Feature | built | linux | mac | looks | faster |
|---|---|---|---|---|---|---|
| 1 | "How Vulti works" sheet on the first start | yes [1] | yes [2] | part [3] | no [4] | no evidence |
| 2 | Choose how many devices the vault gets: one, two or three (three recommended) | yes [1] | yes [5] | yes [6] | no [4] | no evidence |
| 3 | Name the vault, typed twice, with a warning that the name can't be recovered | yes [1] | yes [5] | part [6] | no [4] | no evidence |
| 4 | Make a one-device vault: this Mac with a QR code (and passphrase) or a picture key, both checked before the vault is saved | yes [7] | yes [8] | yes [6] | no [4] | no evidence |
| 5 | Make a two-device vault with an emergency key | yes [9] | yes [10] | yes [11] | no evidence | no evidence |
| 6 | Make a three-device vault | yes [1] | yes [10] | yes [11] | no evidence | no evidence |
| 7 | See each step of joining, with the device names | yes [1] | yes [10] | no evidence | no evidence | no evidence |
| 8 | Join as a new device by scanning the code of the first | yes [12] | part [10] | part [13] | no evidence | no evidence |
| 9 | Cancel a setup or any other run half way | yes [1] | yes [10] | part [13] | no evidence | no evidence |
| 10 | "No vault on this device. Create one with that name?" (only on a Mac with no vault at all) | yes [14] | yes [15] | no evidence | no evidence | no evidence |
| 11 | Identity problem banner, "Make a new key" | yes [16] | yes [17] | no evidence | no evidence | no evidence |
| 12 | "Software key" mark when the Mac has no Secure Enclave key | yes [16] | part [18] | yes [13] | no evidence | no evidence |
| 13 | Unlock with another device: this Mac shows the code | yes [1] | yes [19] | yes [13] | no evidence | part [20] |
| 14 | Unlock with another device: this Mac scans the code | yes [12] | part [19] | part [13] | no evidence | no evidence |
| 15 | Unlock a one-device vault: scan its QR code and type the passphrase, or use its picture key | yes [12] | part [8] | yes [21] | no [4] | no evidence |
| 16 | Unlock by a co-signer (Apple Watch) near by | n/a: the released Mac app does not offer it |||||
| 17 | A code read from a picture or a dropped image instead of the camera | yes [12] | yes [22] | yes [23] | no evidence | no evidence |
| 18 | "Not a Vulti code" for any other code; a note for a passkey sign-in code | yes [24] | yes [12] | no evidence | no evidence | no evidence |
| 19 | The camera opens by itself when another device shows a code to scan | yes [24] | part [25] | part [26] | no evidence | no evidence |
| 20 | Allow the camera, or open its settings when it was refused | yes [27] | part [27] | part [28] | no evidence | no evidence |
| 21 | Show this vault's code again to link one more device while unlocked | yes [29] | yes [30] | no evidence | no evidence | no evidence |
| 22 | Lock button | yes [31] | yes [32] | part [33] | no evidence | part [20] |
| 23 | Locks after 15 idle minutes (10 more while a question waits, not during a run) | yes [1] | yes [34] | part [35] | no evidence | no evidence |
| 24 | Locks when the Mac sleeps, the screen locks or the account switches | yes [1] | part [36] | no evidence | no evidence | no evidence |
| 25 | Locks when the window closes, and quits unless the SSH agent is on | yes [1] | yes [34] | yes [35] | no evidence | no evidence |
| 26 | A second copy of the app brings the first to the front and quits | yes [37] | no evidence | yes [3] | no evidence | no evidence |
| 27 | Add device locks the open vault first, and the run goes on | yes [1] | yes [38] | part [39] | no evidence | no evidence |
| 28 | Get: type a site, app or file, one device check, see the login | yes [1] | yes [40] | part [41] | no [4] | no evidence |
| 29 | Get finds nothing: "None found", Add, or "Try the full site" | yes [1] | yes [42] | part [13] | no [4] | no evidence |
| 30 | Hold Get for half a second: searches what the decoy vault shows | yes [9] | yes [43] | no evidence | no evidence | no evidence |
| 31 | Reveal and copy from a found card | yes [1] | part [5] | no evidence | no [4] | no evidence |
| 32 | A copied secret leaves the clipboard after 60 s, and at quit | yes [44] | part [34] | no evidence | no evidence | no evidence |
| 33 | Get slows down after many misses or many hits | yes [1] | yes [45] | no evidence | no evidence | no evidence |
| 34 | Edit a login while locked | yes [16] | yes [42] | no evidence | no evidence | no evidence |
| 35 | Get a card, an ID, a Wi-Fi network or a secret key | yes [44] | part [43] | part [13] | no [4] | no evidence |
| 36 | Show a Wi-Fi network's QR code from a found card | yes [9] | yes [43] | no evidence | no evidence | no evidence |
| 37 | A found file: "Unlock to open"; a file shared with me: Open, Save | yes [44] | yes [46] | part [41] | no evidence | no evidence |
| 38 | See the one-time code of a found login, with its countdown | yes [44] | part [47] | no evidence | no evidence | no evidence |
| 39 | Add while locked, from +: login, note, card, file, ID, Wi-Fi, secret key | part [1] | part [42] | part [4] | no [4] | no evidence |
| 40 | Drop files on the locked home to save them | yes [9] | yes [48] | part [49] | no evidence | no evidence |
| 41 | Scan, Unlock and Add vault buttons; the version at the foot | yes [1] | part [5] | yes [3] | no [4] | no evidence |
| 42 | Several vaults on one Mac: each opened by its typed name, none of them listed | yes [1] | part [50] | no evidence | no evidence | no evidence |
| 43 | Leave a shared vault from the locked home | yes [51] | yes [46] | no evidence | no evidence | no evidence |
| 44 | The list, in letter sections, with a letter grid from 40 rows | yes [1] | yes [5] | yes [20] | no [4] | part [20] |
| 45 | Search | yes [1] | yes [5] | yes [20] | no [4] | part [20] |
| 46 | Passwords or Files | yes [1] | part [52] | part [4] | no [4] | no evidence |
| 47 | Sort by name, newest, recently changed, label, user name, or retired | yes [1] | part [53] | part [13] | no [4] | no evidence |
| 48 | Show only one kind: passwords, files, 2FA, cards, IDs, Wi-Fi, notes, secrets | yes [1] | part [53] | part [20] | no [4] | part [20] |
| 49 | "2FA by kind" | yes [44] | yes [54] | no evidence | no evidence | no evidence |
| 50 | Recently used at the top | yes [1] | yes [55] | part [23] | no [4] | no evidence |
| 51 | Several accounts of one site under one row | yes [1] | yes [56] | yes [57] | no [57] | no evidence |
| 52 | Groups by label or user name that fold; Show more | yes [1] | yes [5] | part [4] | no [4] | no evidence |
| 53 | A row's menu: share, decoy, move | yes [44] | yes [58] | no evidence | no evidence | no evidence |
| 54 | The pill: this vault, shared, decoy, and "with me" | yes [44] | yes [59] | part [4] | no [4] | no evidence |
| 55 | The + menu | yes [1] | part [5] | part [4] | no [4] | no evidence |
| 56 | "Preparing Get and AutoFill" and "Syncing with your other device" lines | yes [44] | part [54] | no evidence | no evidence | no evidence |
| 57 | How the devices are linked (local, direct or relay), at the foot | yes [29] | yes [30] | part [60] | no [4] | no evidence |
| 58 | Add a login | yes [1] | yes [61] | yes [62] | no [4] | part [63] |
| 59 | See a login | yes [64] | part [64] | yes [62] | no [4] | part [63] |
| 60 | Edit a login | yes [33] | yes [65] | yes [60] | no [4] | no evidence |
| 61 | Delete a login | yes [1] | part [8] | yes [41] | no [4] | no evidence |
| 62 | Retire a login, and restore it | part [66] | yes [67] | part [23] | no [4] | no evidence |
| 63 | Notes on a login | yes [1] | yes [8] | yes [62] | no [4] | no evidence |
| 64 | Other addresses of the same login | yes [1] | part [68] | no evidence | no evidence | no evidence |
| 65 | Label, from the list or "Your own" | yes [69] | part [53] | no [4] | no [4] | no evidence |
| 66 | Quick access on or off for one login | yes [1] | part [70] | no evidence | no evidence | no evidence |
| 67 | Password history | yes [1] | yes [67] | no evidence | no evidence | no evidence |
| 68 | When and where it was used | yes [14] | yes [71] | part [23] | no [4] | no evidence |
| 69 | Open the site | yes [1] | yes [5] | no evidence | no [4] | no evidence |
| 70 | Other two-factor way (text message, email, app, key) and where it goes | yes [14] | yes [72] | no evidence | no [4] | no evidence |
| 71 | Two devices changed one login: Update, Keep both or Discard | yes [16] | yes [73] | part [4] | no [4] | no evidence |
| 72 | Generate a password | yes [1] | yes [74] | yes [62] | no [4] | no evidence |
| 73 | Choose words (2 to 5), numbers and special characters | yes [1] | part [75] | no evidence | no evidence | no evidence |
| 74 | Strength of a password | yes [1] | part [75] | no evidence | no evidence | no evidence |
| 75 | See and copy a login's code, with its countdown | yes [1] | yes [67] | part [76] | no [4] | no [20] |
| 76 | Add a code with the camera or a picture of the QR | yes [9] | part [77] | no evidence | no evidence | no evidence |
| 77 | Add a code by typing the setup key | yes [1] | part [8] | yes [23] | no [4] | no evidence |
| 78 | Remove a code | yes [1] | yes [67] | no evidence | no evidence | no evidence |
| 79 | Keep the code split over two devices, or whole on one ("Code on one device") | yes [16] | part [47] | no evidence | no evidence | no evidence |
| 80 | Get a split code: the other device sends its half | yes [16] | yes [47] | no evidence | no evidence | no evidence |
| 81 | See the code or the card's CVV here instead ("Show code") | yes [16] | yes [47] | no evidence | no evidence | no evidence |
| 82 | Ask the vault's owner for a code (as a member) | part [78] | yes [79] | no evidence | no evidence | no evidence |
| 83 | Add a code from an otpauth link opened on the Mac | yes [1] | yes [80] | no evidence | no evidence | no evidence |
| 84 | Import codes: Google Authenticator by camera or picture | yes [9] | part [27] | part [4] | no [4] | no evidence |
| 85 | Import codes from an Aegis, 2FAS or otpauth file | yes [1] | yes [81] | no evidence | no evidence | no evidence |
| 86 | Create a passkey on a site | part [78] | part [82] | no evidence | no evidence | no evidence |
| 87 | Sign in with a passkey | part [78] | part [82] | no evidence | no evidence | no evidence |
| 88 | See that a login has a passkey, and remove it | yes [1] | yes [83] | part [4] | no [4] | no evidence |
| 89 | Add and edit a card, with its network | yes [1] | yes [84] | part [23] | no [4] | no evidence |
| 90 | Scan a card from a picture | yes [1] | part [77] | part [85] | no evidence | no evidence |
| 91 | Add an ID, with date pickers | yes [1] | yes [84] | part [4] | no [4] | no evidence |
| 92 | Scan an ID from a picture | yes [1] | part [77] | part [85] | no evidence | no evidence |
| 93 | Add a Wi-Fi network, by hand or from its code | yes [9] | yes [77] | part [23] | no [4] | no evidence |
| 94 | Show a Wi-Fi network's QR code | yes [1] | yes [84] | no evidence | no evidence | no evidence |
| 95 | Add a private key or an API key | yes [86] | yes [84] | part [4] | no [4] | no evidence |
| 96 | See, reveal and copy an item's fields | yes [1] | yes [84] | part [4] | no [4] | no evidence |
| 97 | Delete an item | yes [1] | yes [87] | no evidence | no evidence | no evidence |
| 98 | Up to four photos on an item | yes [1] | yes [87] | no evidence | no evidence | no evidence |
| 99 | Add a file | yes [1] | yes [88] | part [49] | no [4] | no evidence |
| 100 | A file over 16 MB is refused | yes [1] | yes [88] | no evidence | no evidence | no evidence |
| 101 | Preview, open in Quick Look, and export a file | yes [1] | part [89] | no evidence | no [4] | no evidence |
| 102 | A file not on this Mac yet says so and is fetched from another device | yes [9] | yes [88] | no evidence | no evidence | no evidence |
| 103 | Rename, edit or delete a file | yes [1] | yes [88] | part [4] | no [4] | no evidence |
| 104 | Drop files on the list, a folder, or the Dock icon; "Open With" | yes [9] | part [48] | part [49] | no evidence | no evidence |
| 105 | Add pictures from a file, Photos, or an iPhone's camera | yes [9] | part [90] | no evidence | no evidence | no evidence |
| 106 | Look through pictures: arrows, Left and Right, Esc | yes [1] | yes [90] | no evidence | no evidence | no evidence |
| 107 | New note, saved as you type; an empty one goes | yes [91] | yes [92] | part [23] | no [4] | no evidence |
| 108 | Format a note: headings, bold, italic, strike, checklist, bullets, numbers, quote, code, link, table | yes [91] | yes [92] | no evidence | no [4] | no evidence |
| 109 | Tick a box and open a link in a note | yes [91] | yes [92] | no evidence | no evidence | no evidence |
| 110 | Pictures inside a note | yes [91] | yes [92] | no evidence | no evidence | no evidence |
| 111 | A note's menu: move, show in decoy, shared, delete | yes [93] | part [94] | no evidence | no evidence | no evidence |
| 112 | Make, rename and delete a folder | yes [1] | yes [83] | part [4] | no [4] | no evidence |
| 113 | Go in and out of folders | yes [1] | yes [83] | part [4] | no [4] | no evidence |
| 114 | Move a file or folder, by menu or by dragging | yes [9] | part [58] | part [95] | no evidence | no evidence |
| 115 | Import passwords from a CSV file | yes [16] | yes [96] | no evidence | no evidence | no evidence |
| 116 | Import while locked: the file waits for the unlock | part [97] | yes [98] | no evidence | no evidence | no evidence |
| 117 | Move the CSV to the Trash afterwards | yes [16] | yes [96] | no evidence | no evidence | no evidence |
| 118 | Take logins from Apple Passwords' "Export to app" | part [97] | yes [98] | no evidence | no evidence | no evidence |
| 119 | Export everything as CSV | yes [16] | yes [96] | part [4] | no [4] | no evidence |
| 120 | Save an encrypted backup | yes [16] | yes [99] | part [4] | no [4] | no evidence |
| 121 | Restore from a backup into the open vault | yes [16] | yes [99] | no evidence | no evidence | no evidence |
| 122 | Automatic backup to a folder (one-device vault): change folder, include files, stop | yes [16] | part [96] | no evidence | no evidence | no evidence |
| 123 | "No backup yet" banner, with Back up and "Not now" | yes [1] | yes [96] | part [23] | no [4] | no evidence |
| 124 | Restore on a new device from a backup and the emergency key or another device | yes [51] | part [100] | no evidence | no evidence | no evidence |
| 125 | Choose the key's form: a picture, or a QR with a passphrase of 8 or more | yes [9] | yes [101] | part [6] | no [4] | no evidence |
| 126 | Hide the key in a gallery picture or one of your own | yes [102] | yes [103] | part [104] | no [4] | no evidence |
| 127 | Save the key image: file, drag out, or full screen | yes [105] | yes [106] | part [107] | no evidence | no evidence |
| 128 | Check that the saved key works | yes [102] | yes [108] | yes [6] | no [4] | no evidence |
| 129 | "Saved on my other device", and "not saved" banner until checked | yes [1] | yes [10] | yes [109] | no evidence | no evidence |
| 130 | A new key picture goes to the other device | yes [9] | yes [108] | yes [110] | no evidence | no evidence |
| 131 | Make a new code and key (one-device vault); the old key stops working | yes [9] | yes [101] | yes [26] | no evidence | no evidence |
| 132 | Keep the backup and key: the last pages of a one-device setup | yes [102] | part [103] | part [6] | no evidence | no evidence |
| 133 | Open the vault with the emergency key: scan, choose or drop, then the vault's name | yes [12] | yes [101] | part [23] | no [4] | no evidence |
| 134 | "Opened with your key": what to do next | yes [44] | part [111] | part [6] | no evidence | no evidence |
| 135 | Add a device after opening with the key | yes [1] | yes [112] | yes [39] | no evidence | no evidence |
| 136 | Replace a lost device with the emergency key | yes [1] | yes [112] | no evidence | no evidence | no evidence |
| 137 | In the decoy, making an emergency key looks the same, but the key is for show | yes [9] | yes [101] | no evidence | no evidence | no evidence |
| 138 | Show an entry in the decoy | yes [44] | yes [113] | no evidence | no [4] | no evidence |
| 139 | Use retired logins as decoys (on by default) | yes [44] | yes [113] | no evidence | no [4] | no evidence |
| 140 | Any other valid name opens the decoy vault; it looks like a real one | yes [1] | part [113] | part [13] | no evidence | no evidence |
| 141 | What is done in the decoy goes in its own activity | yes [1] | part [114] | no evidence | no evidence | no evidence |
| 142 | Delete vault from the decoy deletes everything on this Mac | yes [16] | yes [50] | no evidence | no evidence | no evidence |
| 143 | Choose what is shared: everything, or by kind | yes [1] | yes [115] | part [4] | no [4] | no evidence |
| 144 | Share or stop sharing one entry | yes [116] | yes [115] | part [41] | no [4] | no evidence |
| 145 | Show a share code (QR, Copy code, Send code) | yes [51] | yes [117] | no evidence | no evidence | no evidence |
| 146 | "Share with ‹name›?" Share or Don't | yes [1] | yes [118] | no evidence | no evidence | no evidence |
| 147 | Progress of a share, files after | yes [1] | yes [119] | no evidence | no evidence | no evidence |
| 148 | Take shared logins by scanning someone's code | yes [51] | yes [118] | no evidence | no evidence | no evidence |
| 149 | Share with another account on this Mac; "Use" or "Not now" there | yes [120] | yes [121] | no evidence | no evidence | no evidence |
| 150 | What a member may see and change: one page per member | yes [1] | yes [115] | no evidence | no evidence | no evidence |
| 151 | Remove a member | yes [1] | yes [115] | no evidence | no evidence | no evidence |
| 152 | A member's edits and new logins come back to the owner | yes [51] | part [119] | no evidence | no evidence | no evidence |
| 153 | A member edits a shared note, or opens a shared file | yes [51] | yes [46] | no evidence | no evidence | no evidence |
| 154 | The vault's devices, with last sync | yes [1] | yes [122] | no evidence | no evidence | no evidence |
| 155 | Add a third device, or replace one | yes [1] | yes [112] | part [11] | no evidence | no evidence |
| 156 | Join an existing vault as the new device | yes [12] | yes [112] | part [13] | no evidence | no evidence |
| 157 | "‹name› will refresh its key" question | yes [123] | yes [124] | no evidence | no evidence | no evidence |
| 158 | "SSH keys for two devices will stop working" question | yes [1] | yes [112] | no evidence | no evidence | no evidence |
| 159 | Rename the vault | yes [1] | yes [125] | yes [11] | no [4] | no evidence |
| 160 | "Hasn't synced in a month. Still have it?" | yes [1] | part [122] | no evidence | no evidence | no evidence |
| 161 | Where the key is stored | yes [1] | part [126] | no evidence | no evidence | no evidence |
| 162 | Delete the vault from this Mac, by typing DELETE | yes [1] | yes [50] | yes [13] | no [4] | no evidence |
| 163 | Devices sync by themselves when both are open on the same network | yes [1] | part [127] | yes [13] | no evidence | no evidence |
| 164 | Locked devices sync too: Get finds what the other just saved | yes [1] | yes [127] | part [128] | no evidence | no evidence |
| 165 | Sync away from home, over tailcat or iroh | part [1] | part [129] | part [26] | no evidence | no evidence |
| 166 | After an unlock the link stays open and carries each change | yes [1] | yes [130] | yes [13] | no evidence | no evidence |
| 167 | Files follow the sync, with progress | yes [131] | part [132] | no evidence | no evidence | no evidence |
| 168 | A device left behind by a key change is told so | yes [131] | no evidence | no evidence | no evidence | no evidence |
| 169 | Inbox: what arrived, what waits, and the connections with their last try | yes [133] | yes [134] | part [128] | no evidence | no evidence |
| 170 | Remind me about unsynced passwords (daily at 10:00, once a save is 12 hours old) | yes [1] | yes [134] | no evidence | no evidence | no evidence |
| 171 | "Saved. Joins the vault at next unlock." and the row that waits | yes [1] | yes [42] | no evidence | no evidence | no evidence |
| 172 | See the vault's co-signers in Settings | yes [9] | yes [135] | no evidence | no evidence | no evidence |
| 173 | Remove a co-signer (it needs a new emergency key) | yes [9] | yes [101] | no evidence | no evidence | no evidence |
| 174 | Add a co-signer (Apple Watch) | n/a: the released Mac app does not offer it |||||
| 175 | Turn the SSH agent on; the line for ~/.ssh/config, with Copy | yes [1] | yes [136] | part [3] | no [4] | no evidence |
| 176 | Menu bar item while the agent is on; opens at login | yes [1] | part [136] | part [3] | no evidence | no evidence |
| 177 | Make an SSH key on this Mac (Secure Enclave, Touch ID) | yes [86] | part [136] | no evidence | no [4] | no evidence |
| 178 | Make an SSH key that two devices sign with | yes [86] | yes [136] | no evidence | no [4] | no evidence |
| 179 | Paste an existing SSH key; copy the public key | yes [86] | part [136] | part [4] | no [4] | no evidence |
| 180 | Sign in to a server with a key on this Mac | yes [1] | part [137] | part [3] | no evidence | no evidence |
| 181 | Sign with two devices: "Sign once", "Allow for 15 minutes", Decline | yes [1] | yes [136] | no evidence | no evidence | no evidence |
| 182 | Steps to add the extension, per browser | yes [1] | yes [138] | part [41] | no [4] | no evidence |
| 183 | Fill a login from the popup or with Shift-Command-L | yes [1] | part [139] | no evidence | no evidence | no evidence |
| 184 | Search and copy in the popup | yes [1] | part [139] | no evidence | no evidence | no evidence |
| 185 | Add or edit a login in the popup | yes [1] | part [139] | no evidence | no evidence | no evidence |
| 186 | "Save?" after signing in with a new password | yes [1] | part [140] | no evidence | no evidence | no evidence |
| 187 | Generate a password in the page | yes [1] | part [139] | no evidence | no evidence | no evidence |
| 188 | Fill a card (vault unlocked) | yes [1] | part [139] | no evidence | no evidence | no evidence |
| 189 | Fill a one-time code; ask the other device or the owner for it | yes [9] | part [141] | no evidence | no evidence | no evidence |
| 190 | Save a 2FA code from the page's QR or setup key | yes [1] | part [142] | no evidence | no evidence | no evidence |
| 191 | Fill on another address adds it to the login | yes [1] | part [139] | no evidence | no evidence | no evidence |
| 192 | Safari extension: the same popup | part [143] | no evidence | part [33] | no evidence | no evidence |
| 193 | Only Vulti's own signed helpers may talk to the app | yes [1] | part [144] | part [33] | no evidence | no evidence |
| 194 | Turn Vulti on for Safari and apps | yes [1] | part [138] | no evidence | no evidence | no evidence |
| 195 | Fill a password in Safari or an app | yes [1] | part [82] | no evidence | no evidence | no evidence |
| 196 | A warning when the site is only similar; search for another | yes [1] | part [82] | no evidence | no evidence | no evidence |
| 197 | Fill a one-time code (macOS 15 or newer), waiting for the other device | yes [9] | part [145] | no evidence | no evidence | no evidence |
| 198 | Connect Claude Code, Codex or another agent by the bundled helper | yes [146] | yes [147] | no evidence | no evidence | no evidence |
| 199 | Allow an agent: which logins, for how long | yes [1] | yes [148] | no evidence | no evidence | no evidence |
| 200 | Banner while an agent has access; End | yes [1] | yes [149] | no evidence | no evidence | no evidence |
| 201 | An agent changes a password: start, fill, commit or abort | yes [1] | yes [148] | no evidence | no evidence | no evidence |
| 202 | An agent checks that a login still works | yes [1] | part [148] | no evidence | no evidence | no evidence |
| 203 | An agent sorts logins: label, site, user name, second factor, note, retire | yes [1] | part [148] | no evidence | no evidence | no evidence |
| 204 | An agent moves a secret out of notes, converts an entry, adds a secret | yes [1] | part [148] | no evidence | no evidence | no evidence |
| 205 | An agent lists and settles pending saves | yes [1] | part [150] | no evidence | no evidence | no evidence |
| 206 | A bot asks for logins: allow for a day, week, month or year, or decline | yes [1] | yes [151] | no evidence | no evidence | no evidence |
| 207 | Each bot's logins: ask first or always available; end access | yes [1] | yes [151] | no evidence | no evidence | no evidence |
| 208 | Reused, weak and to-change passwords, with counts | yes [1] | yes [83] | yes [23] | no [4] | no evidence |
| 209 | Not used in six months, with Retire | yes [1] | part [152] | no evidence | no evidence | no evidence |
| 210 | Change password on the site | yes [1] | yes [153] | no evidence | no evidence | no evidence |
| 211 | Check passwords against known breaches | yes [1] | part [154] | no evidence | no evidence | no evidence |
| 212 | Last 100 events of this vault | yes [155] | yes [156] | part [23] | no [4] | no evidence |
| 213 | Settings page | yes [44] | part [138] | yes [41] | no [4] | no evidence |
| 214 | On trial: "Use iroh as well as tailcat", with counts of each | no [97] | no evidence | no evidence | no evidence | no evidence |
| 215 | Help topics, and (?) buttons that go after "Got it" | yes [9] | yes [2] | part [4] | no [4] | no evidence |
| 216 | Vulti Help window (Command-?) | yes [16] | yes [138] | no evidence | no evidence | no evidence |
| 217 | Docs, Privacy, Terms and Version | yes [1] | yes [138] | no evidence | no [4] | no evidence |
| 218 | Error message in one alert | yes [1] | yes [2] | no evidence | no evidence | no evidence |
| 219 | Eleven languages, light and dark | yes [93] | part [138] | part [157] | no [4] | no evidence |
| 220 | Window at least 460 by 600; no "New" menu item | yes [1] | part [138] | yes [35] | no evidence | no evidence |
| 221 | Keys: Return for the main button, Esc for Cancel, note shortcuts | yes [16] | part [158] | part [159] | no evidence | no evidence |

Sources: [1] `reports/ui/screens-plan.md` 631ec709; [2] `blood/ui_app/tests/d_help_tests.blood` f795771e; [3] `reports/handoff/mac/ui/screens-mac-2.md` e670a325; [4] `reports/handoff/mac/ui/parity-mac.md` 812cfe94; [5] `blood/ui_app/tests/screens_tests.blood` 15cb7099; [6] `reports/handoff/mac/ui/screens-mac-3/walk-create.txt` 782f032a; [7] `blood/ui_app/tests/camera_tests.blood` f6e53e71; [8] `blood/ui_app/walk.sh` 15cb7099; [9] `reports/ui/screens-plan.md` 3b7f6f15; [10] `blood/ui_app/tests/setup_screens_tests.blood` 78930ab7; [11] `reports/handoff/mac/road-mac-3.md` 067e96f7; [12] `blood/ui_app/tests/camera_tests.blood` 7bc286f7; [13] `reports/handoff/mac/road-mac.md` 84633825; [14] `reports/ui/screens-plan.md` fab7fb82; [15] `blood/ui_app/tests/no_vault_tests.blood` f82fcdb6; [16] `reports/ui/screens-plan.md` 28d12c3a; [17] `blood/ui_app/tests/own_keys_tests.blood` 007713df; [18] `blood/ui_app/tests/list_keys_tests.blood` 61cf3021; [19] `blood/ui_app/pair.sh` 15cb7099; [20] `reports/handoff/mac/baseline-mac.md` dc1a95b9; [21] `reports/handoff/mac/road-mac-2/key/one-prr/nk2-blood.log` e1ff7a76; [22] `blood/ui_app/tests/late_tests.blood` 497bda8b; [23] `reports/handoff/mac/ui/screens-mac-3/walk-items.txt` 782f032a; [24] `reports/ui/screens-plan.md` cc99c88e; [25] `blood/ui_app/tests/scan_asks_tests.blood` 35c4124b; [26] `reports/handoff/mac/road-mac-2.md` e1ff7a76; [27] `blood/ui_app/tests/camera_tests.blood` 4c1415bf; [28] `reports/handoff/mac/QUEUE.md` 43dce7d5; [29] `reports/ui/screens-plan.md` 984dd84f; [30] `blood/ui_app/tests/link_code_tests.blood` 7a888f12; [31] `blood/ui_app/saves.blood` 8e4ba34f; [32] `blood/ui_app/tests/full_disk_tests.blood` 8e4ba34f; [33] `reports/handoff/mac/ui/system-mac-12.md` 96535024; [34] `blood/ui_app/tests/jobs_tests.blood` 281fc47f; [35] `reports/handoff/mac/ui/screens-mac.md` d5c0f931; [36] `blood/ui_app/tests/jobs_tests.blood` 225b5f86; [37] `reports/ui/screens-plan.md` d17da805; [38] `blood/ui_app/tests/checks_tests.blood` 62087181; [39] `reports/handoff/mac/road-mac/logs/blood-first-add-A-blood.log` 84633825; [40] `blood/ui_app/tests/locked_tests.blood` e81c2458; [41] `reports/handoff/mac/ui/screens-mac-3.md` 782f032a; [42] `blood/ui_app/tests/locked_tests.blood` 7a86af16; [43] `blood/ui_app/tests/get_held_tests.blood` 638832a9; [44] `reports/ui/screens-plan.md` 9dcfbe24; [45] `blood/ui_app/tests/throttle_tests.blood` 7f48349c; [46] `blood/ui_app/tests/with_me_tests.blood` 9673b501; [47] `blood/ui_app/tests/pieces_tests.blood` 69354915; [48] `blood/ui_app/tests/d_drops_tests.blood` ad171ad6; [49] `reports/handoff/mac/ui/system-mac-8.md` aca04834; [50] `blood/ui_app/tests/core_tests.blood` ab56167f; [51] `reports/ui/screens-plan.md` 1d0d6df2; [52] `blood/list_model/list_model_tests.blood` 8cb3786f; [53] `blood/list_model/list_model_tests.blood` 5af58e62; [54] `blood/ui_app/tests/ways_tests.blood` 9dcfbe24; [55] `blood/ui_app/tests/list_keys_tests.blood` d8854236; [56] `blood/ui_app/tests/site_page_tests.blood` 4862725c; [57] `reports/handoff/mac/ui/system-mac-11.md` 4095472e; [58] `blood/ui_app/tests/d_rowmenu_tests.blood` ad171ad6; [59] `blood/ui_app/tests/pills_tests.blood` 9dcfbe24; [60] `reports/handoff/mac/road-mac/logs/blood-first-unlock-A-blood.log` 84633825; [61] `blood/ui_app/tests/screens_tests.blood` 71e36c97; [62] `reports/handoff/mac/ui/screens-mac-3/walk-login.txt` 782f032a; [63] `reports/handoff/mac/baseline-mac-2.md` 54d987dc; [64] `reports/walks/README.md` fab79102; [65] `blood/ui_app/tests/full_disk_tests.blood` d6dfbcfe; [66] `blood/ui_app/screens/list.blood` 15cb7099; [67] `blood/ui_app/tests/items_tests.blood` 5cc38fe8; [68] `blood/ui_app/tests/whole_tests.blood` cedcc5d5; [69] `blood/ui_app/screens/menus.blood` fcccac0e; [70] `blood/ui_app/tests/quick_sites_tests.blood` 470ed17c; [71] `blood/ui_app/tests/uses_tests.blood` 53d863ac; [72] `blood/ui_app/tests/factor_tests.blood` 750d54fa; [73] `blood/ui_app/tests/held_tests.blood` 6fce80f4; [74] `blood/ui_app/tests/whole_tests.blood` f3c0a379; [75] `blood/genpass/genpass_tests.blood` 4cb1240b; [76] `reports/handoff/mac/ui/render-mac-5.md` 782f032a; [77] `blood/ui_app/tests/scan_tests.blood` 008b261a; [78] `reports/ui/screens-b.md` c0194985; [79] `blood/ui_app/tests/asks_tests.blood` 4d967106; [80] `blood/ui_app/tests/add_code_tests.blood` fbeb6b57; [81] `blood/ui_app/tests/import_codes_tests.blood` 929cb7a0; [82] `blood/ui_app/tests/d_fill_tests.blood` cad54a94; [83] `blood/ui_app/tests/items_tests.blood` 7a22e39e; [84] `blood/ui_app/tests/items_tests.blood` ca99f05a; [85] `reports/handoff/mac/ui/shell-mac-3.md` d5c0f931; [86] `reports/ui/screens-plan.md` 9585768a; [87] `blood/ui_app/tests/photos_tests.blood` 149baaf7; [88] `blood/ui_app/tests/files_tests.blood` 1b74868d; [89] `blood/ui_app/tests/files_tests.blood` 7cb45e7f; [90] `blood/ui_app/tests/pictures_tests.blood` 9ad89787; [91] `reports/ui/screens-plan.md` c0194985; [92] `reports/ui/screens-d.md` c0194985; [93] `reports/ui/screens-plan.md` ae4e32ef; [94] `blood/ui_app/tests/d_note_tests.blood` 887cb104; [95] `reports/handoff/mac/ui/system-mac-10.md` cefa77b4; [96] `blood/ui_app/tests/backup_tests.blood` ab84f3f8; [97] `reports/ui/screens-plan.md` b4cca77a; [98] `blood/ui_app/tests/exchange_tests.blood` b4cca77a; [99] `blood/ui_app/tests/keep_tests.blood` bbe856ee; [100] `blood/ui_app/tests/restore_tests.blood` c0be053a; [101] `blood/ui_app/tests/d_export_tests.blood` a314b769; [102] `reports/ui/screens-plan.md` 5b090509; [103] `blood/ui_app/tests/images_tests.blood` 5b090509; [104] `reports/handoff/mac/ui/system-mac-9.md` 9ea6db30; [105] `reports/ui/screens-plan.md` 101b3163; [106] `blood/ui_app/tests/key_drag_tests.blood` 101b3163; [107] `reports/handoff/mac/QUEUE.md` 89cfa48a; [108] `blood/ui_app/tests/key_pictures_tests.blood` e348a23c; [109] `reports/handoff/mac/road-mac-2/pair/keepA.txt` e1ff7a76; [110] `reports/handoff/mac/road-mac-4.md` 54d987dc; [111] `blood/ui_app/tests/two_tests.blood` 9bf5f959; [112] `blood/ui_app/tests/adding_tests.blood` 68c6269a; [113] `blood/ui_app/tests/decoy_tests.blood` 9dcfbe24; [114] `blood/ui_app/tests/activity_tests.blood` 7a3a3e8a; [115] `blood/ui_app/tests/share_tests.blood` dc02aab7; [116] `reports/ui/screens-plan.md` 98ee999e; [117] `blood/ui_app/tests/share_host_tests.blood` 9673b501; [118] `blood/ui_app/tests/joined_tests.blood` 284fc0f3; [119] `blood/ui_app/tests/share_host_tests.blood` 610dfc45; [120] `reports/ui/screens-plan.md` 3262ca5e; [121] `blood/ui_app/tests/d_accounts_tests.blood` 38ffb63e; [122] `blood/ui_app/tests/devices_tests.blood` ab84f3f8; [123] `reports/ui/screens-plan.md` 357a3612; [124] `blood/ui_app/tests/refresh_tests.blood` 357a3612; [125] `blood/ui_app/tests/renaming_tests.blood` 2d562622; [126] `blood/ui_app/tests/devices_tests.blood` 95e67588; [127] `blood/ui_app/tests/auto_tests.blood` d0cf1368; [128] `reports/handoff/mac/road-mac/logs/swift-first-sync-B-blood.log` 84633825; [129] `checks/net/road/app.sh` b1bb32ca; [130] `blood/ui_app/tests/two_tests.blood` 15cb7099; [131] `reports/ui/screens-plan.md` 5dd9fc5c; [132] `blood/ui_app/tests/auto_tests.blood` bd1e2f04; [133] `reports/ui/screens-plan.md` 7ee244a8; [134] `blood/ui_app/tests/inbox_screens_tests.blood` a86fa88b; [135] `blood/ui_app/tests/d_cosign_tests.blood` 72e30392; [136] `blood/ui_app/tests/d_ssh_tests.blood` 7c3d24cf; [137] `blood/ui_app/helpers-check.py` 7c3d24cf; [138] `blood/ui_app/tests/d_settings_tests.blood` f795771e; [139] `blood/ui_app/tests/d_work_tests.blood` 52fe74dc; [140] `blood/ui_app/tests/d_fill_tests.blood` f9f33a91; [141] `blood/ui_app/tests/d_ways_tests.blood` ada53904; [142] `blood/ui_app/tests/core_tests.blood` 82185b04; [143] `reports/ext/report.md` 8820301d; [144] `blood/ui_app/helpers-check.py` a5d29897; [145] `mac/ui-shell/extensions/fill/fill_test.c` fae9ed54; [146] `reports/ui/screens-d.md` a8b46671; [147] `blood/ui_app/tests/d_setup_tests.blood` a8b46671; [148] `blood/ui_app/tests/d_agent_tests.blood` f0e73918; [149] `blood/ui_app/tests/d_agent_tests.blood` a5d29897; [150] `blood/helpers/agent/desk_tests.blood` 89bc4f03; [151] `blood/ui_app/tests/d_bots_tests.blood` 09e26dff; [152] `blood/ui_app/tests/reach_tests.blood` 1447ea7a; [153] `blood/ui_app/tests/files_tests.blood` 4e32f2cf; [154] `blood/ui_app/tests/d_breach_tests.blood` b753457d; [155] `reports/ui/screens-plan.md` 1447ea7a; [156] `blood/actlog/activity_tests.blood` 01abd9fd; [157] `reports/handoff/mac/i18n-mac.md` cefa77b4; [158] `blood/ui_app/tests/return_tests.blood` d4811225; [159] `reports/handoff/mac/ui/a11y-mac-4.md` e9f510aa

## iOS app: every row

| # | Feature | built | linux | mac | looks | faster |
|---|---|---|---|---|---|---|
| 1 | "How Vulti works" sheet on the first start | yes [1] | yes [2] | no evidence | no evidence | no evidence |
| 2 | Choose how many devices the vault gets: one, two or three (three recommended) | yes [3] | no evidence | no evidence | no evidence | no evidence |
| 3 | Name the vault, typed twice, with a warning that the name can't be recovered | yes [3] | part [4] | no evidence | no evidence | no evidence |
| 4 | Make a one-device vault: this Mac with a QR code (and passphrase) or a picture key, both checked before the vault is saved | part [3] | yes [5] | no evidence | no evidence | no evidence |
| 5 | Make a two-device vault with an emergency key | part [3] | no evidence | no evidence | no evidence | no evidence |
| 6 | Make a three-device vault | part [3] | no evidence | no evidence | no evidence | no evidence |
| 7 | See each step of joining, with the device names | part [3] | no evidence | no evidence | no evidence | no evidence |
| 8 | Join as a new device by scanning the code of the first | part [3] | no evidence | no evidence | no evidence | no evidence |
| 9 | Cancel a setup or any other run half way | part [3] | no evidence | no evidence | no evidence | no evidence |
| 10 | "No vault on this device. Create one with that name?" (only on a Mac with no vault at all) | part [3] | no evidence | no evidence | no evidence | no evidence |
| 11 | Identity problem banner, "Make a new key" | part [3] | no evidence | no evidence | no evidence | no evidence |
| 12 | "Software key" mark when the Mac has no Secure Enclave key | part [3] | no evidence | no evidence | no evidence | no evidence |
| 13 | Unlock with another device: this Mac shows the code | part [3] | no evidence | no evidence | no evidence | no evidence |
| 14 | Unlock with another device: this Mac scans the code | part [3] | no evidence | no evidence | no evidence | no evidence |
| 15 | Unlock a one-device vault: scan its QR code and type the passphrase, or use its picture key | part [3] | part [6] | no evidence | no evidence | no evidence |
| 16 | Unlock by a co-signer (Apple Watch) near by | no evidence | no evidence | no evidence | no evidence | no evidence |
| 17 | A code read from a picture or a dropped image instead of the camera | part [3] | no evidence | no evidence | no evidence | no evidence |
| 18 | "Not a Vulti code" for any other code; a note for a passkey sign-in code | part [3] | no evidence | no evidence | no evidence | no evidence |
| 19 | The camera opens by itself when another device shows a code to scan | part [3] | no evidence | no evidence | no evidence | no evidence |
| 20 | Allow the camera, or open its settings when it was refused | part [3] | no evidence | no evidence | no evidence | no evidence |
| 21 | Show this vault's code again to link one more device while unlocked | part [3] | no evidence | no evidence | no evidence | no evidence |
| 22 | Lock button | part [3] | no evidence | no evidence | no evidence | no evidence |
| 23 | Locks after 15 idle minutes (10 more while a question waits, not during a run) | part [3] | no evidence | no evidence | no evidence | no evidence |
| 24 | Locks when the Mac sleeps, the screen locks or the account switches | part [7] | part [2] | no evidence | no evidence | no evidence |
| 27 | Add device locks the open vault first, and the run goes on | part [3] | no evidence | no evidence | no evidence | no evidence |
| 28 | Get: type a site, app or file, one device check, see the login | part [3] | no evidence | no evidence | no evidence | no evidence |
| 29 | Get finds nothing: "None found", Add, or "Try the full site" | part [3] | no evidence | no evidence | no evidence | no evidence |
| 30 | Hold Get for half a second: searches what the decoy vault shows | part [3] | no evidence | no evidence | no evidence | no evidence |
| 31 | Reveal and copy from a found card | part [3] | no evidence | no evidence | no evidence | no evidence |
| 32 | A copied secret leaves the clipboard after 60 s, and at quit | yes [7] | no evidence | no evidence | no evidence | no evidence |
| 33 | Get slows down after many misses or many hits | part [3] | no evidence | no evidence | no evidence | no evidence |
| 34 | Edit a login while locked | part [3] | no evidence | no evidence | no evidence | no evidence |
| 35 | Get a card, an ID, a Wi-Fi network or a secret key | part [3] | no evidence | no evidence | no evidence | no evidence |
| 36 | Show a Wi-Fi network's QR code from a found card | part [3] | no evidence | no evidence | no evidence | no evidence |
| 37 | A found file: "Unlock to open"; a file shared with me: Open, Save | part [3] | no evidence | no evidence | no evidence | no evidence |
| 38 | See the one-time code of a found login, with its countdown | part [3] | no evidence | no evidence | no evidence | no evidence |
| 39 | Add while locked, from +: login, note, card, file, ID, Wi-Fi, secret key | part [3] | no evidence | no evidence | no evidence | no evidence |
| 40 | Drop files on the locked home to save them | part [3] | no evidence | no evidence | no evidence | no evidence |
| 41 | Scan, Unlock and Add vault buttons; the version at the foot | part [3] | no evidence | no evidence | no evidence | no evidence |
| 42 | Several vaults on one Mac: each opened by its typed name, none of them listed | part [3] | no evidence | no evidence | no evidence | no evidence |
| 43 | Leave a shared vault from the locked home | part [3] | no evidence | no evidence | no evidence | no evidence |
| 44 | The list, in letter sections, with a letter grid from 40 rows | part [3] | no evidence | no evidence | no evidence | no evidence |
| 45 | Search | part [3] | no evidence | no evidence | no evidence | no evidence |
| 46 | Passwords or Files | part [3] | no evidence | no evidence | no evidence | no evidence |
| 47 | Sort by name, newest, recently changed, label, user name, or retired | part [3] | no evidence | no evidence | no evidence | no evidence |
| 48 | Show only one kind: passwords, files, 2FA, cards, IDs, Wi-Fi, notes, secrets | part [3] | no evidence | no evidence | no evidence | no evidence |
| 49 | "2FA by kind" | part [3] | no evidence | no evidence | no evidence | no evidence |
| 50 | Recently used at the top | part [3] | no evidence | no evidence | no evidence | no evidence |
| 51 | Several accounts of one site under one row | part [3] | no evidence | no evidence | no evidence | no evidence |
| 52 | Groups by label or user name that fold; Show more | part [3] | no evidence | no evidence | no evidence | no evidence |
| 53 | A row's menu: share, decoy, move | part [3] | no evidence | no evidence | no evidence | no evidence |
| 54 | The pill: this vault, shared, decoy, and "with me" | part [3] | no evidence | no evidence | no evidence | no evidence |
| 55 | The + menu | part [3] | no evidence | no evidence | no evidence | no evidence |
| 56 | "Preparing Get and AutoFill" and "Syncing with your other device" lines | part [3] | no evidence | no evidence | no evidence | no evidence |
| 57 | How the devices are linked (local, direct or relay), at the foot | part [3] | no evidence | no evidence | no evidence | no evidence |
| 58 | Add a login | yes [3] | yes [4] | no evidence | no evidence | no evidence |
| 59 | See a login | yes [3] | part [6] | no evidence | no evidence | no evidence |
| 60 | Edit a login | part [3] | no evidence | no evidence | no evidence | no evidence |
| 61 | Delete a login | part [3] | no evidence | no evidence | no evidence | no evidence |
| 62 | Retire a login, and restore it | part [3] | no evidence | no evidence | no evidence | no evidence |
| 63 | Notes on a login | part [3] | no evidence | no evidence | no evidence | no evidence |
| 64 | Other addresses of the same login | part [3] | no evidence | no evidence | no evidence | no evidence |
| 65 | Label, from the list or "Your own" | part [3] | no evidence | no evidence | no evidence | no evidence |
| 66 | Quick access on or off for one login | part [3] | no evidence | no evidence | no evidence | no evidence |
| 67 | Password history | part [3] | no evidence | no evidence | no evidence | no evidence |
| 68 | When and where it was used | part [3] | no evidence | no evidence | no evidence | no evidence |
| 69 | Open the site | part [3] | no evidence | no evidence | no evidence | no evidence |
| 70 | Other two-factor way (text message, email, app, key) and where it goes | part [3] | no evidence | no evidence | no evidence | no evidence |
| 71 | Two devices changed one login: Update, Keep both or Discard | part [3] | no evidence | no evidence | no evidence | no evidence |
| 72 | Generate a password | part [3] | no evidence | no evidence | no evidence | no evidence |
| 73 | Choose words (2 to 5), numbers and special characters | part [3] | no evidence | no evidence | no evidence | no evidence |
| 74 | Strength of a password | part [3] | no evidence | no evidence | no evidence | no evidence |
| 75 | See and copy a login's code, with its countdown | part [3] | no evidence | no evidence | no evidence | no evidence |
| 76 | Add a code with the camera or a picture of the QR | part [3] | no evidence | no evidence | no evidence | no evidence |
| 77 | Add a code by typing the setup key | part [3] | no evidence | no evidence | no evidence | no evidence |
| 78 | Remove a code | part [3] | no evidence | no evidence | no evidence | no evidence |
| 79 | Keep the code split over two devices, or whole on one ("Code on one device") | part [3] | no evidence | no evidence | no evidence | no evidence |
| 80 | Get a split code: the other device sends its half | part [3] | no evidence | no evidence | no evidence | no evidence |
| 81 | See the code or the card's CVV here instead ("Show code") | part [3] | no evidence | no evidence | no evidence | no evidence |
| 82 | Ask the vault's owner for a code (as a member) | part [3] | no evidence | no evidence | no evidence | no evidence |
| 83 | Add a code from an otpauth link opened on the Mac | part [3] | no evidence | no evidence | no evidence | no evidence |
| 84 | Import codes: Google Authenticator by camera or picture | part [3] | no evidence | no evidence | no evidence | no evidence |
| 85 | Import codes from an Aegis, 2FAS or otpauth file | part [3] | no evidence | no evidence | no evidence | no evidence |
| 88 | See that a login has a passkey, and remove it | part [3] | no evidence | no evidence | no evidence | no evidence |
| 89 | Add and edit a card, with its network | part [3] | no evidence | no evidence | no evidence | no evidence |
| 90 | Scan a card from a picture | part [3] | no evidence | no evidence | no evidence | no evidence |
| 91 | Add an ID, with date pickers | part [3] | no evidence | no evidence | no evidence | no evidence |
| 92 | Scan an ID from a picture | part [3] | no evidence | no evidence | no evidence | no evidence |
| 93 | Add a Wi-Fi network, by hand or from its code | part [3] | no evidence | no evidence | no evidence | no evidence |
| 94 | Show a Wi-Fi network's QR code | part [3] | no evidence | no evidence | no evidence | no evidence |
| 95 | Add a private key or an API key | part [3] | no evidence | no evidence | no evidence | no evidence |
| 96 | See, reveal and copy an item's fields | part [3] | no evidence | no evidence | no evidence | no evidence |
| 97 | Delete an item | part [3] | no evidence | no evidence | no evidence | no evidence |
| 98 | Up to four photos on an item | part [3] | no evidence | no evidence | no evidence | no evidence |
| 99 | Add a file | part [3] | no evidence | no evidence | no evidence | no evidence |
| 100 | A file over 16 MB is refused | part [3] | no evidence | no evidence | no evidence | no evidence |
| 101 | Preview, open in Quick Look, and export a file | part [3] | no evidence | no evidence | no evidence | no evidence |
| 102 | A file not on this Mac yet says so and is fetched from another device | part [3] | no evidence | no evidence | no evidence | no evidence |
| 103 | Rename, edit or delete a file | part [3] | no evidence | no evidence | no evidence | no evidence |
| 104 | Drop files on the list, a folder, or the Dock icon; "Open With" | part [3] | no evidence | no evidence | no evidence | no evidence |
| 105 | Add pictures from a file, Photos, or an iPhone's camera | part [3] | no evidence | no evidence | no evidence | no evidence |
| 106 | Look through pictures: arrows, Left and Right, Esc | part [3] | no evidence | no evidence | no evidence | no evidence |
| 107 | New note, saved as you type; an empty one goes | part [3] | no evidence | no evidence | no evidence | no evidence |
| 108 | Format a note: headings, bold, italic, strike, checklist, bullets, numbers, quote, code, link, table | part [3] | no evidence | no evidence | no evidence | no evidence |
| 109 | Tick a box and open a link in a note | part [3] | no evidence | no evidence | no evidence | no evidence |
| 110 | Pictures inside a note | part [3] | no evidence | no evidence | no evidence | no evidence |
| 111 | A note's menu: move, show in decoy, shared, delete | part [3] | no evidence | no evidence | no evidence | no evidence |
| 112 | Make, rename and delete a folder | part [3] | no evidence | no evidence | no evidence | no evidence |
| 113 | Go in and out of folders | part [3] | no evidence | no evidence | no evidence | no evidence |
| 114 | Move a file or folder, by menu or by dragging | part [3] | no evidence | no evidence | no evidence | no evidence |
| 115 | Import passwords from a CSV file | part [3] | no evidence | no evidence | no evidence | no evidence |
| 116 | Import while locked: the file waits for the unlock | no evidence | no evidence | no evidence | no evidence | no evidence |
| 117 | Move the CSV to the Trash afterwards | part [3] | no evidence | no evidence | no evidence | no evidence |
| 118 | Take logins from Apple Passwords' "Export to app" | no evidence | no evidence | no evidence | no evidence | no evidence |
| 119 | Export everything as CSV | part [3] | no evidence | no evidence | no evidence | no evidence |
| 120 | Save an encrypted backup | part [3] | no evidence | no evidence | no evidence | no evidence |
| 121 | Restore from a backup into the open vault | part [3] | no evidence | no evidence | no evidence | no evidence |
| 122 | Automatic backup to a folder (one-device vault): change folder, include files, stop | part [3] | no evidence | no evidence | no evidence | no evidence |
| 123 | "No backup yet" banner, with Back up and "Not now" | part [3] | no evidence | no evidence | no evidence | no evidence |
| 124 | Restore on a new device from a backup and the emergency key or another device | part [3] | no evidence | no evidence | no evidence | no evidence |
| 125 | Choose the key's form: a picture, or a QR with a passphrase of 8 or more | part [3] | no evidence | no evidence | no evidence | no evidence |
| 126 | Hide the key in a gallery picture or one of your own | part [3] | no evidence | no evidence | no evidence | no evidence |
| 127 | Save the key image: file, drag out, or full screen | part [3] | no evidence | no evidence | no evidence | no evidence |
| 128 | Check that the saved key works | part [3] | no evidence | no evidence | no evidence | no evidence |
| 129 | "Saved on my other device", and "not saved" banner until checked | part [3] | no evidence | no evidence | no evidence | no evidence |
| 130 | A new key picture goes to the other device | part [3] | no evidence | no evidence | no evidence | no evidence |
| 131 | Make a new code and key (one-device vault); the old key stops working | part [3] | no evidence | no evidence | no evidence | no evidence |
| 132 | Keep the backup and key: the last pages of a one-device setup | part [3] | no evidence | no evidence | no evidence | no evidence |
| 133 | Open the vault with the emergency key: scan, choose or drop, then the vault's name | part [3] | no evidence | no evidence | no evidence | no evidence |
| 134 | "Opened with your key": what to do next | part [3] | no evidence | no evidence | no evidence | no evidence |
| 135 | Add a device after opening with the key | part [3] | no evidence | no evidence | no evidence | no evidence |
| 136 | Replace a lost device with the emergency key | part [3] | no evidence | no evidence | no evidence | no evidence |
| 137 | In the decoy, making an emergency key looks the same, but the key is for show | part [3] | no evidence | no evidence | no evidence | no evidence |
| 138 | Show an entry in the decoy | part [3] | no evidence | no evidence | no evidence | no evidence |
| 139 | Use retired logins as decoys (on by default) | part [3] | no evidence | no evidence | no evidence | no evidence |
| 140 | Any other valid name opens the decoy vault; it looks like a real one | part [3] | no evidence | no evidence | no evidence | no evidence |
| 141 | What is done in the decoy goes in its own activity | part [3] | no evidence | no evidence | no evidence | no evidence |
| 142 | Delete vault from the decoy deletes everything on this Mac | part [3] | no evidence | no evidence | no evidence | no evidence |
| 143 | Choose what is shared: everything, or by kind | part [3] | no evidence | no evidence | no evidence | no evidence |
| 144 | Share or stop sharing one entry | part [3] | no evidence | no evidence | no evidence | no evidence |
| 145 | Show a share code (QR, Copy code, Send code) | part [3] | no evidence | no evidence | no evidence | no evidence |
| 146 | "Share with ‹name›?" Share or Don't | part [3] | no evidence | no evidence | no evidence | no evidence |
| 147 | Progress of a share, files after | part [3] | no evidence | no evidence | no evidence | no evidence |
| 148 | Take shared logins by scanning someone's code | part [3] | no evidence | no evidence | no evidence | no evidence |
| 150 | What a member may see and change: one page per member | part [3] | no evidence | no evidence | no evidence | no evidence |
| 151 | Remove a member | part [3] | no evidence | no evidence | no evidence | no evidence |
| 152 | A member's edits and new logins come back to the owner | part [3] | no evidence | no evidence | no evidence | no evidence |
| 153 | A member edits a shared note, or opens a shared file | part [3] | no evidence | no evidence | no evidence | no evidence |
| 154 | The vault's devices, with last sync | part [3] | no evidence | no evidence | no evidence | no evidence |
| 155 | Add a third device, or replace one | part [3] | no evidence | no evidence | no evidence | no evidence |
| 156 | Join an existing vault as the new device | part [3] | no evidence | no evidence | no evidence | no evidence |
| 157 | "‹name› will refresh its key" question | part [3] | no evidence | no evidence | no evidence | no evidence |
| 158 | "SSH keys for two devices will stop working" question | part [3] | no evidence | no evidence | no evidence | no evidence |
| 159 | Rename the vault | part [3] | no evidence | no evidence | no evidence | no evidence |
| 160 | "Hasn't synced in a month. Still have it?" | part [3] | no evidence | no evidence | no evidence | no evidence |
| 161 | Where the key is stored | part [3] | no evidence | no evidence | no evidence | no evidence |
| 162 | Delete the vault from this Mac, by typing DELETE | part [3] | no evidence | no evidence | no evidence | no evidence |
| 163 | Devices sync by themselves when both are open on the same network | part [3] | no evidence | no evidence | no evidence | no evidence |
| 164 | Locked devices sync too: Get finds what the other just saved | part [3] | no evidence | no evidence | no evidence | no evidence |
| 165 | Sync away from home, over tailcat or iroh | part [3] | no evidence | no evidence | no evidence | no evidence |
| 166 | After an unlock the link stays open and carries each change | part [3] | no evidence | no evidence | no evidence | no evidence |
| 167 | Files follow the sync, with progress | part [3] | no evidence | no evidence | no evidence | no evidence |
| 168 | A device left behind by a key change is told so | part [3] | no evidence | no evidence | no evidence | no evidence |
| 169 | Inbox: what arrived, what waits, and the connections with their last try | part [3] | no evidence | no evidence | no evidence | no evidence |
| 170 | Remind me about unsynced passwords (daily at 10:00, once a save is 12 hours old) | part [3] | no evidence | no evidence | no evidence | no evidence |
| 171 | "Saved. Joins the vault at next unlock." and the row that waits | part [3] | no evidence | no evidence | no evidence | no evidence |
| 172 | See the vault's co-signers in Settings | part [3] | no evidence | no evidence | no evidence | no evidence |
| 173 | Remove a co-signer (it needs a new emergency key) | part [3] | no evidence | no evidence | no evidence | no evidence |
| 174 | Add a co-signer (Apple Watch) | no evidence | no evidence | no evidence | no evidence | no evidence |
| 178 | Make an SSH key that two devices sign with | part [3] | no evidence | no evidence | no evidence | no evidence |
| 179 | Paste an existing SSH key; copy the public key | part [3] | no evidence | no evidence | no evidence | no evidence |
| 181 | Sign with two devices: "Sign once", "Allow for 15 minutes", Decline | part [3] | no evidence | no evidence | no evidence | no evidence |
| 194 | Turn Vulti on for Safari and apps | part [8] | no evidence | no evidence | no evidence | no evidence |
| 206 | A bot asks for logins: allow for a day, week, month or year, or decline | part [3] | no evidence | no evidence | no evidence | no evidence |
| 207 | Each bot's logins: ask first or always available; end access | part [3] | no evidence | no evidence | no evidence | no evidence |
| 208 | Reused, weak and to-change passwords, with counts | part [3] | no evidence | no evidence | no evidence | no evidence |
| 209 | Not used in six months, with Retire | part [3] | no evidence | no evidence | no evidence | no evidence |
| 210 | Change password on the site | part [3] | no evidence | no evidence | no evidence | no evidence |
| 211 | Check passwords against known breaches | part [3] | no evidence | no evidence | no evidence | no evidence |
| 212 | Last 100 events of this vault | part [3] | no evidence | no evidence | no evidence | no evidence |
| 213 | Settings page | part [3] | no evidence | no evidence | no evidence | no evidence |
| 214 | On trial: "Use iroh as well as tailcat", with counts of each | no evidence | no evidence | no evidence | no evidence | no evidence |
| 215 | Help topics, and (?) buttons that go after "Got it" | part [3] | part [9] | no evidence | no evidence | no evidence |
| 216 | Vulti Help window (Command-?) | part [3] | no evidence | no evidence | no evidence | no evidence |
| 217 | Docs, Privacy, Terms and Version | part [3] | no evidence | no evidence | no evidence | no evidence |
| 218 | Error message in one alert | part [3] | no evidence | no evidence | no evidence | no evidence |
| 219 | Eleven languages, light and dark | part [3] | no evidence | no evidence | no evidence | no evidence |
| IOS-1 | Share sheet "Vulti" action on a web address: Get the login and copy it, without opening the app | part [10] | part [11] | no evidence | no evidence | no evidence |
| IOS-2 | Share sheet "Vulti" action: New login for the shared page, saved while locked | part [10] | part [11] | no evidence | no evidence | no evidence |
| IOS-3 | Set up a one-device vault that an Apple Watch opens when near, with its code as fallback | no evidence | no evidence | no evidence | no evidence | no evidence |
| IOS-4 | After that setup, make a spare picture key in case the phone is lost | no evidence | no evidence | no evidence | no evidence | no evidence |
| IOS-5 | Scan a card or ID with a live camera frame; the photo is kept with the item | no evidence | no evidence | no evidence | no evidence | no evidence |
| IOS-6 | Join a saved Wi-Fi network from its detail or found card | no evidence | no evidence | no evidence | no evidence | no evidence |
| IOS-7 | A Vulti code read by the Camera app (vulti.org/c link) opens in Vulti | no evidence | no evidence | no evidence | no evidence | no evidence |
| IOS-8 | A passkey sign-in code scanned in Vulti is handed on to the system, or explained | no evidence | no evidence | no evidence | no evidence | no evidence |
| IOS-9 | Get a login's one-time code from the Apple Watch near by | no evidence | no evidence | no evidence | no evidence | no evidence |
| IOS-10 | Take Photo from the + menu, straight into the vault | no evidence | no evidence | no evidence | no evidence | no evidence |
| IOS-11 | Pinch to zoom a photo in the gallery | no evidence | no evidence | no evidence | no evidence | no evidence |
| IOS-12 | A plain cover hides the app's content in the app switcher | no evidence | no evidence | no evidence | no evidence | no evidence |
| IOS-13 | The screen stays awake while codes, pairing or key work are on it | no evidence | no evidence | no evidence | no evidence | no evidence |
| IOS-14 | Haptic feedback on taps, success and errors | no evidence | no evidence | no evidence | no evidence | no evidence |

Sources: [1] `reports/handoff/ios/first-screen-1.md` 790e8f4b; [2] `ios/ui_shell/entry_tests.blood` 4cdc84f2; [3] `reports/handoff/ios/sim-1.md` 851f2431; [4] `ios/ui_shell/scripts/first.txt` 4cdc84f2; [5] `ios/ui_shell/scripts/first.txt` 75a87709; [6] `ios/ui_shell/scripts/again.txt` 4cdc84f2; [7] `reports/handoff/ios/stage-2.md` 86724012; [8] `ios/ext/AutoFill.m` c10c1433; [9] `blood/ui_app/tests/os_names.blood` 248fcada; [10] `ios/ext/sheet.blood` c10c1433; [11] `ios/ext/check/sheet_test.c` c10c1433

## Android app: every row

| # | Feature | built | linux | mac | looks | faster |
|---|---|---|---|---|---|---|
| 1 | "How Vulti works" sheet on the first start | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 2 | Choose how many devices the vault gets: one, two or three (three recommended) | part [1] | part [1] | no evidence | no evidence | no evidence |
| 3 | Name the vault, typed twice, with a warning that the name can't be recovered | part [1] | part [1] | no evidence | no evidence | no evidence |
| 4 | Make a one-device vault: this Mac with a QR code (and passphrase) or a picture key, both checked before the vault is saved | part [1] | part [1] | no evidence | no evidence | no evidence |
| 5 | Make a two-device vault with an emergency key | part [2] | no evidence | no evidence | no evidence | no evidence |
| 6 | Make a three-device vault | part [2] | no evidence | no evidence | no evidence | no evidence |
| 7 | See each step of joining, with the device names | part [3] | no evidence | no evidence | no evidence | no evidence |
| 8 | Join as a new device by scanning the code of the first | part [3] | no evidence | no evidence | no evidence | no evidence |
| 9 | Cancel a setup or any other run half way | part [2] | no evidence | no evidence | no evidence | no evidence |
| 10 | "No vault on this device. Create one with that name?" (only on a Mac with no vault at all) | part [2] | no evidence | no evidence | no evidence | no evidence |
| 11 | Identity problem banner, "Make a new key" | part [4] | no evidence | no evidence | no evidence | no evidence |
| 12 | "Software key" mark when the Mac has no Secure Enclave key | part [4] | no evidence | no evidence | no evidence | no evidence |
| 13 | Unlock with another device: this Mac shows the code | part [3] | no evidence | no evidence | no evidence | no evidence |
| 14 | Unlock with another device: this Mac scans the code | part [3] | no evidence | no evidence | no evidence | no evidence |
| 15 | Unlock a one-device vault: scan its QR code and type the passphrase, or use its picture key | part [4] | part [5] | no evidence | no evidence | no evidence |
| 16 | Unlock by a co-signer (Apple Watch) near by | no [4] | no evidence | no evidence | no evidence | no evidence |
| 17 | A code read from a picture or a dropped image instead of the camera | yes [3] | part [5] | no evidence | no evidence | no evidence |
| 18 | "Not a Vulti code" for any other code; a note for a passkey sign-in code | part [3] | no evidence | no evidence | no evidence | no evidence |
| 19 | The camera opens by itself when another device shows a code to scan | part [3] | no evidence | no evidence | no evidence | no evidence |
| 20 | Allow the camera, or open its settings when it was refused | part [3] | no evidence | no evidence | no evidence | no evidence |
| 21 | Show this vault's code again to link one more device while unlocked | part [2] | no evidence | no evidence | no evidence | no evidence |
| 22 | Lock button | part [2] | no evidence | no evidence | no evidence | no evidence |
| 23 | Locks after 15 idle minutes (10 more while a question waits, not during a run) | part [3] | no evidence | no evidence | no evidence | no evidence |
| 24 | Locks when the Mac sleeps, the screen locks or the account switches | part [3] | no evidence | no evidence | no evidence | no evidence |
| 27 | Add device locks the open vault first, and the run goes on | part [2] | no evidence | no evidence | no evidence | no evidence |
| 28 | Get: type a site, app or file, one device check, see the login | part [4] | no evidence | no evidence | no evidence | no evidence |
| 29 | Get finds nothing: "None found", Add, or "Try the full site" | part [2] | no evidence | no evidence | no evidence | no evidence |
| 30 | Hold Get for half a second: searches what the decoy vault shows | part [2] | no evidence | no evidence | no evidence | no evidence |
| 31 | Reveal and copy from a found card | part [2] | no evidence | no evidence | no evidence | no evidence |
| 32 | A copied secret leaves the clipboard after 60 s, and at quit | part [4] | no evidence | no evidence | no evidence | no evidence |
| 33 | Get slows down after many misses or many hits | part [2] | no evidence | no evidence | no evidence | no evidence |
| 34 | Edit a login while locked | part [2] | no evidence | no evidence | no evidence | no evidence |
| 35 | Get a card, an ID, a Wi-Fi network or a secret key | part [2] | no evidence | no evidence | no evidence | no evidence |
| 36 | Show a Wi-Fi network's QR code from a found card | part [2] | no evidence | no evidence | no evidence | no evidence |
| 37 | A found file: "Unlock to open"; a file shared with me: Open, Save | no evidence | no evidence | no evidence | no evidence | no evidence |
| 38 | See the one-time code of a found login, with its countdown | part [2] | no evidence | no evidence | no evidence | no evidence |
| 39 | Add while locked, from +: login, note, card, file, ID, Wi-Fi, secret key | part [2] | no evidence | no evidence | no evidence | no evidence |
| 40 | Drop files on the locked home to save them | no evidence | no evidence | no evidence | no evidence | no evidence |
| 41 | Scan, Unlock and Add vault buttons; the version at the foot | part [1] | part [1] | no evidence | no evidence | no evidence |
| 42 | Several vaults on one Mac: each opened by its typed name, none of them listed | part [2] | no evidence | no evidence | no evidence | no evidence |
| 43 | Leave a shared vault from the locked home | part [2] | no evidence | no evidence | no evidence | no evidence |
| 44 | The list, in letter sections, with a letter grid from 40 rows | part [1] | part [1] | no evidence | no evidence | no evidence |
| 45 | Search | part [2] | no evidence | no evidence | no evidence | no evidence |
| 46 | Passwords or Files | part [2] | no evidence | no evidence | no evidence | no evidence |
| 47 | Sort by name, newest, recently changed, label, user name, or retired | part [2] | no evidence | no evidence | no evidence | no evidence |
| 48 | Show only one kind: passwords, files, 2FA, cards, IDs, Wi-Fi, notes, secrets | part [2] | no evidence | no evidence | no evidence | no evidence |
| 50 | Recently used at the top | part [2] | no evidence | no evidence | no evidence | no evidence |
| 51 | Several accounts of one site under one row | part [2] | no evidence | no evidence | no evidence | no evidence |
| 52 | Groups by label or user name that fold; Show more | part [2] | no evidence | no evidence | no evidence | no evidence |
| 53 | A row's menu: share, decoy, move | part [2] | no evidence | no evidence | no evidence | no evidence |
| 54 | The pill: this vault, shared, decoy, and "with me" | part [2] | no evidence | no evidence | no evidence | no evidence |
| 55 | The + menu | part [2] | no evidence | no evidence | no evidence | no evidence |
| 56 | "Preparing Get and AutoFill" and "Syncing with your other device" lines | part [2] | no evidence | no evidence | no evidence | no evidence |
| 57 | How the devices are linked (local, direct or relay), at the foot | part [2] | no evidence | no evidence | no evidence | no evidence |
| 58 | Add a login | part [2] | no evidence | no evidence | no evidence | no evidence |
| 59 | See a login | part [1] | part [1] | no evidence | no evidence | no evidence |
| 60 | Edit a login | part [2] | no evidence | no evidence | no evidence | no evidence |
| 61 | Delete a login | part [2] | no evidence | no evidence | no evidence | no evidence |
| 62 | Retire a login, and restore it | part [2] | no evidence | no evidence | no evidence | no evidence |
| 63 | Notes on a login | part [2] | no evidence | no evidence | no evidence | no evidence |
| 64 | Other addresses of the same login | part [2] | no evidence | no evidence | no evidence | no evidence |
| 65 | Label, from the list or "Your own" | part [2] | no evidence | no evidence | no evidence | no evidence |
| 66 | Quick access on or off for one login | part [2] | no evidence | no evidence | no evidence | no evidence |
| 67 | Password history | part [2] | no evidence | no evidence | no evidence | no evidence |
| 68 | When and where it was used | part [2] | no evidence | no evidence | no evidence | no evidence |
| 69 | Open the site | part [4] | no evidence | no evidence | no evidence | no evidence |
| 70 | Other two-factor way (text message, email, app, key) and where it goes | part [2] | no evidence | no evidence | no evidence | no evidence |
| 71 | Two devices changed one login: Update, Keep both or Discard | part [2] | no evidence | no evidence | no evidence | no evidence |
| 72 | Generate a password | part [4] | no evidence | no evidence | no evidence | no evidence |
| 73 | Choose words (2 to 5), numbers and special characters | part [2] | no evidence | no evidence | no evidence | no evidence |
| 74 | Strength of a password | part [2] | no evidence | no evidence | no evidence | no evidence |
| 75 | See and copy a login's code, with its countdown | part [2] | no evidence | no evidence | no evidence | no evidence |
| 76 | Add a code with the camera or a picture of the QR | part [6] | part [5] | no evidence | no evidence | no evidence |
| 77 | Add a code by typing the setup key | part [2] | no evidence | no evidence | no evidence | no evidence |
| 78 | Remove a code | part [2] | no evidence | no evidence | no evidence | no evidence |
| 79 | Keep the code split over two devices, or whole on one ("Code on one device") | part [2] | no evidence | no evidence | no evidence | no evidence |
| 80 | Get a split code: the other device sends its half | part [2] | no evidence | no evidence | no evidence | no evidence |
| 81 | See the code or the card's CVV here instead ("Show code") | part [2] | no evidence | no evidence | no evidence | no evidence |
| 82 | Ask the vault's owner for a code (as a member) | part [2] | no evidence | no evidence | no evidence | no evidence |
| 83 | Add a code from an otpauth link opened on the Mac | yes [2] | no evidence | no evidence | no evidence | no evidence |
| 84 | Import codes: Google Authenticator by camera or picture | part [2] | no evidence | no evidence | no evidence | no evidence |
| 85 | Import codes from an Aegis, 2FAS or otpauth file | part [2] | no evidence | no evidence | no evidence | no evidence |
| 88 | See that a login has a passkey, and remove it | part [2] | no evidence | no evidence | no evidence | no evidence |
| 89 | Add and edit a card, with its network | part [2] | no evidence | no evidence | no evidence | no evidence |
| 90 | Scan a card from a picture | no [4] | no evidence | no evidence | no evidence | no evidence |
| 91 | Add an ID, with date pickers | part [2] | no evidence | no evidence | no evidence | no evidence |
| 92 | Scan an ID from a picture | no [4] | part [5] | no evidence | no evidence | no evidence |
| 93 | Add a Wi-Fi network, by hand or from its code | part [6] | part [5] | no evidence | no evidence | no evidence |
| 94 | Show a Wi-Fi network's QR code | part [2] | no evidence | no evidence | no evidence | no evidence |
| 95 | Add a private key or an API key | part [2] | no evidence | no evidence | no evidence | no evidence |
| 96 | See, reveal and copy an item's fields | part [4] | no evidence | no evidence | no evidence | no evidence |
| 97 | Delete an item | part [2] | no evidence | no evidence | no evidence | no evidence |
| 98 | Up to four photos on an item | part [2] | no evidence | no evidence | no evidence | no evidence |
| 99 | Add a file | part [4] | no evidence | no evidence | no evidence | no evidence |
| 100 | A file over 16 MB is refused | part [2] | no evidence | no evidence | no evidence | no evidence |
| 101 | Preview, open in Quick Look, and export a file | part [4] | no evidence | no evidence | no evidence | no evidence |
| 102 | A file not on this Mac yet says so and is fetched from another device | part [2] | no evidence | no evidence | no evidence | no evidence |
| 103 | Rename, edit or delete a file | part [2] | no evidence | no evidence | no evidence | no evidence |
| 104 | Drop files on the list, a folder, or the Dock icon; "Open With" | part [2] | no evidence | no evidence | no evidence | no evidence |
| 105 | Add pictures from a file, Photos, or an iPhone's camera | part [4] | no evidence | no evidence | no evidence | no evidence |
| 106 | Look through pictures: arrows, Left and Right, Esc | no [4] | no evidence | no evidence | no evidence | no evidence |
| 107 | New note, saved as you type; an empty one goes | part [2] | no evidence | no evidence | no evidence | no evidence |
| 108 | Format a note: headings, bold, italic, strike, checklist, bullets, numbers, quote, code, link, table | part [2] | no evidence | no evidence | no evidence | no evidence |
| 109 | Tick a box and open a link in a note | part [2] | no evidence | no evidence | no evidence | no evidence |
| 110 | Pictures inside a note | part [2] | no evidence | no evidence | no evidence | no evidence |
| 111 | A note's menu: move, show in decoy, shared, delete | part [2] | no evidence | no evidence | no evidence | no evidence |
| 112 | Make, rename and delete a folder | part [2] | no evidence | no evidence | no evidence | no evidence |
| 113 | Go in and out of folders | part [2] | no evidence | no evidence | no evidence | no evidence |
| 114 | Move a file or folder, by menu or by dragging | part [2] | no evidence | no evidence | no evidence | no evidence |
| 115 | Import passwords from a CSV file | part [2] | no evidence | no evidence | no evidence | no evidence |
| 117 | Move the CSV to the Trash afterwards | part [2] | no evidence | no evidence | no evidence | no evidence |
| 119 | Export everything as CSV | part [4] | no evidence | no evidence | no evidence | no evidence |
| 120 | Save an encrypted backup | part [4] | no evidence | no evidence | no evidence | no evidence |
| 121 | Restore from a backup into the open vault | part [4] | no evidence | no evidence | no evidence | no evidence |
| 122 | Automatic backup to a folder (one-device vault): change folder, include files, stop | part [4] | no evidence | no evidence | no evidence | no evidence |
| 123 | "No backup yet" banner, with Back up and "Not now" | part [2] | no evidence | no evidence | no evidence | no evidence |
| 124 | Restore on a new device from a backup and the emergency key or another device | part [2] | no evidence | no evidence | no evidence | no evidence |
| 125 | Choose the key's form: a picture, or a QR with a passphrase of 8 or more | part [1] | part [1] | no evidence | no evidence | no evidence |
| 126 | Hide the key in a gallery picture or one of your own | part [4] | no evidence | no evidence | no evidence | no evidence |
| 127 | Save the key image: file, drag out, or full screen | part [4] | no evidence | no evidence | no evidence | no evidence |
| 128 | Check that the saved key works | part [2] | no evidence | no evidence | no evidence | no evidence |
| 129 | "Saved on my other device", and "not saved" banner until checked | part [2] | no evidence | no evidence | no evidence | no evidence |
| 130 | A new key picture goes to the other device | part [2] | no evidence | no evidence | no evidence | no evidence |
| 131 | Make a new code and key (one-device vault); the old key stops working | part [2] | no evidence | no evidence | no evidence | no evidence |
| 132 | Keep the backup and key: the last pages of a one-device setup | part [2] | no evidence | no evidence | no evidence | no evidence |
| 133 | Open the vault with the emergency key: scan, choose or drop, then the vault's name | part [3] | no evidence | no evidence | no evidence | no evidence |
| 134 | "Opened with your key": what to do next | part [2] | no evidence | no evidence | no evidence | no evidence |
| 135 | Add a device after opening with the key | part [2] | no evidence | no evidence | no evidence | no evidence |
| 136 | Replace a lost device with the emergency key | part [2] | no evidence | no evidence | no evidence | no evidence |
| 137 | In the decoy, making an emergency key looks the same, but the key is for show | part [2] | no evidence | no evidence | no evidence | no evidence |
| 138 | Show an entry in the decoy | part [2] | no evidence | no evidence | no evidence | no evidence |
| 139 | Use retired logins as decoys (on by default) | part [2] | no evidence | no evidence | no evidence | no evidence |
| 140 | Any other valid name opens the decoy vault; it looks like a real one | part [2] | no evidence | no evidence | no evidence | no evidence |
| 141 | What is done in the decoy goes in its own activity | part [2] | no evidence | no evidence | no evidence | no evidence |
| 142 | Delete vault from the decoy deletes everything on this Mac | part [2] | no evidence | no evidence | no evidence | no evidence |
| 143 | Choose what is shared: everything, or by kind | part [3] | no evidence | no evidence | no evidence | no evidence |
| 144 | Share or stop sharing one entry | part [3] | no evidence | no evidence | no evidence | no evidence |
| 145 | Show a share code (QR, Copy code, Send code) | part [3] | no evidence | no evidence | no evidence | no evidence |
| 146 | "Share with ‹name›?" Share or Don't | part [3] | no evidence | no evidence | no evidence | no evidence |
| 147 | Progress of a share, files after | part [3] | no evidence | no evidence | no evidence | no evidence |
| 148 | Take shared logins by scanning someone's code | part [3] | no evidence | no evidence | no evidence | no evidence |
| 150 | What a member may see and change: one page per member | part [3] | no evidence | no evidence | no evidence | no evidence |
| 151 | Remove a member | part [3] | no evidence | no evidence | no evidence | no evidence |
| 152 | A member's edits and new logins come back to the owner | part [3] | no evidence | no evidence | no evidence | no evidence |
| 153 | A member edits a shared note, or opens a shared file | part [3] | no evidence | no evidence | no evidence | no evidence |
| 154 | The vault's devices, with last sync | part [3] | no evidence | no evidence | no evidence | no evidence |
| 155 | Add a third device, or replace one | part [3] | no evidence | no evidence | no evidence | no evidence |
| 156 | Join an existing vault as the new device | part [3] | no evidence | no evidence | no evidence | no evidence |
| 157 | "‹name› will refresh its key" question | part [2] | no evidence | no evidence | no evidence | no evidence |
| 158 | "SSH keys for two devices will stop working" question | part [2] | no evidence | no evidence | no evidence | no evidence |
| 159 | Rename the vault | part [2] | no evidence | no evidence | no evidence | no evidence |
| 160 | "Hasn't synced in a month. Still have it?" | part [2] | no evidence | no evidence | no evidence | no evidence |
| 161 | Where the key is stored | part [4] | no evidence | no evidence | no evidence | no evidence |
| 162 | Delete the vault from this Mac, by typing DELETE | part [2] | no evidence | no evidence | no evidence | no evidence |
| 163 | Devices sync by themselves when both are open on the same network | part [3] | no evidence | no evidence | no evidence | no evidence |
| 164 | Locked devices sync too: Get finds what the other just saved | part [3] | no evidence | no evidence | no evidence | no evidence |
| 165 | Sync away from home, over tailcat or iroh | part [3] | no evidence | no evidence | no evidence | no evidence |
| 166 | After an unlock the link stays open and carries each change | part [3] | no evidence | no evidence | no evidence | no evidence |
| 167 | Files follow the sync, with progress | part [3] | no evidence | no evidence | no evidence | no evidence |
| 168 | A device left behind by a key change is told so | part [3] | no evidence | no evidence | no evidence | no evidence |
| 169 | Inbox: what arrived, what waits, and the connections with their last try | part [2] | no evidence | no evidence | no evidence | no evidence |
| 170 | Remind me about unsynced passwords (daily at 10:00, once a save is 12 hours old) | part [4] | no evidence | no evidence | no evidence | no evidence |
| 171 | "Saved. Joins the vault at next unlock." and the row that waits | part [2] | no evidence | no evidence | no evidence | no evidence |
| 172 | See the vault's co-signers in Settings | part [2] | no evidence | no evidence | no evidence | no evidence |
| 173 | Remove a co-signer (it needs a new emergency key) | part [2] | no evidence | no evidence | no evidence | no evidence |
| 174 | Add a co-signer (Apple Watch) | no [4] | no evidence | no evidence | no evidence | no evidence |
| 179 | Paste an existing SSH key; copy the public key | part [2] | no evidence | no evidence | no evidence | no evidence |
| 194 | Turn Vulti on for Safari and apps | part [2] | no evidence | no evidence | no evidence | no evidence |
| 206 | A bot asks for logins: allow for a day, week, month or year, or decline | part [3] | no evidence | no evidence | no evidence | no evidence |
| 207 | Each bot's logins: ask first or always available; end access | part [3] | no evidence | no evidence | no evidence | no evidence |
| 208 | Reused, weak and to-change passwords, with counts | part [2] | no evidence | no evidence | no evidence | no evidence |
| 209 | Not used in six months, with Retire | part [4] | no evidence | no evidence | no evidence | no evidence |
| 210 | Change password on the site | part [2] | no evidence | no evidence | no evidence | no evidence |
| 211 | Check passwords against known breaches | part [4] | no evidence | no evidence | no evidence | no evidence |
| 212 | Last 100 events of this vault | part [2] | no evidence | no evidence | no evidence | no evidence |
| 213 | Settings page | part [2] | no evidence | no evidence | no evidence | no evidence |
| 214 | On trial: "Use iroh as well as tailcat", with counts of each | no [7] | no evidence | no evidence | no evidence | no evidence |
| 215 | Help topics, and (?) buttons that go after "Got it" | part [2] | part [8] | no evidence | no evidence | no evidence |
| 216 | Vulti Help window (Command-?) | no evidence | no evidence | no evidence | no evidence | no evidence |
| 217 | Docs, Privacy, Terms and Version | part [2] | no evidence | no evidence | no evidence | no evidence |
| 218 | Error message in one alert | part [2] | no evidence | no evidence | no evidence | no evidence |
| 219 | Eleven languages, light and dark | part [3] | no evidence | no evidence | no evidence | no evidence |
| AND-1 | Share a web address to Vulti: Get the login and copy it, without opening the app | yes [2] | yes [9] | no evidence | no evidence | no evidence |
| AND-2 | Share a web address to Vulti: New login for that page | yes [2] | yes [9] | no evidence | no evidence | no evidence |
| AND-3 | Set up a one-device vault that a Wear OS watch opens when near, with its code as fallback | no [4] | no evidence | no evidence | no evidence | no evidence |
| AND-4 | After that setup, make a spare picture key in case the phone is lost | no evidence | no evidence | no evidence | no evidence | no evidence |
| AND-5 | Scan a card or ID with a live camera frame; the photo is kept with the item | no [4] | no evidence | no evidence | no evidence | no evidence |
| AND-6 | Join a saved Wi-Fi network from its detail or found card | no evidence | no evidence | no evidence | no evidence | no evidence |
| AND-7 | A Vulti code read by the Camera app (vulti.org/c link) opens in Vulti | yes [2] | no evidence | no evidence | no evidence | no evidence |
| AND-8 | Get a login's one-time code from the watch near by | no [4] | no evidence | no evidence | no evidence | no evidence |
| AND-9 | Take Photo from the + menu with an in-app camera, straight into the vault | no [10] | no evidence | no evidence | no evidence | no evidence |
| AND-10 | Pinch to zoom a photo in the gallery | no evidence | no evidence | no evidence | no evidence | no evidence |
| AND-11 | Secret screens are blocked from screenshots and the recents preview | yes [11] | no evidence | no evidence | no evidence | no evidence |
| AND-12 | The screen stays awake while codes, pairing or key work are on it | part [12] | no evidence | no evidence | no evidence | no evidence |
| AND-13 | Haptic feedback on taps, success, questions and errors | no evidence | no evidence | no evidence | no evidence | no evidence |
| AND-14 | The system Back gesture steps back through screens, results and searches | no evidence | no evidence | no evidence | no evidence | no evidence |

Sources: [1] `reports/android/ui-plan.md` 0b953198; [2] `reports/android/ui-plan.md` 972980d4; [3] `reports/android/ui-plan.md` df21b5e4; [4] `reports/android/ui-plan.md` 4bc37d6f; [5] `blood/pkg_zxing/zxing_tests.blood` 18addc26; [6] `reports/packages/zxing.md` 18addc26; [7] `reports/decisions.md` c9070aa3; [8] `blood/ui_app/tests/os_names.blood` 248fcada; [9] `android/ui_shell/tests/sheet_tests.blood` 972980d4; [10] `android/ui_shell/phone.blood` ac7e207b; [11] `android/ui_shell/java/com/vulti/blood/Main.java` f95285b2; [12] `android/ui_shell/java/com/vulti/blood/Main.java` 4bc37d6f

## Apple Watch app: every row

| # | Feature | built | linux | mac | looks | faster |
|---|---|---|---|---|---|---|
| 16 | Unlock by a co-signer (Apple Watch) near by | part [1] | part [2] | no evidence | no evidence | part [1] |
| 80 | Get a split code: the other device sends its half | part [1] | part [2] | no evidence | no evidence | no evidence |
| 173 | Remove a co-signer (it needs a new emergency key) | part [1] | part [2] | no evidence | no evidence | no evidence |
| 174 | Add a co-signer (Apple Watch) | part [1] | part [2] | no evidence | no evidence | part [1] |
| 217 | Docs, Privacy, Terms and Version | no evidence | no evidence | no evidence | no evidence | no evidence |
| 219 | Eleven languages, light and dark | no evidence | no evidence | no evidence | no evidence | no evidence |
| WATCH-1 | Watch app: one status screen for co-signing (ready, helped, what to fix, open Vulti on the iPhone) | no evidence | no evidence | no evidence | no evidence | no evidence |
| WATCH-2 | Helps only when close by, checked by radio distance | no evidence | no evidence | no evidence | no evidence | no evidence |
| WATCH-3 | Helps only while worn and unlocked; says so when locked or without a passcode/screen lock | no evidence | no evidence | no evidence | no evidence | no evidence |
| WATCH-4 | Haptic tap on a question, and on yes or no | no evidence | no evidence | no evidence | no evidence | no evidence |

Sources: [1] `reports/handoff/ios/watch-1.md` fb50e040; [2] `checks/watch/swift.sh` cc84810e

## Wear OS app: every row

| # | Feature | built | linux | mac | looks | faster |
|---|---|---|---|---|---|---|
| 16 | Unlock by a co-signer (Apple Watch) near by | part [1] | part [1] | no evidence | no evidence | part [1] |
| 80 | Get a split code: the other device sends its half | part [1] | no evidence | no evidence | no evidence | no evidence |
| 173 | Remove a co-signer (it needs a new emergency key) | part [1] | part [1] | no evidence | no evidence | no evidence |
| 174 | Add a co-signer (Apple Watch) | part [1] | part [1] | no evidence | no evidence | no evidence |
| 217 | Docs, Privacy, Terms and Version | no evidence | no evidence | no evidence | no evidence | no evidence |
| 219 | Eleven languages, light and dark | no evidence | no evidence | no evidence | no evidence | no evidence |
| WEAR-1 | Watch app: one status screen for co-signing (ready, helped, what to fix, open Vulti on the phone) | no evidence | no evidence | no evidence | no evidence | no evidence |
| WEAR-2 | Helps only when close by, checked by radio distance | no evidence | no evidence | no evidence | no evidence | no evidence |
| WEAR-3 | Helps only while worn and unlocked; says so when locked or without a passcode/screen lock | no evidence | no evidence | no evidence | no evidence | no evidence |
| WEAR-4 | Haptic tap on a question, and on yes or no | no evidence | no evidence | no evidence | no evidence | no evidence |

Sources: [1] `reports/wear/linux.md` 07df62ec

## Safari extension: every row

| # | Feature | built | linux | mac | looks | faster |
|---|---|---|---|---|---|---|
| 28 | Get: type a site, app or file, one device check, see the login | no evidence | no evidence | no evidence | no evidence | no evidence |
| 31 | Reveal and copy from a found card | no evidence | no evidence | no evidence | no evidence | no evidence |
| 34 | Edit a login while locked | no evidence | no evidence | no evidence | no evidence | no evidence |
| 38 | See the one-time code of a found login, with its countdown | no evidence | no evidence | no evidence | no evidence | no evidence |
| 50 | Recently used at the top | no evidence | no evidence | no evidence | no evidence | no evidence |
| 72 | Generate a password | no evidence | no evidence | no evidence | no evidence | no evidence |
| 73 | Choose words (2 to 5), numbers and special characters | no evidence | no evidence | no evidence | no evidence | no evidence |
| 75 | See and copy a login's code, with its countdown | no evidence | no evidence | no evidence | no evidence | no evidence |
| 82 | Ask the vault's owner for a code (as a member) | no evidence | no evidence | no evidence | no evidence | no evidence |
| 171 | "Saved. Joins the vault at next unlock." and the row that waits | no evidence | no evidence | no evidence | no evidence | no evidence |
| 183 | Fill a login from the popup or with Shift-Command-L | no evidence | no evidence | no evidence | no evidence | no evidence |
| 184 | Search and copy in the popup | no evidence | no evidence | no evidence | no evidence | no evidence |
| 185 | Add or edit a login in the popup | no evidence | no evidence | no evidence | no evidence | no evidence |
| 186 | "Save?" after signing in with a new password | no evidence | no evidence | no evidence | no evidence | no evidence |
| 187 | Generate a password in the page | no evidence | no evidence | no evidence | no evidence | no evidence |
| 188 | Fill a card (vault unlocked) | no evidence | no evidence | no evidence | no evidence | no evidence |
| 189 | Fill a one-time code; ask the other device or the owner for it | no evidence | no evidence | no evidence | no evidence | no evidence |
| 190 | Save a 2FA code from the page's QR or setup key | no evidence | no evidence | no evidence | no evidence | no evidence |
| 191 | Fill on another address adds it to the login | no evidence | no evidence | no evidence | no evidence | no evidence |
| 192 | Safari extension: the same popup | part [1] | part [2] | no evidence | no evidence | no evidence |
| 201 | An agent changes a password: start, fill, commit or abort | no evidence | no evidence | no evidence | no evidence | no evidence |
| 202 | An agent checks that a login still works | no evidence | no evidence | no evidence | no evidence | no evidence |
| 219 | Eleven languages, light and dark | no evidence | no evidence | no evidence | no evidence | no evidence |
| SAF-1 | A Get that fills the first step goes on to fill the password and code pages as they appear | no evidence | no evidence | no evidence | no evidence | no evidence |
| SAF-2 | After a Get fills a sign-in form, the form is sent when nothing is left for the user | no evidence | no evidence | no evidence | no evidence | no evidence |
| SAF-3 | Popup "Fill" fills the page again with the login held, without a new approval | no evidence | no evidence | no evidence | no evidence | no evidence |
| SAF-4 | Popup reopens on the login last filled in the tab, with its own Get | no evidence | no evidence | no evidence | no evidence | no evidence |
| SAF-5 | A "+" badge on the toolbar button while a captured login waits to be saved | no evidence | no evidence | no evidence | no evidence | no evidence |
| SAF-6 | Fill the current and new password into a change-password form after Edit or Generate | no evidence | no evidence | no evidence | no evidence | no evidence |
| SAF-7 | Fill a card into a payment provider's frame inside a shop page, naming the provider | no evidence | no evidence | no evidence | no evidence | no evidence |

Sources: [1] `reports/ext/report.md` 8820301d; [2] `blood/ext/safari/safari_tests.blood` a7746fc5

## AutoFill: every row

| # | Feature | built | linux | mac | looks | faster |
|---|---|---|---|---|---|---|
| 28 | Get: type a site, app or file, one device check, see the login | part [1] | part [2] | no evidence | no evidence | no evidence |
| 33 | Get slows down after many misses or many hits | part [3] | part [3] | no evidence | no evidence | no evidence |
| 50 | Recently used at the top | no evidence | no evidence | no evidence | no evidence | no evidence |
| 72 | Generate a password | part [1] | part [2] | no evidence | no evidence | no evidence |
| 86 | Create a passkey on a site | part [3] | part [3] | no evidence | no evidence | no evidence |
| 87 | Sign in with a passkey | part [3] | part [3] | no evidence | no evidence | no evidence |
| 186 | "Save?" after signing in with a new password | part [4] | part [2] | no evidence | no evidence | no evidence |
| 188 | Fill a card (vault unlocked) | no evidence | no evidence | no evidence | no evidence | no evidence |
| 189 | Fill a one-time code; ask the other device or the owner for it | no evidence | no evidence | no evidence | no evidence | no evidence |
| 191 | Fill on another address adds it to the login | no evidence | no evidence | no evidence | no evidence | no evidence |
| 195 | Fill a password in Safari or an app | part [3] | part [3] | no evidence | no evidence | no evidence |
| 196 | A warning when the site is only similar; search for another | part [3] | yes [3] | no evidence | no evidence | no evidence |
| 197 | Fill a one-time code (macOS 15 or newer), waiting for the other device | part [3] | part [3] | no evidence | no evidence | no evidence |
| 219 | Eleven languages, light and dark | no evidence | no evidence | no evidence | no evidence | no evidence |
| AF-1 | Android: fill logins in native apps; the app is linked to a site after a check with that site | yes [5] | yes [6] | no evidence | no evidence | no evidence |
| AF-2 | Android: "Another login…" to pick a different login for an app | yes [6] | part [6] | no evidence | no evidence | no evidence |
| AF-3 | Android: fill a one-time code split over one-character boxes | yes [5] | part [6] | no evidence | no evidence | no evidence |
| AF-4 | Code field: a nearby watch gives a split code at once (Android) | no evidence | no evidence | no evidence | no evidence | no evidence |
| AF-5 | iOS 26.2+: the system's "save password" opens a prefilled Vulti save form, with Generate | no evidence | no evidence | no evidence | no evidence | no evidence |
| AF-6 | Passkeys are offered in the system sheet by name while Vulti is locked (Android, iOS, Mac) | no evidence | no evidence | no evidence | no evidence | no evidence |

Sources: [1] `ios/ext/sheet.blood` c10c1433; [2] `ios/ext/check/sheet_test.c` c10c1433; [3] `blood/ui_app/tests/d_fill_tests.blood` cad54a94; [4] `ios/ext/AutoFill.m` c10c1433; [5] `reports/android/ui-plan.md` 972980d4; [6] `android/ui_shell/tests/sheet_tests.blood` 972980d4

## Chrome extension: every row

| # | Feature | built | linux | mac | looks | faster |
|---|---|---|---|---|---|---|
| 28 | Get: type a site, app or file, one device check, see the login | no evidence | no evidence | no evidence | no evidence | no evidence |
| 31 | Reveal and copy from a found card | no evidence | no evidence | no evidence | no evidence | no evidence |
| 34 | Edit a login while locked | no evidence | no evidence | no evidence | no evidence | no evidence |
| 38 | See the one-time code of a found login, with its countdown | no evidence | no evidence | no evidence | no evidence | no evidence |
| 50 | Recently used at the top | no evidence | no evidence | no evidence | no evidence | no evidence |
| 72 | Generate a password | no evidence | no evidence | no evidence | no evidence | no evidence |
| 73 | Choose words (2 to 5), numbers and special characters | no evidence | no evidence | no evidence | no evidence | no evidence |
| 75 | See and copy a login's code, with its countdown | no evidence | no evidence | no evidence | no evidence | no evidence |
| 82 | Ask the vault's owner for a code (as a member) | no evidence | no evidence | no evidence | no evidence | no evidence |
| 171 | "Saved. Joins the vault at next unlock." and the row that waits | no evidence | no evidence | no evidence | no evidence | no evidence |
| 183 | Fill a login from the popup or with Shift-Command-L | yes [1] | part [1] | no evidence | no evidence | no evidence |
| 184 | Search and copy in the popup | part [2] | part [2] | no evidence | no evidence | no evidence |
| 185 | Add or edit a login in the popup | part [1] | part [1] | no evidence | no evidence | no evidence |
| 186 | "Save?" after signing in with a new password | yes [1] | part [1] | no evidence | no evidence | no evidence |
| 187 | Generate a password in the page | yes [1] | part [1] | no evidence | no evidence | no evidence |
| 188 | Fill a card (vault unlocked) | yes [1] | part [1] | no evidence | no evidence | no evidence |
| 189 | Fill a one-time code; ask the other device or the owner for it | part [1] | part [1] | no evidence | no evidence | no evidence |
| 190 | Save a 2FA code from the page's QR or setup key | part [1] | part [1] | no evidence | no evidence | no evidence |
| 191 | Fill on another address adds it to the login | yes [1] | part [1] | no evidence | no evidence | no evidence |
| 201 | An agent changes a password: start, fill, commit or abort | part [2] | part [3] | no evidence | no evidence | no evidence |
| 202 | An agent checks that a login still works | no evidence | part [3] | no evidence | no evidence | no evidence |
| 219 | Eleven languages, light and dark | no evidence | no evidence | no evidence | no evidence | no evidence |
| CHR-1 | A Get that fills the first step goes on to fill the password and code pages as they appear | no evidence | no evidence | no evidence | no evidence | no evidence |
| CHR-2 | After a Get fills a sign-in form, the form is sent when nothing is left for the user | no evidence | no evidence | no evidence | no evidence | no evidence |
| CHR-3 | Popup "Fill" fills the page again with the login held, without a new approval | no evidence | no evidence | no evidence | no evidence | no evidence |
| CHR-4 | Popup reopens on the login last filled in the tab, with its own Get | no evidence | no evidence | no evidence | no evidence | no evidence |
| CHR-5 | A "+" badge on the toolbar button while a captured login waits to be saved | no evidence | no evidence | no evidence | no evidence | no evidence |
| CHR-6 | Fill the current and new password into a change-password form after Edit or Generate | no evidence | no evidence | no evidence | no evidence | no evidence |
| CHR-7 | Fill a card into a payment provider's frame inside a shop page, naming the provider | no evidence | no evidence | no evidence | no evidence | no evidence |

Sources: [1] `checks/ext/chrome/run.py` a7746fc5; [2] `blood/ui_app/tests/d_browser_tests.blood` 4bcaa8ea; [3] `checks/ext/chrome/blood_app.mjs` a7746fc5

## Web demo: every row

| # | Feature | built | linux | mac | looks | faster |
|---|---|---|---|---|---|---|
| 1 | "How Vulti works" sheet on the first start | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 2 | Choose how many devices the vault gets: one, two or three (three recommended) | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 3 | Name the vault, typed twice, with a warning that the name can't be recovered | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 4 | Make a one-device vault: this Mac with a QR code (and passphrase) or a picture key, both checked before the vault is saved | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 5 | Make a two-device vault with an emergency key | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 6 | Make a three-device vault | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 7 | See each step of joining, with the device names | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 8 | Join as a new device by scanning the code of the first | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 9 | Cancel a setup or any other run half way | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 10 | "No vault on this device. Create one with that name?" (only on a Mac with no vault at all) | yes [1] | no evidence | no evidence | no evidence | no evidence |
| 11 | Identity problem banner, "Make a new key" | no [1] | no evidence | no evidence | no evidence | no evidence |
| 12 | "Software key" mark when the Mac has no Secure Enclave key | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 13 | Unlock with another device: this Mac shows the code | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 14 | Unlock with another device: this Mac scans the code | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 15 | Unlock a one-device vault: scan its QR code and type the passphrase, or use its picture key | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 16 | Unlock by a co-signer (Apple Watch) near by | no [1] | no evidence | no evidence | no evidence | no evidence |
| 17 | A code read from a picture or a dropped image instead of the camera | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 18 | "Not a Vulti code" for any other code; a note for a passkey sign-in code | part [1] | no evidence | no evidence | no evidence | no evidence |
| 19 | The camera opens by itself when another device shows a code to scan | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 20 | Allow the camera, or open its settings when it was refused | part [1] | part [1] | no evidence | no evidence | no evidence |
| 21 | Show this vault's code again to link one more device while unlocked | yes [1] | no evidence | no evidence | no evidence | no evidence |
| 22 | Lock button | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 23 | Locks after 15 idle minutes (10 more while a question waits, not during a run) | part [1] | part [1] | no evidence | no evidence | no evidence |
| 24 | Locks when the Mac sleeps, the screen locks or the account switches | part [1] | part [1] | no evidence | no evidence | no evidence |
| 25 | Locks when the window closes, and quits unless the SSH agent is on | part [1] | part [1] | no evidence | no evidence | no evidence |
| 26 | A second copy of the app brings the first to the front and quits | no [1] | no evidence | no evidence | no evidence | no evidence |
| 27 | Add device locks the open vault first, and the run goes on | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 28 | Get: type a site, app or file, one device check, see the login | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 29 | Get finds nothing: "None found", Add, or "Try the full site" | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 30 | Hold Get for half a second: searches what the decoy vault shows | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 31 | Reveal and copy from a found card | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 32 | A copied secret leaves the clipboard after 60 s, and at quit | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 33 | Get slows down after many misses or many hits | yes [1] | no evidence | no evidence | no evidence | no evidence |
| 34 | Edit a login while locked | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 35 | Get a card, an ID, a Wi-Fi network or a secret key | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 36 | Show a Wi-Fi network's QR code from a found card | yes [1] | no evidence | no evidence | no evidence | no evidence |
| 37 | A found file: "Unlock to open"; a file shared with me: Open, Save | yes [1] | no evidence | no evidence | no evidence | no evidence |
| 38 | See the one-time code of a found login, with its countdown | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 39 | Add while locked, from +: login, note, card, file, ID, Wi-Fi, secret key | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 40 | Drop files on the locked home to save them | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 41 | Scan, Unlock and Add vault buttons; the version at the foot | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 42 | Several vaults on one Mac: each opened by its typed name, none of them listed | yes [1] | no evidence | no evidence | no evidence | no evidence |
| 43 | Leave a shared vault from the locked home | yes [1] | no evidence | no evidence | no evidence | no evidence |
| 44 | The list, in letter sections, with a letter grid from 40 rows | yes [1] | no evidence | no evidence | no evidence | no evidence |
| 45 | Search | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 46 | Passwords or Files | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 47 | Sort by name, newest, recently changed, label, user name, or retired | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 48 | Show only one kind: passwords, files, 2FA, cards, IDs, Wi-Fi, notes, secrets | yes [1] | no evidence | no evidence | no evidence | no evidence |
| 49 | "2FA by kind" | yes [1] | no evidence | no evidence | no evidence | no evidence |
| 50 | Recently used at the top | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 51 | Several accounts of one site under one row | yes [1] | no evidence | no evidence | no evidence | no evidence |
| 52 | Groups by label or user name that fold; Show more | yes [1] | no evidence | no evidence | no evidence | no evidence |
| 53 | A row's menu: share, decoy, move | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 54 | The pill: this vault, shared, decoy, and "with me" | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 55 | The + menu | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 56 | "Preparing Get and AutoFill" and "Syncing with your other device" lines | yes [1] | no evidence | no evidence | no evidence | no evidence |
| 57 | How the devices are linked (local, direct or relay), at the foot | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 58 | Add a login | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 59 | See a login | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 60 | Edit a login | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 61 | Delete a login | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 62 | Retire a login, and restore it | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 63 | Notes on a login | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 64 | Other addresses of the same login | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 65 | Label, from the list or "Your own" | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 66 | Quick access on or off for one login | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 67 | Password history | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 68 | When and where it was used | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 69 | Open the site | part [1] | no evidence | no evidence | no evidence | no evidence |
| 70 | Other two-factor way (text message, email, app, key) and where it goes | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 71 | Two devices changed one login: Update, Keep both or Discard | yes [1] | no evidence | no evidence | no evidence | no evidence |
| 72 | Generate a password | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 73 | Choose words (2 to 5), numbers and special characters | yes [1] | no evidence | no evidence | no evidence | no evidence |
| 74 | Strength of a password | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 75 | See and copy a login's code, with its countdown | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 76 | Add a code with the camera or a picture of the QR | part [1] | part [1] | no evidence | no evidence | no evidence |
| 77 | Add a code by typing the setup key | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 78 | Remove a code | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 79 | Keep the code split over two devices, or whole on one ("Code on one device") | yes [1] | no evidence | no evidence | no evidence | no evidence |
| 80 | Get a split code: the other device sends its half | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 81 | See the code or the card's CVV here instead ("Show code") | yes [1] | no evidence | no evidence | no evidence | no evidence |
| 82 | Ask the vault's owner for a code (as a member) | yes [1] | no evidence | no evidence | no evidence | no evidence |
| 83 | Add a code from an otpauth link opened on the Mac | part [1] | part [1] | no evidence | no evidence | no evidence |
| 84 | Import codes: Google Authenticator by camera or picture | part [1] | part [1] | no evidence | no evidence | no evidence |
| 85 | Import codes from an Aegis, 2FAS or otpauth file | yes [1] | no evidence | no evidence | no evidence | no evidence |
| 86 | Create a passkey on a site | part [1] | part [1] | no evidence | no evidence | no evidence |
| 87 | Sign in with a passkey | part [1] | part [1] | no evidence | no evidence | no evidence |
| 88 | See that a login has a passkey, and remove it | yes [1] | no evidence | no evidence | no evidence | no evidence |
| 89 | Add and edit a card, with its network | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 90 | Scan a card from a picture | part [1] | part [1] | no evidence | no evidence | no evidence |
| 91 | Add an ID, with date pickers | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 92 | Scan an ID from a picture | part [1] | part [1] | no evidence | no evidence | no evidence |
| 93 | Add a Wi-Fi network, by hand or from its code | part [1] | part [1] | no evidence | no evidence | no evidence |
| 94 | Show a Wi-Fi network's QR code | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 95 | Add a private key or an API key | yes [1] | no evidence | no evidence | no evidence | no evidence |
| 96 | See, reveal and copy an item's fields | yes [1] | no evidence | no evidence | no evidence | no evidence |
| 97 | Delete an item | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 98 | Up to four photos on an item | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 99 | Add a file | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 100 | A file over 16 MB is refused | yes [1] | no evidence | no evidence | no evidence | no evidence |
| 101 | Preview, open in Quick Look, and export a file | part [1] | part [1] | no evidence | no evidence | no evidence |
| 102 | A file not on this Mac yet says so and is fetched from another device | yes [1] | no evidence | no evidence | no evidence | no evidence |
| 103 | Rename, edit or delete a file | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 104 | Drop files on the list, a folder, or the Dock icon; "Open With" | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 105 | Add pictures from a file, Photos, or an iPhone's camera | part [1] | part [1] | no evidence | no evidence | no evidence |
| 106 | Look through pictures: arrows, Left and Right, Esc | yes [1] | no evidence | no evidence | no evidence | no evidence |
| 107 | New note, saved as you type; an empty one goes | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 108 | Format a note: headings, bold, italic, strike, checklist, bullets, numbers, quote, code, link, table | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 109 | Tick a box and open a link in a note | yes [1] | no evidence | no evidence | no evidence | no evidence |
| 110 | Pictures inside a note | part [1] | part [1] | no evidence | no evidence | no evidence |
| 111 | A note's menu: move, show in decoy, shared, delete | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 112 | Make, rename and delete a folder | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 113 | Go in and out of folders | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 114 | Move a file or folder, by menu or by dragging | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 115 | Import passwords from a CSV file | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 116 | Import while locked: the file waits for the unlock | no [1] | no evidence | no evidence | no evidence | no evidence |
| 117 | Move the CSV to the Trash afterwards | part [1] | part [1] | no evidence | no evidence | no evidence |
| 118 | Take logins from Apple Passwords' "Export to app" | no [1] | no evidence | no evidence | no evidence | no evidence |
| 119 | Export everything as CSV | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 120 | Save an encrypted backup | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 121 | Restore from a backup into the open vault | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 122 | Automatic backup to a folder (one-device vault): change folder, include files, stop | part [1] | part [1] | no evidence | no evidence | no evidence |
| 123 | "No backup yet" banner, with Back up and "Not now" | yes [1] | no evidence | no evidence | no evidence | no evidence |
| 124 | Restore on a new device from a backup and the emergency key or another device | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 125 | Choose the key's form: a picture, or a QR with a passphrase of 8 or more | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 126 | Hide the key in a gallery picture or one of your own | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 127 | Save the key image: file, drag out, or full screen | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 128 | Check that the saved key works | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 129 | "Saved on my other device", and "not saved" banner until checked | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 130 | A new key picture goes to the other device | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 131 | Make a new code and key (one-device vault); the old key stops working | yes [1] | no evidence | no evidence | no evidence | no evidence |
| 132 | Keep the backup and key: the last pages of a one-device setup | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 133 | Open the vault with the emergency key: scan, choose or drop, then the vault's name | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 134 | "Opened with your key": what to do next | yes [1] | no evidence | no evidence | no evidence | no evidence |
| 135 | Add a device after opening with the key | yes [1] | no evidence | no evidence | no evidence | no evidence |
| 136 | Replace a lost device with the emergency key | yes [1] | no evidence | no evidence | no evidence | no evidence |
| 137 | In the decoy, making an emergency key looks the same, but the key is for show | yes [1] | no evidence | no evidence | no evidence | no evidence |
| 138 | Show an entry in the decoy | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 139 | Use retired logins as decoys (on by default) | yes [1] | no evidence | no evidence | no evidence | no evidence |
| 140 | Any other valid name opens the decoy vault; it looks like a real one | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 141 | What is done in the decoy goes in its own activity | yes [1] | no evidence | no evidence | no evidence | no evidence |
| 142 | Delete vault from the decoy deletes everything on this Mac | yes [1] | no evidence | no evidence | no evidence | no evidence |
| 143 | Choose what is shared: everything, or by kind | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 144 | Share or stop sharing one entry | yes [1] | no evidence | no evidence | no evidence | no evidence |
| 145 | Show a share code (QR, Copy code, Send code) | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 146 | "Share with ‹name›?" Share or Don't | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 147 | Progress of a share, files after | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 148 | Take shared logins by scanning someone's code | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 149 | Share with another account on this Mac; "Use" or "Not now" there | part [1] | part [1] | no evidence | no evidence | no evidence |
| 150 | What a member may see and change: one page per member | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 151 | Remove a member | yes [1] | no evidence | no evidence | no evidence | no evidence |
| 152 | A member's edits and new logins come back to the owner | yes [1] | no evidence | no evidence | no evidence | no evidence |
| 153 | A member edits a shared note, or opens a shared file | yes [1] | no evidence | no evidence | no evidence | no evidence |
| 154 | The vault's devices, with last sync | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 155 | Add a third device, or replace one | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 156 | Join an existing vault as the new device | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 157 | "‹name› will refresh its key" question | yes [1] | no evidence | no evidence | no evidence | no evidence |
| 158 | "SSH keys for two devices will stop working" question | yes [1] | no evidence | no evidence | no evidence | no evidence |
| 159 | Rename the vault | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 160 | "Hasn't synced in a month. Still have it?" | yes [1] | no evidence | no evidence | no evidence | no evidence |
| 161 | Where the key is stored | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 162 | Delete the vault from this Mac, by typing DELETE | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 163 | Devices sync by themselves when both are open on the same network | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 164 | Locked devices sync too: Get finds what the other just saved | yes [1] | no evidence | no evidence | no evidence | no evidence |
| 165 | Sync away from home, over tailcat or iroh | no [1] | no evidence | no evidence | no evidence | no evidence |
| 166 | After an unlock the link stays open and carries each change | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 167 | Files follow the sync, with progress | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 168 | A device left behind by a key change is told so | yes [1] | no evidence | no evidence | no evidence | no evidence |
| 169 | Inbox: what arrived, what waits, and the connections with their last try | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 170 | Remind me about unsynced passwords (daily at 10:00, once a save is 12 hours old) | part [1] | no evidence | no evidence | no evidence | no evidence |
| 171 | "Saved. Joins the vault at next unlock." and the row that waits | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 172 | See the vault's co-signers in Settings | no [1] | no evidence | no evidence | no evidence | no evidence |
| 173 | Remove a co-signer (it needs a new emergency key) | no [1] | no evidence | no evidence | no evidence | no evidence |
| 174 | Add a co-signer (Apple Watch) | no [1] | no evidence | no evidence | no evidence | no evidence |
| 175 | Turn the SSH agent on; the line for ~/.ssh/config, with Copy | part [1] | part [1] | no evidence | no evidence | no evidence |
| 176 | Menu bar item while the agent is on; opens at login | part [1] | no evidence | no evidence | no evidence | no evidence |
| 177 | Make an SSH key on this Mac (Secure Enclave, Touch ID) | part [1] | part [1] | no evidence | no evidence | no evidence |
| 178 | Make an SSH key that two devices sign with | part [1] | part [1] | no evidence | no evidence | no evidence |
| 179 | Paste an existing SSH key; copy the public key | yes [1] | no evidence | no evidence | no evidence | no evidence |
| 180 | Sign in to a server with a key on this Mac | part [1] | part [1] | no evidence | no evidence | no evidence |
| 181 | Sign with two devices: "Sign once", "Allow for 15 minutes", Decline | part [1] | part [1] | no evidence | no evidence | no evidence |
| 182 | Steps to add the extension, per browser | part [1] | part [1] | no evidence | no evidence | no evidence |
| 183 | Fill a login from the popup or with Shift-Command-L | part [1] | part [1] | no evidence | no evidence | no evidence |
| 184 | Search and copy in the popup | part [1] | part [1] | no evidence | no evidence | no evidence |
| 185 | Add or edit a login in the popup | part [1] | part [1] | no evidence | no evidence | no evidence |
| 186 | "Save?" after signing in with a new password | part [1] | part [1] | no evidence | no evidence | no evidence |
| 187 | Generate a password in the page | part [1] | part [1] | no evidence | no evidence | no evidence |
| 188 | Fill a card (vault unlocked) | part [1] | no evidence | no evidence | no evidence | no evidence |
| 189 | Fill a one-time code; ask the other device or the owner for it | part [1] | no evidence | no evidence | no evidence | no evidence |
| 190 | Save a 2FA code from the page's QR or setup key | part [1] | part [1] | no evidence | no evidence | no evidence |
| 191 | Fill on another address adds it to the login | part [1] | no evidence | no evidence | no evidence | no evidence |
| 192 | Safari extension: the same popup | part [1] | no evidence | no evidence | no evidence | no evidence |
| 193 | Only Vulti's own signed helpers may talk to the app | no [1] | no evidence | no evidence | no evidence | no evidence |
| 194 | Turn Vulti on for Safari and apps | part [1] | no evidence | no evidence | no evidence | no evidence |
| 195 | Fill a password in Safari or an app | part [1] | part [1] | no evidence | no evidence | no evidence |
| 196 | A warning when the site is only similar; search for another | part [1] | no evidence | no evidence | no evidence | no evidence |
| 197 | Fill a one-time code (macOS 15 or newer), waiting for the other device | part [1] | no evidence | no evidence | no evidence | no evidence |
| 198 | Connect Claude Code, Codex or another agent by the bundled helper | part [1] | part [1] | no evidence | no evidence | no evidence |
| 199 | Allow an agent: which logins, for how long | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 200 | Banner while an agent has access; End | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 201 | An agent changes a password: start, fill, commit or abort | part [1] | part [1] | no evidence | no evidence | no evidence |
| 202 | An agent checks that a login still works | part [1] | no evidence | no evidence | no evidence | no evidence |
| 203 | An agent sorts logins: label, site, user name, second factor, note, retire | part [1] | part [1] | no evidence | no evidence | no evidence |
| 204 | An agent moves a secret out of notes, converts an entry, adds a secret | part [1] | no evidence | no evidence | no evidence | no evidence |
| 205 | An agent lists and settles pending saves | part [1] | no evidence | no evidence | no evidence | no evidence |
| 206 | A bot asks for logins: allow for a day, week, month or year, or decline | part [1] | part [1] | no evidence | no evidence | no evidence |
| 207 | Each bot's logins: ask first or always available; end access | part [1] | part [1] | no evidence | no evidence | no evidence |
| 208 | Reused, weak and to-change passwords, with counts | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 209 | Not used in six months, with Retire | yes [1] | no evidence | no evidence | no evidence | no evidence |
| 210 | Change password on the site | yes [1] | no evidence | no evidence | no evidence | no evidence |
| 211 | Check passwords against known breaches | part [1] | part [1] | no evidence | no evidence | no evidence |
| 212 | Last 100 events of this vault | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 213 | Settings page | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 214 | On trial: "Use iroh as well as tailcat", with counts of each | no [1] | no evidence | no evidence | no evidence | no evidence |
| 215 | Help topics, and (?) buttons that go after "Got it" | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 216 | Vulti Help window (Command-?) | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 217 | Docs, Privacy, Terms and Version | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 218 | Error message in one alert | yes [1] | no evidence | no evidence | no evidence | no evidence |
| 219 | Eleven languages, light and dark | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 220 | Window at least 460 by 600; no "New" menu item | no [1] | no evidence | no evidence | no evidence | no evidence |
| 221 | Keys: Return for the main button, Esc for Cancel, note shortcuts | yes [1] | yes [1] | no evidence | no evidence | no evidence |

Sources: [1] `reports/web/demo.md` dc780b5b

## Linux desktop: every row

| # | Feature | built | linux | mac | looks | faster |
|---|---|---|---|---|---|---|
| 1 | "How Vulti works" sheet on the first start | yes [1] | part [2] | yes [1] | no evidence | no evidence |
| 2 | Choose how many devices the vault gets: one, two or three (three recommended) | part [1] | part [2] | part [1] | no evidence | no evidence |
| 3 | Name the vault, typed twice, with a warning that the name can't be recovered | yes [1] | part [2] | yes [1] | no evidence | no evidence |
| 4 | Make a one-device vault: this Mac with a QR code (and passphrase) or a picture key, both checked before the vault is saved | yes [1] | yes [2] | yes [1] | no evidence | no evidence |
| 5 | Make a two-device vault with an emergency key | part [3] | part [4] | no evidence | no evidence | no evidence |
| 6 | Make a three-device vault | part [3] | part [4] | no evidence | no evidence | no evidence |
| 7 | See each step of joining, with the device names | part [3] | part [4] | no evidence | no evidence | no evidence |
| 8 | Join as a new device by scanning the code of the first | part [3] | part [4] | no evidence | no evidence | no evidence |
| 9 | Cancel a setup or any other run half way | part [3] | part [4] | no evidence | no evidence | no evidence |
| 10 | "No vault on this device. Create one with that name?" (only on a Mac with no vault at all) | part [3] | part [5] | no evidence | no evidence | no evidence |
| 11 | Identity problem banner, "Make a new key" | part [3] | part [6] | no evidence | no evidence | no evidence |
| 12 | "Software key" mark when the Mac has no Secure Enclave key | part [1] | part [7] | part [1] | no evidence | no evidence |
| 13 | Unlock with another device: this Mac shows the code | part [3] | part [8] | no evidence | no evidence | no evidence |
| 14 | Unlock with another device: this Mac scans the code | part [3] | part [8] | no evidence | no evidence | no evidence |
| 15 | Unlock a one-device vault: scan its QR code and type the passphrase, or use its picture key | part [1] | part [2] | part [1] | no evidence | no evidence |
| 17 | A code read from a picture or a dropped image instead of the camera | part [1] | part [2] | part [1] | no evidence | no evidence |
| 18 | "Not a Vulti code" for any other code; a note for a passkey sign-in code | part [3] | part [9] | no evidence | no evidence | no evidence |
| 19 | The camera opens by itself when another device shows a code to scan | part [3] | part [10] | no evidence | no evidence | no evidence |
| 20 | Allow the camera, or open its settings when it was refused | no evidence | no evidence | no evidence | no evidence | no evidence |
| 21 | Show this vault's code again to link one more device while unlocked | part [3] | part [11] | no evidence | no evidence | no evidence |
| 22 | Lock button | yes [2] | yes [2] | yes [2] | no evidence | no evidence |
| 23 | Locks after 15 idle minutes (10 more while a question waits, not during a run) | part [3] | part [12] | no evidence | no evidence | no evidence |
| 24 | Locks when the Mac sleeps, the screen locks or the account switches | part [13] | part [2] | part [1] | no evidence | no evidence |
| 25 | Locks when the window closes, and quits unless the SSH agent is on | part [1] | part [2] | part [1] | no evidence | no evidence |
| 26 | A second copy of the app brings the first to the front and quits | yes [1] | yes [14] | yes [1] | no evidence | no evidence |
| 27 | Add device locks the open vault first, and the run goes on | part [3] | part [15] | no evidence | no evidence | no evidence |
| 28 | Get: type a site, app or file, one device check, see the login | part [16] | yes [2] | yes [1] | no evidence | no evidence |
| 29 | Get finds nothing: "None found", Add, or "Try the full site" | part [3] | part [17] | no evidence | no evidence | no evidence |
| 30 | Hold Get for half a second: searches what the decoy vault shows | part [3] | part [18] | no evidence | no evidence | no evidence |
| 31 | Reveal and copy from a found card | yes [1] | part [2] | part [1] | no evidence | no evidence |
| 32 | A copied secret leaves the clipboard after 60 s, and at quit | part [19] | yes [2] | yes [1] | no evidence | no evidence |
| 33 | Get slows down after many misses or many hits | part [3] | part [20] | no evidence | no evidence | no evidence |
| 34 | Edit a login while locked | part [3] | part [17] | no evidence | no evidence | no evidence |
| 35 | Get a card, an ID, a Wi-Fi network or a secret key | part [3] | part [18] | no evidence | no evidence | no evidence |
| 36 | Show a Wi-Fi network's QR code from a found card | part [3] | part [18] | no evidence | no evidence | no evidence |
| 37 | A found file: "Unlock to open"; a file shared with me: Open, Save | part [3] | part [21] | no evidence | no evidence | no evidence |
| 38 | See the one-time code of a found login, with its countdown | part [3] | part [22] | no evidence | no evidence | no evidence |
| 39 | Add while locked, from +: login, note, card, file, ID, Wi-Fi, secret key | part [3] | part [17] | no evidence | no evidence | no evidence |
| 40 | Drop files on the locked home to save them | part [3] | part [23] | no evidence | no evidence | no evidence |
| 41 | Scan, Unlock and Add vault buttons; the version at the foot | part [3] | part [24] | no evidence | no evidence | no evidence |
| 43 | Leave a shared vault from the locked home | part [3] | part [21] | no evidence | no evidence | no evidence |
| 44 | The list, in letter sections, with a letter grid from 40 rows | part [3] | part [24] | no evidence | no evidence | no evidence |
| 45 | Search | part [3] | part [24] | no evidence | no evidence | no evidence |
| 46 | Passwords or Files | part [3] | part [25] | no evidence | no evidence | no evidence |
| 47 | Sort by name, newest, recently changed, label, user name, or retired | part [3] | part [26] | no evidence | no evidence | no evidence |
| 48 | Show only one kind: passwords, files, 2FA, cards, IDs, Wi-Fi, notes, secrets | part [3] | part [26] | no evidence | no evidence | no evidence |
| 50 | Recently used at the top | part [3] | part [27] | no evidence | no evidence | no evidence |
| 51 | Several accounts of one site under one row | part [3] | part [28] | no evidence | no evidence | no evidence |
| 52 | Groups by label or user name that fold; Show more | part [3] | part [24] | no evidence | no evidence | no evidence |
| 53 | A row's menu: share, decoy, move | part [3] | part [29] | no evidence | no evidence | no evidence |
| 54 | The pill: this vault, shared, decoy, and "with me" | part [3] | part [30] | no evidence | no evidence | no evidence |
| 55 | The + menu | part [3] | part [24] | no evidence | no evidence | no evidence |
| 56 | "Preparing Get and AutoFill" and "Syncing with your other device" lines | part [3] | part [31] | no evidence | no evidence | no evidence |
| 57 | How the devices are linked (local, direct or relay), at the foot | part [3] | part [11] | no evidence | no evidence | no evidence |
| 58 | Add a login | yes [2] | yes [2] | yes [2] | no evidence | no evidence |
| 59 | See a login | part [1] | part [32] | part [1] | no evidence | no evidence |
| 60 | Edit a login | yes [2] | yes [2] | yes [2] | no evidence | no evidence |
| 61 | Delete a login | part [3] | part [33] | no evidence | no evidence | no evidence |
| 62 | Retire a login, and restore it | part [3] | part [34] | no evidence | no evidence | no evidence |
| 63 | Notes on a login | part [3] | part [33] | no evidence | no evidence | no evidence |
| 64 | Other addresses of the same login | part [3] | part [35] | no evidence | no evidence | no evidence |
| 65 | Label, from the list or "Your own" | part [3] | part [26] | no evidence | no evidence | no evidence |
| 66 | Quick access on or off for one login | part [3] | part [36] | no evidence | no evidence | no evidence |
| 67 | Password history | part [3] | part [34] | no evidence | no evidence | no evidence |
| 68 | When and where it was used | part [3] | part [37] | no evidence | no evidence | no evidence |
| 69 | Open the site | yes [2] | yes [2] | yes [1] | no evidence | no evidence |
| 70 | Other two-factor way (text message, email, app, key) and where it goes | part [3] | part [38] | no evidence | no evidence | no evidence |
| 71 | Two devices changed one login: Update, Keep both or Discard | part [3] | part [39] | no evidence | no evidence | no evidence |
| 72 | Generate a password | part [3] | part [40] | no evidence | no evidence | no evidence |
| 73 | Choose words (2 to 5), numbers and special characters | part [3] | part [41] | no evidence | no evidence | no evidence |
| 74 | Strength of a password | part [3] | part [41] | no evidence | no evidence | no evidence |
| 75 | See and copy a login's code, with its countdown | part [3] | part [34] | no evidence | no evidence | no evidence |
| 76 | Add a code with the camera or a picture of the QR | part [3] | part [42] | no evidence | no evidence | no evidence |
| 77 | Add a code by typing the setup key | part [3] | part [33] | no evidence | no evidence | no evidence |
| 78 | Remove a code | part [3] | part [34] | no evidence | no evidence | no evidence |
| 79 | Keep the code split over two devices, or whole on one ("Code on one device") | part [3] | part [22] | no evidence | no evidence | no evidence |
| 80 | Get a split code: the other device sends its half | part [3] | part [22] | no evidence | no evidence | no evidence |
| 81 | See the code or the card's CVV here instead ("Show code") | part [3] | part [22] | no evidence | no evidence | no evidence |
| 82 | Ask the vault's owner for a code (as a member) | part [3] | part [43] | no evidence | no evidence | no evidence |
| 83 | Add a code from an otpauth link opened on the Mac | part [1] | part [14] | part [1] | no evidence | no evidence |
| 84 | Import codes: Google Authenticator by camera or picture | part [3] | part [44] | no evidence | no evidence | no evidence |
| 85 | Import codes from an Aegis, 2FAS or otpauth file | part [3] | part [45] | no evidence | no evidence | no evidence |
| 88 | See that a login has a passkey, and remove it | part [3] | part [46] | no evidence | no evidence | no evidence |
| 89 | Add and edit a card, with its network | part [3] | part [47] | no evidence | no evidence | no evidence |
| 91 | Add an ID, with date pickers | part [3] | part [47] | no evidence | no evidence | no evidence |
| 92 | Scan an ID from a picture | part [48] | part [42] | no evidence | no evidence | no evidence |
| 93 | Add a Wi-Fi network, by hand or from its code | part [3] | part [42] | no evidence | no evidence | no evidence |
| 94 | Show a Wi-Fi network's QR code | part [3] | part [47] | no evidence | no evidence | no evidence |
| 95 | Add a private key or an API key | part [3] | part [47] | no evidence | no evidence | no evidence |
| 96 | See, reveal and copy an item's fields | part [3] | part [47] | no evidence | no evidence | no evidence |
| 97 | Delete an item | part [3] | part [49] | no evidence | no evidence | no evidence |
| 98 | Up to four photos on an item | part [3] | part [49] | no evidence | no evidence | no evidence |
| 99 | Add a file | part [3] | part [50] | no evidence | no evidence | no evidence |
| 100 | A file over 16 MB is refused | part [3] | part [50] | no evidence | no evidence | no evidence |
| 101 | Preview, open in Quick Look, and export a file | part [48] | part [51] | no evidence | no evidence | no evidence |
| 102 | A file not on this Mac yet says so and is fetched from another device | part [3] | part [50] | no evidence | no evidence | no evidence |
| 103 | Rename, edit or delete a file | part [3] | part [50] | no evidence | no evidence | no evidence |
| 104 | Drop files on the list, a folder, or the Dock icon; "Open With" | part [3] | part [52] | no evidence | no evidence | no evidence |
| 105 | Add pictures from a file, Photos, or an iPhone's camera | part [3] | part [53] | no evidence | no evidence | no evidence |
| 106 | Look through pictures: arrows, Left and Right, Esc | part [3] | part [53] | no evidence | no evidence | no evidence |
| 107 | New note, saved as you type; an empty one goes | part [3] | part [54] | no evidence | no evidence | no evidence |
| 108 | Format a note: headings, bold, italic, strike, checklist, bullets, numbers, quote, code, link, table | part [3] | part [54] | no evidence | no evidence | no evidence |
| 109 | Tick a box and open a link in a note | part [3] | part [54] | no evidence | no evidence | no evidence |
| 110 | Pictures inside a note | part [3] | part [54] | no evidence | no evidence | no evidence |
| 111 | A note's menu: move, show in decoy, shared, delete | part [3] | part [54] | no evidence | no evidence | no evidence |
| 112 | Make, rename and delete a folder | part [3] | part [46] | no evidence | no evidence | no evidence |
| 113 | Go in and out of folders | part [3] | part [46] | no evidence | no evidence | no evidence |
| 114 | Move a file or folder, by menu or by dragging | part [3] | part [29] | no evidence | no evidence | no evidence |
| 115 | Import passwords from a CSV file | part [3] | part [55] | no evidence | no evidence | no evidence |
| 117 | Move the CSV to the Trash afterwards | part [56] | part [55] | no evidence | no evidence | no evidence |
| 119 | Export everything as CSV | part [3] | part [55] | no evidence | no evidence | no evidence |
| 120 | Save an encrypted backup | part [3] | part [57] | no evidence | no evidence | no evidence |
| 121 | Restore from a backup into the open vault | part [3] | part [57] | no evidence | no evidence | no evidence |
| 122 | Automatic backup to a folder (one-device vault): change folder, include files, stop | part [3] | part [55] | no evidence | no evidence | no evidence |
| 123 | "No backup yet" banner, with Back up and "Not now" | part [3] | part [55] | no evidence | no evidence | no evidence |
| 124 | Restore on a new device from a backup and the emergency key or another device | part [3] | part [58] | no evidence | no evidence | no evidence |
| 125 | Choose the key's form: a picture, or a QR with a passphrase of 8 or more | part [1] | part [2] | part [1] | no evidence | no evidence |
| 126 | Hide the key in a gallery picture or one of your own | part [1] | part [2] | part [1] | no evidence | no evidence |
| 127 | Save the key image: file, drag out, or full screen | part [1] | part [2] | part [1] | no evidence | no evidence |
| 128 | Check that the saved key works | part [3] | part [59] | no evidence | no evidence | no evidence |
| 129 | "Saved on my other device", and "not saved" banner until checked | part [3] | part [4] | no evidence | no evidence | no evidence |
| 130 | A new key picture goes to the other device | part [3] | part [59] | no evidence | no evidence | no evidence |
| 131 | Make a new code and key (one-device vault); the old key stops working | part [3] | part [60] | no evidence | no evidence | no evidence |
| 132 | Keep the backup and key: the last pages of a one-device setup | part [3] | part [61] | no evidence | no evidence | no evidence |
| 133 | Open the vault with the emergency key: scan, choose or drop, then the vault's name | part [3] | part [60] | no evidence | no evidence | no evidence |
| 134 | "Opened with your key": what to do next | part [3] | part [62] | no evidence | no evidence | no evidence |
| 135 | Add a device after opening with the key | part [3] | part [63] | no evidence | no evidence | no evidence |
| 136 | Replace a lost device with the emergency key | part [3] | part [63] | no evidence | no evidence | no evidence |
| 137 | In the decoy, making an emergency key looks the same, but the key is for show | part [3] | part [60] | no evidence | no evidence | no evidence |
| 138 | Show an entry in the decoy | part [3] | part [64] | no evidence | no evidence | no evidence |
| 139 | Use retired logins as decoys (on by default) | part [3] | part [64] | no evidence | no evidence | no evidence |
| 140 | Any other valid name opens the decoy vault; it looks like a real one | yes [1] | yes [2] | yes [1] | no evidence | no evidence |
| 141 | What is done in the decoy goes in its own activity | part [3] | part [65] | no evidence | no evidence | no evidence |
| 142 | Delete vault from the decoy deletes everything on this Mac | part [3] | part [66] | no evidence | no evidence | no evidence |
| 143 | Choose what is shared: everything, or by kind | part [3] | part [67] | no evidence | no evidence | no evidence |
| 144 | Share or stop sharing one entry | part [3] | part [67] | no evidence | no evidence | no evidence |
| 145 | Show a share code (QR, Copy code, Send code) | part [3] | part [68] | no evidence | no evidence | no evidence |
| 146 | "Share with ‹name›?" Share or Don't | part [3] | part [69] | no evidence | no evidence | no evidence |
| 147 | Progress of a share, files after | part [3] | part [70] | no evidence | no evidence | no evidence |
| 148 | Take shared logins by scanning someone's code | part [3] | part [69] | no evidence | no evidence | no evidence |
| 149 | Share with another account on this Mac; "Use" or "Not now" there | no [48] | no evidence | no evidence | no evidence | no evidence |
| 150 | What a member may see and change: one page per member | part [3] | part [67] | no evidence | no evidence | no evidence |
| 151 | Remove a member | part [3] | part [67] | no evidence | no evidence | no evidence |
| 152 | A member's edits and new logins come back to the owner | part [3] | part [70] | no evidence | no evidence | no evidence |
| 153 | A member edits a shared note, or opens a shared file | part [3] | part [21] | no evidence | no evidence | no evidence |
| 154 | The vault's devices, with last sync | part [3] | part [71] | no evidence | no evidence | no evidence |
| 155 | Add a third device, or replace one | part [3] | part [63] | no evidence | no evidence | no evidence |
| 156 | Join an existing vault as the new device | part [3] | part [63] | no evidence | no evidence | no evidence |
| 158 | "SSH keys for two devices will stop working" question | part [3] | part [63] | no evidence | no evidence | no evidence |
| 159 | Rename the vault | part [3] | part [72] | no evidence | no evidence | no evidence |
| 161 | Where the key is stored | part [3] | part [73] | no evidence | no evidence | no evidence |
| 162 | Delete the vault from this Mac, by typing DELETE | part [3] | part [66] | no evidence | no evidence | no evidence |
| 163 | Devices sync by themselves when both are open on the same network | part [3] | part [74] | no evidence | no evidence | no evidence |
| 164 | Locked devices sync too: Get finds what the other just saved | part [3] | part [74] | no evidence | no evidence | no evidence |
| 165 | Sync away from home, over tailcat or iroh | part [3] | part [75] | no evidence | no evidence | no evidence |
| 166 | After an unlock the link stays open and carries each change | part [3] | part [76] | no evidence | no evidence | no evidence |
| 167 | Files follow the sync, with progress | part [3] | part [77] | no evidence | no evidence | no evidence |
| 168 | A device left behind by a key change is told so | part [3] | no evidence | no evidence | no evidence | no evidence |
| 169 | Inbox: what arrived, what waits, and the connections with their last try | part [3] | part [78] | no evidence | no evidence | no evidence |
| 170 | Remind me about unsynced passwords (daily at 10:00, once a save is 12 hours old) | part [1] | part [79] | part [1] | no evidence | no evidence |
| 171 | "Saved. Joins the vault at next unlock." and the row that waits | part [3] | part [17] | no evidence | no evidence | no evidence |
| 179 | Paste an existing SSH key; copy the public key | part [3] | part [80] | no evidence | no evidence | no evidence |
| 182 | Steps to add the extension, per browser | part [3] | part [81] | no evidence | no evidence | no evidence |
| 183 | Fill a login from the popup or with Shift-Command-L | part [3] | no evidence | no evidence | no evidence | no evidence |
| 184 | Search and copy in the popup | part [3] | no evidence | no evidence | no evidence | no evidence |
| 185 | Add or edit a login in the popup | part [3] | no evidence | no evidence | no evidence | no evidence |
| 186 | "Save?" after signing in with a new password | part [3] | no evidence | no evidence | no evidence | no evidence |
| 187 | Generate a password in the page | part [3] | no evidence | no evidence | no evidence | no evidence |
| 188 | Fill a card (vault unlocked) | part [3] | no evidence | no evidence | no evidence | no evidence |
| 189 | Fill a one-time code; ask the other device or the owner for it | part [3] | no evidence | no evidence | no evidence | no evidence |
| 190 | Save a 2FA code from the page's QR or setup key | part [3] | no evidence | no evidence | no evidence | no evidence |
| 191 | Fill on another address adds it to the login | part [3] | no evidence | no evidence | no evidence | no evidence |
| 193 | Only Vulti's own signed helpers may talk to the app | yes [3] | part [82] | part [3] | no evidence | no evidence |
| 198 | Connect Claude Code, Codex or another agent by the bundled helper | part [3] | no evidence | no evidence | no evidence | no evidence |
| 199 | Allow an agent: which logins, for how long | part [3] | part [83] | no evidence | no evidence | no evidence |
| 200 | Banner while an agent has access; End | part [3] | part [84] | no evidence | no evidence | no evidence |
| 201 | An agent changes a password: start, fill, commit or abort | part [3] | part [83] | no evidence | no evidence | no evidence |
| 202 | An agent checks that a login still works | part [3] | part [83] | no evidence | no evidence | no evidence |
| 203 | An agent sorts logins: label, site, user name, second factor, note, retire | part [3] | part [83] | no evidence | no evidence | no evidence |
| 204 | An agent moves a secret out of notes, converts an entry, adds a secret | part [3] | part [83] | no evidence | no evidence | no evidence |
| 205 | An agent lists and settles pending saves | part [3] | no evidence | no evidence | no evidence | no evidence |
| 206 | A bot asks for logins: allow for a day, week, month or year, or decline | part [3] | part [85] | no evidence | no evidence | no evidence |
| 207 | Each bot's logins: ask first or always available; end access | part [3] | part [85] | no evidence | no evidence | no evidence |
| 208 | Reused, weak and to-change passwords, with counts | part [3] | part [46] | no evidence | no evidence | no evidence |
| 209 | Not used in six months, with Retire | part [3] | no evidence | no evidence | no evidence | no evidence |
| 210 | Change password on the site | part [3] | part [86] | no evidence | no evidence | no evidence |
| 211 | Check passwords against known breaches | no [3] | part [87] | no evidence | no evidence | no evidence |
| 212 | Last 100 events of this vault | part [3] | part [46] | no evidence | no evidence | no evidence |
| 213 | Settings page | part [3] | part [81] | no evidence | no evidence | no evidence |
| 214 | On trial: "Use iroh as well as tailcat", with counts of each | no evidence | no evidence | no evidence | no evidence | no evidence |
| 215 | Help topics, and (?) buttons that go after "Got it" | part [3] | part [88] | no evidence | no evidence | no evidence |
| 216 | Vulti Help window (Command-?) | part [3] | part [81] | no evidence | no evidence | no evidence |
| 217 | Docs, Privacy, Terms and Version | part [3] | part [81] | no evidence | no evidence | no evidence |
| 218 | Error message in one alert | part [3] | part [89] | no evidence | no evidence | no evidence |
| 219 | Eleven languages, light and dark | part [3] | part [81] | no evidence | no evidence | no evidence |
| 220 | Window at least 460 by 600; no "New" menu item | part [3] | part [81] | no evidence | no evidence | no evidence |
| 221 | Keys: Return for the main button, Esc for Cancel, note shortcuts | part [3] | part [90] | no evidence | no evidence | no evidence |
| LIN-1 | Join on a Wi-Fi item: adds the network and connects (NetworkManager) | no evidence | no evidence | no evidence | no evidence | no evidence |
| LIN-2 | Take Photo: the computer camera takes a picture for Files | no evidence | no evidence | no evidence | no evidence | no evidence |
| LIN-3 | Scan can read a code picture pasted from the clipboard | no evidence | no evidence | no evidence | no evidence | no evidence |
| LIN-4 | Menu bar (File, Vault, Help) with Ctrl+N, Ctrl+F, Ctrl+L and Ctrl+, shortcuts | no evidence | no evidence | no evidence | no evidence | no evidence |
| LIN-5 | vulti-agent: a windowless sharing member with its own MCP tools, for an AI agent on a server | no evidence | no evidence | no evidence | no evidence | no evidence |
| LIN-6 | Browser extension also registered for Flatpak Chromium browsers | no evidence | no evidence | no evidence | no evidence | no evidence |

Sources: [1] `reports/linux/rows.tsv` 69c74339; [2] `checks/linux/vault.py` 093bff60; [3] `reports/linux/plan.md` ffa1acf8; [4] `blood/ui_app/tests/setup_screens_tests.blood` 78930ab7; [5] `blood/ui_app/tests/no_vault_tests.blood` f82fcdb6; [6] `blood/ui_app/tests/own_keys_tests.blood` 007713df; [7] `blood/ui_app/tests/list_keys_tests.blood` 61cf3021; [8] `blood/ui_app/pair.sh` 15cb7099; [9] `blood/ui_app/tests/camera_tests.blood` 7bc286f7; [10] `blood/ui_app/tests/scan_asks_tests.blood` 35c4124b; [11] `blood/ui_app/tests/link_code_tests.blood` 7a888f12; [12] `blood/ui_app/tests/jobs_tests.blood` 281fc47f; [13] `linux/ui_shell/on_linux/watched.blood` da90feb3; [14] `checks/linux/once.py` 093bff60; [15] `blood/ui_app/tests/checks_tests.blood` 62087181; [16] `linux/ui_shell/on_linux/keys_linux.blood` da90feb3; [17] `blood/ui_app/tests/locked_tests.blood` 7a86af16; [18] `blood/ui_app/tests/get_held_tests.blood` 638832a9; [19] `linux/ui_shell/on_linux/real_app.blood` da90feb3; [20] `blood/ui_app/tests/throttle_tests.blood` 7f48349c; [21] `blood/ui_app/tests/with_me_tests.blood` 9673b501; [22] `blood/ui_app/tests/pieces_tests.blood` 69354915; [23] `checks/linux/host.py` 85b78c96; [24] `blood/ui_app/tests/screens_tests.blood` 15cb7099; [25] `blood/list_model/list_model_tests.blood` 8cb3786f; [26] `blood/list_model/list_model_tests.blood` 5af58e62; [27] `blood/ui_app/tests/list_keys_tests.blood` d8854236; [28] `blood/ui_app/tests/site_page_tests.blood` 4862725c; [29] `blood/ui_app/tests/d_rowmenu_tests.blood` ad171ad6; [30] `blood/ui_app/tests/pills_tests.blood` 9dcfbe24; [31] `blood/ui_app/tests/ways_tests.blood` 9dcfbe24; [32] `reports/walks/README.md` fab79102; [33] `blood/ui_app/walk.sh` 15cb7099; [34] `blood/ui_app/tests/items_tests.blood` 5cc38fe8; [35] `blood/ui_app/tests/whole_tests.blood` cedcc5d5; [36] `blood/ui_app/tests/quick_sites_tests.blood` 470ed17c; [37] `blood/ui_app/tests/uses_tests.blood` 53d863ac; [38] `blood/ui_app/tests/factor_tests.blood` 750d54fa; [39] `blood/ui_app/tests/held_tests.blood` 6fce80f4; [40] `blood/ui_app/tests/whole_tests.blood` f3c0a379; [41] `blood/genpass/genpass_tests.blood` 4cb1240b; [42] `blood/ui_app/tests/scan_tests.blood` 008b261a; [43] `blood/ui_app/tests/asks_tests.blood` 4d967106; [44] `blood/ui_app/tests/camera_tests.blood` 4c1415bf; [45] `blood/ui_app/tests/import_codes_tests.blood` 929cb7a0; [46] `blood/ui_app/tests/items_tests.blood` 7a22e39e; [47] `blood/ui_app/tests/items_tests.blood` ca99f05a; [48] `reports/linux/plan.md` cefe68c6; [49] `blood/ui_app/tests/photos_tests.blood` 149baaf7; [50] `blood/ui_app/tests/files_tests.blood` 1b74868d; [51] `blood/ui_app/tests/files_tests.blood` 7cb45e7f; [52] `blood/ui_app/tests/d_drops_tests.blood` ad171ad6; [53] `blood/ui_app/tests/pictures_tests.blood` 9ad89787; [54] `blood/ui_app/tests/d_note_tests.blood` 887cb104; [55] `blood/ui_app/tests/backup_tests.blood` ab84f3f8; [56] `linux/ui_shell/on_linux/trash_linux.blood` da90feb3; [57] `blood/ui_app/tests/keep_tests.blood` bbe856ee; [58] `blood/ui_app/tests/restore_tests.blood` c0be053a; [59] `blood/ui_app/tests/key_pictures_tests.blood` e348a23c; [60] `blood/ui_app/tests/d_export_tests.blood` a314b769; [61] `blood/ui_app/tests/images_tests.blood` 5b090509; [62] `blood/ui_app/tests/two_tests.blood` 9bf5f959; [63] `blood/ui_app/tests/adding_tests.blood` 68c6269a; [64] `blood/ui_app/tests/decoy_tests.blood` 9dcfbe24; [65] `blood/ui_app/tests/activity_tests.blood` 7a3a3e8a; [66] `blood/ui_app/tests/core_tests.blood` ab56167f; [67] `blood/ui_app/tests/share_tests.blood` dc02aab7; [68] `blood/ui_app/tests/share_host_tests.blood` 9673b501; [69] `blood/ui_app/tests/joined_tests.blood` 284fc0f3; [70] `blood/ui_app/tests/share_host_tests.blood` 610dfc45; [71] `blood/ui_app/tests/devices_tests.blood` ab84f3f8; [72] `blood/ui_app/tests/renaming_tests.blood` 2d562622; [73] `blood/ui_app/tests/devices_tests.blood` 95e67588; [74] `blood/ui_app/tests/auto_tests.blood` d0cf1368; [75] `checks/net/road/app.sh` b1bb32ca; [76] `blood/ui_app/tests/two_tests.blood` 15cb7099; [77] `blood/ui_app/tests/auto_tests.blood` bd1e2f04; [78] `blood/ui_app/tests/inbox_screens_tests.blood` a86fa88b; [79] `checks/linux/reminder.py` 84cc7888; [80] `blood/ui_app/tests/d_ssh_tests.blood` 7c3d24cf; [81] `blood/ui_app/tests/d_settings_tests.blood` f795771e; [82] `checks/linux/doors.py` 093bff60; [83] `blood/ui_app/tests/d_agent_tests.blood` f0e73918; [84] `blood/ui_app/tests/d_agent_tests.blood` a5d29897; [85] `blood/ui_app/tests/d_bots_tests.blood` 09e26dff; [86] `blood/ui_app/tests/files_tests.blood` 4e32f2cf; [87] `blood/ui_app/tests/d_breach_tests.blood` b753457d; [88] `blood/ui_app/tests/os_names.blood` 248fcada; [89] `blood/ui_app/tests/d_help_tests.blood` f795771e; [90] `blood/ui_app/tests/return_tests.blood` d4811225

## Windows desktop: every row

| # | Feature | built | linux | mac | looks | faster |
|---|---|---|---|---|---|---|
| 1 | "How Vulti works" sheet on the first start | part [1] | no evidence | no evidence | no evidence | no evidence |
| 2 | Choose how many devices the vault gets: one, two or three (three recommended) | part [1] | no evidence | part [2] | no evidence | no evidence |
| 3 | Name the vault, typed twice, with a warning that the name can't be recovered | part [1] | no evidence | part [2] | no evidence | no evidence |
| 4 | Make a one-device vault: this Mac with a QR code (and passphrase) or a picture key, both checked before the vault is saved | part [1] | part [3] | part [2] | no evidence | no evidence |
| 5 | Make a two-device vault with an emergency key | part [1] | no evidence | no evidence | no evidence | no evidence |
| 6 | Make a three-device vault | part [1] | no evidence | no evidence | no evidence | no evidence |
| 7 | See each step of joining, with the device names | part [1] | no evidence | no evidence | no evidence | no evidence |
| 8 | Join as a new device by scanning the code of the first | part [1] | no evidence | no evidence | no evidence | no evidence |
| 9 | Cancel a setup or any other run half way | part [1] | no evidence | no evidence | no evidence | no evidence |
| 10 | "No vault on this device. Create one with that name?" (only on a Mac with no vault at all) | part [1] | no evidence | no evidence | no evidence | no evidence |
| 11 | Identity problem banner, "Make a new key" | part [1] | no evidence | no evidence | no evidence | no evidence |
| 12 | "Software key" mark when the Mac has no Secure Enclave key | part [1] | no evidence | no evidence | no evidence | no evidence |
| 13 | Unlock with another device: this Mac shows the code | part [1] | no evidence | no evidence | no evidence | no evidence |
| 14 | Unlock with another device: this Mac scans the code | part [4] | no evidence | no evidence | no evidence | no evidence |
| 15 | Unlock a one-device vault: scan its QR code and type the passphrase, or use its picture key | part [1] | part [3] | part [2] | no evidence | no evidence |
| 17 | A code read from a picture or a dropped image instead of the camera | part [1] | no evidence | part [2] | no evidence | no evidence |
| 18 | "Not a Vulti code" for any other code; a note for a passkey sign-in code | part [1] | no evidence | part [2] | no evidence | no evidence |
| 19 | The camera opens by itself when another device shows a code to scan | part [4] | no evidence | no evidence | no evidence | no evidence |
| 20 | Allow the camera, or open its settings when it was refused | no evidence | no evidence | no evidence | no evidence | no evidence |
| 21 | Show this vault's code again to link one more device while unlocked | part [1] | no evidence | no evidence | no evidence | no evidence |
| 22 | Lock button | part [1] | part [3] | part [2] | no evidence | no evidence |
| 23 | Locks after 15 idle minutes (10 more while a question waits, not during a run) | part [1] | no evidence | no evidence | no evidence | no evidence |
| 24 | Locks when the Mac sleeps, the screen locks or the account switches | part [1] | part [1] | no evidence | no evidence | no evidence |
| 25 | Locks when the window closes, and quits unless the SSH agent is on | part [1] | no evidence | no evidence | no evidence | no evidence |
| 26 | A second copy of the app brings the first to the front and quits | part [1] | no evidence | no evidence | no evidence | no evidence |
| 27 | Add device locks the open vault first, and the run goes on | part [1] | no evidence | no evidence | no evidence | no evidence |
| 28 | Get: type a site, app or file, one device check, see the login | part [5] | no evidence | part [2] | no evidence | no evidence |
| 29 | Get finds nothing: "None found", Add, or "Try the full site" | part [1] | no evidence | part [2] | no evidence | no evidence |
| 30 | Hold Get for half a second: searches what the decoy vault shows | part [1] | no evidence | no evidence | no evidence | no evidence |
| 31 | Reveal and copy from a found card | part [1] | no evidence | no evidence | no evidence | no evidence |
| 32 | A copied secret leaves the clipboard after 60 s, and at quit | part [1] | part [1] | no evidence | no evidence | no evidence |
| 33 | Get slows down after many misses or many hits | part [1] | no evidence | no evidence | no evidence | no evidence |
| 34 | Edit a login while locked | part [1] | no evidence | no evidence | no evidence | no evidence |
| 35 | Get a card, an ID, a Wi-Fi network or a secret key | part [1] | no evidence | part [2] | no evidence | no evidence |
| 36 | Show a Wi-Fi network's QR code from a found card | part [1] | no evidence | no evidence | no evidence | no evidence |
| 37 | A found file: "Unlock to open"; a file shared with me: Open, Save | part [1] | no evidence | no evidence | no evidence | no evidence |
| 38 | See the one-time code of a found login, with its countdown | part [1] | no evidence | no evidence | no evidence | no evidence |
| 39 | Add while locked, from +: login, note, card, file, ID, Wi-Fi, secret key | part [1] | no evidence | no evidence | no evidence | no evidence |
| 40 | Drop files on the locked home to save them | part [6] | no evidence | no evidence | no evidence | no evidence |
| 41 | Scan, Unlock and Add vault buttons; the version at the foot | part [1] | no evidence | no evidence | no evidence | no evidence |
| 43 | Leave a shared vault from the locked home | part [1] | no evidence | no evidence | no evidence | no evidence |
| 44 | The list, in letter sections, with a letter grid from 40 rows | part [1] | no evidence | no evidence | no evidence | no evidence |
| 45 | Search | part [1] | no evidence | part [2] | no evidence | part [7] |
| 46 | Passwords or Files | part [1] | no evidence | no evidence | no evidence | no evidence |
| 47 | Sort by name, newest, recently changed, label, user name, or retired | part [1] | no evidence | part [2] | no evidence | no evidence |
| 48 | Show only one kind: passwords, files, 2FA, cards, IDs, Wi-Fi, notes, secrets | part [1] | no evidence | no evidence | no evidence | no evidence |
| 50 | Recently used at the top | part [1] | no evidence | no evidence | no evidence | no evidence |
| 51 | Several accounts of one site under one row | part [1] | no evidence | no evidence | no evidence | no evidence |
| 52 | Groups by label or user name that fold; Show more | part [1] | no evidence | no evidence | no evidence | no evidence |
| 53 | A row's menu: share, decoy, move | part [1] | no evidence | no evidence | no evidence | no evidence |
| 54 | The pill: this vault, shared, decoy, and "with me" | part [1] | no evidence | no evidence | no evidence | no evidence |
| 55 | The + menu | part [1] | no evidence | no evidence | no evidence | no evidence |
| 56 | "Preparing Get and AutoFill" and "Syncing with your other device" lines | part [1] | no evidence | no evidence | no evidence | no evidence |
| 57 | How the devices are linked (local, direct or relay), at the foot | part [1] | no evidence | no evidence | no evidence | no evidence |
| 58 | Add a login | part [1] | part [3] | part [2] | no evidence | no evidence |
| 59 | See a login | part [1] | part [3] | part [2] | no evidence | no evidence |
| 60 | Edit a login | part [1] | no evidence | part [2] | no evidence | no evidence |
| 61 | Delete a login | part [1] | part [3] | part [2] | no evidence | no evidence |
| 62 | Retire a login, and restore it | part [1] | no evidence | part [2] | no evidence | no evidence |
| 63 | Notes on a login | part [1] | part [3] | part [2] | no evidence | no evidence |
| 64 | Other addresses of the same login | part [1] | no evidence | no evidence | no evidence | no evidence |
| 65 | Label, from the list or "Your own" | part [1] | no evidence | no evidence | no evidence | no evidence |
| 66 | Quick access on or off for one login | part [1] | no evidence | no evidence | no evidence | no evidence |
| 67 | Password history | part [1] | no evidence | no evidence | no evidence | no evidence |
| 68 | When and where it was used | part [1] | no evidence | no evidence | no evidence | no evidence |
| 69 | Open the site | part [1] | no evidence | no evidence | no evidence | no evidence |
| 70 | Other two-factor way (text message, email, app, key) and where it goes | part [1] | no evidence | no evidence | no evidence | no evidence |
| 71 | Two devices changed one login: Update, Keep both or Discard | part [1] | no evidence | no evidence | no evidence | no evidence |
| 72 | Generate a password | part [1] | no evidence | part [2] | no evidence | part [7] |
| 73 | Choose words (2 to 5), numbers and special characters | part [1] | no evidence | no evidence | no evidence | no evidence |
| 74 | Strength of a password | part [1] | no evidence | no evidence | no evidence | no evidence |
| 75 | See and copy a login's code, with its countdown | part [1] | no evidence | part [2] | no evidence | part [7] |
| 76 | Add a code with the camera or a picture of the QR | part [1] | no evidence | no evidence | no evidence | no evidence |
| 77 | Add a code by typing the setup key | part [1] | part [3] | part [2] | no evidence | no evidence |
| 78 | Remove a code | part [1] | no evidence | no evidence | no evidence | no evidence |
| 79 | Keep the code split over two devices, or whole on one ("Code on one device") | part [1] | no evidence | no evidence | no evidence | no evidence |
| 80 | Get a split code: the other device sends its half | part [1] | no evidence | no evidence | no evidence | no evidence |
| 81 | See the code or the card's CVV here instead ("Show code") | part [1] | no evidence | no evidence | no evidence | no evidence |
| 82 | Ask the vault's owner for a code (as a member) | part [1] | no evidence | no evidence | no evidence | no evidence |
| 83 | Add a code from an otpauth link opened on the Mac | part [1] | no evidence | no evidence | no evidence | no evidence |
| 84 | Import codes: Google Authenticator by camera or picture | part [1] | no evidence | no evidence | no evidence | no evidence |
| 85 | Import codes from an Aegis, 2FAS or otpauth file | part [1] | no evidence | no evidence | no evidence | no evidence |
| 88 | See that a login has a passkey, and remove it | part [1] | no evidence | no evidence | no evidence | no evidence |
| 89 | Add and edit a card, with its network | part [1] | no evidence | part [2] | no evidence | no evidence |
| 91 | Add an ID, with date pickers | part [1] | no evidence | no evidence | no evidence | no evidence |
| 92 | Scan an ID from a picture | part [4] | no evidence | no evidence | no evidence | no evidence |
| 93 | Add a Wi-Fi network, by hand or from its code | part [1] | no evidence | part [2] | no evidence | no evidence |
| 94 | Show a Wi-Fi network's QR code | part [1] | no evidence | no evidence | no evidence | no evidence |
| 95 | Add a private key or an API key | part [1] | no evidence | no evidence | no evidence | no evidence |
| 96 | See, reveal and copy an item's fields | part [1] | no evidence | no evidence | no evidence | no evidence |
| 97 | Delete an item | part [1] | no evidence | no evidence | no evidence | no evidence |
| 98 | Up to four photos on an item | part [1] | no evidence | no evidence | no evidence | no evidence |
| 99 | Add a file | part [1] | no evidence | no evidence | no evidence | no evidence |
| 100 | A file over 16 MB is refused | part [1] | no evidence | no evidence | no evidence | no evidence |
| 101 | Preview, open in Quick Look, and export a file | part [4] | no evidence | no evidence | no evidence | no evidence |
| 102 | A file not on this Mac yet says so and is fetched from another device | part [1] | no evidence | no evidence | no evidence | no evidence |
| 103 | Rename, edit or delete a file | part [1] | no evidence | no evidence | no evidence | no evidence |
| 104 | Drop files on the list, a folder, or the Dock icon; "Open With" | part [6] | part [6] | no evidence | no evidence | no evidence |
| 105 | Add pictures from a file, Photos, or an iPhone's camera | part [1] | no evidence | no evidence | no evidence | no evidence |
| 106 | Look through pictures: arrows, Left and Right, Esc | part [1] | no evidence | no evidence | no evidence | no evidence |
| 107 | New note, saved as you type; an empty one goes | part [1] | no evidence | part [2] | no evidence | no evidence |
| 108 | Format a note: headings, bold, italic, strike, checklist, bullets, numbers, quote, code, link, table | part [1] | no evidence | no evidence | no evidence | no evidence |
| 109 | Tick a box and open a link in a note | part [1] | no evidence | no evidence | no evidence | no evidence |
| 110 | Pictures inside a note | part [1] | no evidence | no evidence | no evidence | no evidence |
| 111 | A note's menu: move, show in decoy, shared, delete | part [1] | no evidence | no evidence | no evidence | no evidence |
| 112 | Make, rename and delete a folder | part [1] | no evidence | no evidence | no evidence | no evidence |
| 113 | Go in and out of folders | part [1] | no evidence | no evidence | no evidence | no evidence |
| 114 | Move a file or folder, by menu or by dragging | part [1] | no evidence | no evidence | no evidence | no evidence |
| 115 | Import passwords from a CSV file | part [1] | no evidence | no evidence | no evidence | part [7] |
| 117 | Move the CSV to the Trash afterwards | part [1] | no evidence | no evidence | no evidence | no evidence |
| 119 | Export everything as CSV | part [1] | no evidence | no evidence | no evidence | part [7] |
| 120 | Save an encrypted backup | part [1] | no evidence | no evidence | no evidence | no evidence |
| 121 | Restore from a backup into the open vault | part [1] | no evidence | no evidence | no evidence | no evidence |
| 122 | Automatic backup to a folder (one-device vault): change folder, include files, stop | part [1] | no evidence | no evidence | no evidence | no evidence |
| 123 | "No backup yet" banner, with Back up and "Not now" | part [1] | no evidence | no evidence | no evidence | no evidence |
| 124 | Restore on a new device from a backup and the emergency key or another device | part [1] | no evidence | no evidence | no evidence | no evidence |
| 125 | Choose the key's form: a picture, or a QR with a passphrase of 8 or more | part [1] | no evidence | part [2] | no evidence | no evidence |
| 126 | Hide the key in a gallery picture or one of your own | part [1] | no evidence | part [2] | no evidence | no [7] |
| 127 | Save the key image: file, drag out, or full screen | part [6] | no evidence | no evidence | no evidence | no evidence |
| 128 | Check that the saved key works | part [1] | no evidence | part [2] | no evidence | no evidence |
| 129 | "Saved on my other device", and "not saved" banner until checked | part [1] | no evidence | no evidence | no evidence | no evidence |
| 130 | A new key picture goes to the other device | part [1] | no evidence | no evidence | no evidence | no evidence |
| 131 | Make a new code and key (one-device vault); the old key stops working | part [1] | no evidence | no evidence | no evidence | no evidence |
| 132 | Keep the backup and key: the last pages of a one-device setup | part [1] | no evidence | no evidence | no evidence | no evidence |
| 133 | Open the vault with the emergency key: scan, choose or drop, then the vault's name | part [1] | no evidence | part [2] | no evidence | no evidence |
| 134 | "Opened with your key": what to do next | part [1] | no evidence | no evidence | no evidence | no evidence |
| 135 | Add a device after opening with the key | part [1] | no evidence | no evidence | no evidence | no evidence |
| 136 | Replace a lost device with the emergency key | part [1] | no evidence | no evidence | no evidence | no evidence |
| 137 | In the decoy, making an emergency key looks the same, but the key is for show | part [1] | no evidence | no evidence | no evidence | no evidence |
| 138 | Show an entry in the decoy | part [1] | no evidence | no evidence | no evidence | no evidence |
| 139 | Use retired logins as decoys (on by default) | part [1] | no evidence | no evidence | no evidence | no evidence |
| 140 | Any other valid name opens the decoy vault; it looks like a real one | part [1] | no evidence | part [2] | no evidence | no evidence |
| 141 | What is done in the decoy goes in its own activity | part [1] | no evidence | no evidence | no evidence | no evidence |
| 142 | Delete vault from the decoy deletes everything on this Mac | part [1] | no evidence | no evidence | no evidence | no evidence |
| 143 | Choose what is shared: everything, or by kind | part [1] | no evidence | no evidence | no evidence | no evidence |
| 144 | Share or stop sharing one entry | part [1] | no evidence | no evidence | no evidence | no evidence |
| 145 | Show a share code (QR, Copy code, Send code) | part [1] | no evidence | no evidence | no evidence | no evidence |
| 146 | "Share with ‹name›?" Share or Don't | part [1] | no evidence | no evidence | no evidence | no evidence |
| 147 | Progress of a share, files after | part [1] | no evidence | no evidence | no evidence | no evidence |
| 148 | Take shared logins by scanning someone's code | part [1] | no evidence | no evidence | no evidence | no evidence |
| 149 | Share with another account on this Mac; "Use" or "Not now" there | part [4] | no evidence | no evidence | no evidence | no evidence |
| 150 | What a member may see and change: one page per member | part [1] | no evidence | no evidence | no evidence | no evidence |
| 151 | Remove a member | part [1] | no evidence | no evidence | no evidence | no evidence |
| 152 | A member's edits and new logins come back to the owner | part [1] | no evidence | no evidence | no evidence | no evidence |
| 153 | A member edits a shared note, or opens a shared file | part [1] | no evidence | no evidence | no evidence | no evidence |
| 154 | The vault's devices, with last sync | part [1] | no evidence | no evidence | no evidence | no evidence |
| 155 | Add a third device, or replace one | part [1] | no evidence | no evidence | no evidence | no evidence |
| 156 | Join an existing vault as the new device | part [1] | no evidence | no evidence | no evidence | no evidence |
| 158 | "SSH keys for two devices will stop working" question | part [1] | no evidence | no evidence | no evidence | no evidence |
| 159 | Rename the vault | part [1] | no evidence | no evidence | no evidence | no evidence |
| 161 | Where the key is stored | part [1] | no evidence | no evidence | no evidence | no evidence |
| 162 | Delete the vault from this Mac, by typing DELETE | part [1] | no evidence | part [2] | no evidence | no evidence |
| 163 | Devices sync by themselves when both are open on the same network | part [1] | no evidence | no evidence | no evidence | no evidence |
| 164 | Locked devices sync too: Get finds what the other just saved | part [1] | no evidence | no evidence | no evidence | no evidence |
| 165 | Sync away from home, over tailcat or iroh | part [1] | no evidence | no evidence | no evidence | no evidence |
| 166 | After an unlock the link stays open and carries each change | part [1] | no evidence | no evidence | no evidence | no evidence |
| 167 | Files follow the sync, with progress | part [1] | no evidence | no evidence | no evidence | no evidence |
| 168 | A device left behind by a key change is told so | part [1] | no evidence | no evidence | no evidence | no evidence |
| 169 | Inbox: what arrived, what waits, and the connections with their last try | part [1] | no evidence | no evidence | no evidence | no evidence |
| 170 | Remind me about unsynced passwords (daily at 10:00, once a save is 12 hours old) | yes [8] | part [9] | no evidence | no evidence | no evidence |
| 171 | "Saved. Joins the vault at next unlock." and the row that waits | part [1] | no evidence | no evidence | no evidence | no evidence |
| 179 | Paste an existing SSH key; copy the public key | part [1] | no evidence | no evidence | no evidence | no evidence |
| 182 | Steps to add the extension, per browser | yes [10] | no evidence | part [10] | no evidence | no evidence |
| 183 | Fill a login from the popup or with Shift-Command-L | part [10] | no evidence | no evidence | no evidence | no evidence |
| 184 | Search and copy in the popup | part [10] | no evidence | no evidence | no evidence | no evidence |
| 185 | Add or edit a login in the popup | part [11] | no evidence | no evidence | no evidence | no evidence |
| 186 | "Save?" after signing in with a new password | part [11] | no evidence | no evidence | no evidence | no evidence |
| 187 | Generate a password in the page | part [11] | no evidence | no evidence | no evidence | no evidence |
| 188 | Fill a card (vault unlocked) | part [11] | no evidence | no evidence | no evidence | no evidence |
| 189 | Fill a one-time code; ask the other device or the owner for it | part [10] | no evidence | no evidence | no evidence | no evidence |
| 190 | Save a 2FA code from the page's QR or setup key | part [10] | no evidence | no evidence | no evidence | no evidence |
| 191 | Fill on another address adds it to the login | part [10] | no evidence | no evidence | no evidence | no evidence |
| 193 | Only Vulti's own signed helpers may talk to the app | part [11] | no evidence | part [12] | no evidence | no evidence |
| 198 | Connect Claude Code, Codex or another agent by the bundled helper | part [11] | no evidence | part [12] | no evidence | no evidence |
| 199 | Allow an agent: which logins, for how long | part [11] | no evidence | no evidence | no evidence | no evidence |
| 200 | Banner while an agent has access; End | part [11] | no evidence | no evidence | no evidence | no evidence |
| 201 | An agent changes a password: start, fill, commit or abort | part [11] | no evidence | no evidence | no evidence | no evidence |
| 202 | An agent checks that a login still works | part [11] | no evidence | no evidence | no evidence | no evidence |
| 203 | An agent sorts logins: label, site, user name, second factor, note, retire | part [11] | no evidence | no evidence | no evidence | no evidence |
| 204 | An agent moves a secret out of notes, converts an entry, adds a secret | part [11] | no evidence | no evidence | no evidence | no evidence |
| 205 | An agent lists and settles pending saves | part [11] | no evidence | no evidence | no evidence | no evidence |
| 206 | A bot asks for logins: allow for a day, week, month or year, or decline | part [11] | no evidence | no evidence | no evidence | no evidence |
| 207 | Each bot's logins: ask first or always available; end access | part [11] | no evidence | no evidence | no evidence | no evidence |
| 208 | Reused, weak and to-change passwords, with counts | part [1] | no evidence | part [2] | no evidence | part [7] |
| 209 | Not used in six months, with Retire | part [1] | no evidence | no evidence | no evidence | no evidence |
| 210 | Change password on the site | part [1] | no evidence | no evidence | no evidence | no evidence |
| 211 | Check passwords against known breaches | part [1] | no evidence | no evidence | no evidence | no evidence |
| 212 | Last 100 events of this vault | part [1] | no evidence | part [2] | no evidence | no evidence |
| 213 | Settings page | part [1] | no evidence | part [2] | no evidence | no evidence |
| 214 | On trial: "Use iroh as well as tailcat", with counts of each | no evidence | no evidence | no evidence | no evidence | no evidence |
| 215 | Help topics, and (?) buttons that go after "Got it" | part [1] | part [13] | no evidence | no evidence | no evidence |
| 216 | Vulti Help window (Command-?) | part [1] | no evidence | no evidence | no evidence | no evidence |
| 217 | Docs, Privacy, Terms and Version | part [1] | no evidence | no evidence | no evidence | no evidence |
| 218 | Error message in one alert | part [1] | no evidence | no evidence | no evidence | no evidence |
| 219 | Eleven languages, light and dark | part [1] | no evidence | no evidence | no evidence | no evidence |
| 220 | Window at least 460 by 600; no "New" menu item | part [1] | no evidence | no evidence | no evidence | no evidence |
| 221 | Keys: Return for the main button, Esc for Cancel, note shortcuts | part [1] | no evidence | no evidence | no evidence | no evidence |
| WIN-1 | Join on a Wi-Fi item: adds the network and connects (Windows WLAN) | no evidence | no evidence | no evidence | no evidence | no evidence |
| WIN-2 | Take Photo: the computer camera takes a picture for Files | no evidence | no evidence | no evidence | no evidence | no evidence |
| WIN-3 | Scan can read a code picture pasted from the clipboard | no evidence | no evidence | no evidence | no evidence | no evidence |
| WIN-4 | Menu bar (File, Vault, Help) with Ctrl+N, Ctrl+F, Ctrl+L and Ctrl+, shortcuts | no evidence | no evidence | no evidence | no evidence | no evidence |
| WIN-5 | vulti-agent: a windowless sharing member with its own MCP tools, for an AI agent on a server | no evidence | no evidence | no evidence | no evidence | no evidence |
| WIN-6 | Window is left out of screenshots and screen sharing while it shows secrets | no evidence | no evidence | no evidence | no evidence | no evidence |
| WIN-7 | Copied secrets are kept out of Windows clipboard history and cloud sync | no evidence | no evidence | no evidence | no evidence | no evidence |

Sources: [1] `reports/windows/plan.md` 4a9a1206; [2] `reports/windows/needs-windows.md` 56199204; [3] `reports/windows/plan.md` d663e17b; [4] `reports/windows/plan.md` 861861ff; [5] `reports/windows/plan.md` 4f75b6a5; [6] `reports/windows/plan.md` 5de58187; [7] `reports/windows/speed.md` 4f75b6a5; [8] `reports/windows/plan.md` 6ed331e1; [9] `checks/windows/reminder.sh` 5de58187; [10] `reports/windows/plan.md` 9d60dada; [11] `windows/ui_shell/doors_win.blood` 89b2e455; [12] `reports/windows/plan.md` 29a33459; [13] `blood/ui_app/tests/os_names.blood` 248fcada
