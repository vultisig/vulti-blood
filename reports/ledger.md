# The ledger: how far each platform is

Built by `checks/ledger/build.py` from main c59ec294 (2026-12-30T13:54:21+00:00); do not edit. Released app: vultisig/vulti `3f6bfc16`. Every cell with a value has its file and commit in `ledger.tsv` and in the source lists below.

**Reading it.** *yes* needs a cited line that is still in the repository; *part* is some of the feature; *no* is a cited failure or difference; *no evidence* is neither. A test is cited, not rerun by this script. An emulator is not a device; a run of the Swift app over the Blood core is not a run of the Blood app. *Fully evidenced* is yes in all five.

**Looks right** (decision 61): on the Mac, looks like the released Mac app; on every other platform, draws as the Blood Mac app does, not as that platform's released app. **Faster** is against the released app of the platform. Linux desktop: the cloud machines are the target (decision 60). Windows: a run under Wine is not a run on Windows.

**The bar is the released apps** (decision 67), and they differ from the pin `3f6bfc16` the rows were read at. Only differences a session has written down are counted (so far rows 72-114 and 208-212, `reports/ui/screens-b.md`).

## Counts (yes, +part)

| Platform | Rows in scope | Built | Tested on Linux | Run on a Mac / device | Looks right (see key) | Faster than the released app | Fully evidenced |
|---|--:|--:|--:|--:|--:|--:|--:|
| Mac app | 219 | 204 (+14) | 127 (+87) | 33 (+72) | 0 | 0 (+7) | 0 |
| iOS app | 201 | 6 (+184) | 3 (+19) | 0 | 0 | 0 | 0 |
| Android app | 196 | 7 (+180) | 3 (+27) | 0 | 0 | 0 | 0 |
| Apple Watch app | 10 | 0 (+4) | 0 (+4) | 0 | 0 | 0 (+2) | 0 |
| Wear OS app | 10 | 0 (+4) | 0 (+3) | 0 | 0 | 0 (+1) | 0 |
| Safari extension | 30 | 0 (+1) | 0 (+1) | 0 | 0 | 0 | 0 |
| AutoFill | 20 | 3 (+9) | 2 (+10) | 0 | 0 | 0 | 0 |
| Chrome extension | 29 | 0 (+2) | 0 (+3) | 0 | 0 | 0 | 0 |
| Wasm app | 221 | 157 (+52) | 110 (+37) | 0 | 0 | 0 | 0 |
| Linux desktop | 203 | 10 (+183) | 9 (+171) | 11 (+14) | 0 | 0 | 0 |
| Windows desktop | 204 | 2 (+33) | 0 (+15) | 0 (+37) | 0 | 0 (+6) | 0 |

The wasm app is held against the whole list (it is no released app).

## The ten rows furthest from done

### Mac app

| # | Feature | built | linux | mac | looks | faster |
|---|---|---|---|---|---|---|
| 214 | On trial: "Use iroh as well as tailcat", with counts of each | no | no evidence | no evidence | no evidence | no evidence |
| 192 | Safari extension: the same popup | part | no evidence | part | no evidence | no evidence |
| 11 | Identity problem banner, "Make a new key" | part | part | no evidence | no evidence | no evidence |
| 65 | Label, from the list or "Your own" | part | part | no | no | no evidence |
| 86 | Create a passkey on a site | part | part | no evidence | no evidence | no evidence |
| 87 | Sign in with a passkey | part | part | no evidence | no evidence | no evidence |
| 168 | A device left behind by a key change is told so | yes | no evidence | no evidence | no evidence | no evidence |
| 39 | Add while locked, from +: login, note, card, file, ID, Wi-Fi, secret key | part | part | part | no | no evidence |
| 140 | Any other valid name opens the decoy vault; it looks like a real one | part | part | part | no evidence | no evidence |
| 165 | Sync away from home, over tailcat or iroh | part | part | part | no evidence | no evidence |

### iOS app

11 rows are level at the bottom; the first ten by number.

| # | Feature | built | linux | mac | looks | faster |
|---|---|---|---|---|---|---|
| 16 | Unlock by a co-signer (Apple Watch) near by | no evidence | no evidence | no evidence | no evidence | no evidence |
| 116 | Import while locked: the file waits for the unlock | no evidence | no evidence | no evidence | no evidence | no evidence |
| 118 | Take logins from Apple Passwords' "Export to app" | no evidence | no evidence | no evidence | no evidence | no evidence |
| 174 | Add a co-signer (Apple Watch) | no evidence | no evidence | no evidence | no evidence | no evidence |
| 214 | On trial: "Use iroh as well as tailcat", with counts of each | no | no evidence | no evidence | no evidence | no evidence |
| IOS-3 | Set up a one-device vault that an Apple Watch opens when near, with its code as fallback | no evidence | no evidence | no evidence | no evidence | no evidence |
| IOS-4 | After that setup, make a spare picture key in case the phone is lost | no evidence | no evidence | no evidence | no evidence | no evidence |
| IOS-6 | Join a saved Wi-Fi network from its detail or found card | no evidence | no evidence | no evidence | no evidence | no evidence |
| IOS-7 | A Vulti code read by the Camera app (vulti.org/c link) opens in Vulti | no evidence | no evidence | no evidence | no evidence | no evidence |
| IOS-8 | A passkey sign-in code scanned in Vulti is handed on to the system, or explained | no evidence | no evidence | no evidence | no evidence | no evidence |

### Android app

| # | Feature | built | linux | mac | looks | faster |
|---|---|---|---|---|---|---|
| 16 | Unlock by a co-signer (Apple Watch) near by | no | no evidence | no evidence | no evidence | no evidence |
| 40 | Drop files on the locked home to save them | no evidence | no evidence | no evidence | no evidence | no evidence |
| 174 | Add a co-signer (Apple Watch) | no | no evidence | no evidence | no evidence | no evidence |
| 214 | On trial: "Use iroh as well as tailcat", with counts of each | no | no evidence | no evidence | no evidence | no evidence |
| 216 | Vulti Help window (Command-?) | no evidence | no evidence | no evidence | no evidence | no evidence |
| AND-3 | Set up a one-device vault that a Wear OS watch opens when near, with its code as fallback | no | no evidence | no evidence | no evidence | no evidence |
| AND-4 | After that setup, make a spare picture key in case the phone is lost | no evidence | no evidence | no evidence | no evidence | no evidence |
| AND-6 | Join a saved Wi-Fi network from its detail or found card | no evidence | no evidence | no evidence | no evidence | no evidence |
| AND-8 | Get a login's one-time code from the watch near by | no | no evidence | no evidence | no evidence | no evidence |
| 5 | Make a two-device vault with an emergency key | part | no evidence | no evidence | no evidence | no evidence |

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

26 rows are level at the bottom; the first ten by number.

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

### Wasm app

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
| 214 | On trial: "Use iroh as well as tailcat", with counts of each | no | no evidence | no evidence | no evidence | no evidence |
| LIN-1 | Join on a Wi-Fi item: adds the network and connects (NetworkManager) | no evidence | no evidence | no evidence | no evidence | no evidence |
| LIN-2 | Take Photo: the computer camera takes a picture for Files | no evidence | no evidence | no evidence | no evidence | no evidence |
| LIN-3 | Scan can read a code picture pasted from the clipboard | no evidence | no evidence | no evidence | no evidence | no evidence |
| LIN-4 | Menu bar (File, Vault, Help) with Ctrl+N, Ctrl+F, Ctrl+L and Ctrl+, shortcuts | no evidence | no evidence | no evidence | no evidence | no evidence |
| LIN-5 | vulti-agent: a windowless sharing member with its own MCP tools, for an AI agent on a server | no evidence | no evidence | no evidence | no evidence | no evidence |
| LIN-6 | Browser extension also registered for Flatpak Chromium browsers | no evidence | no evidence | no evidence | no evidence | no evidence |
| 211 | Check passwords against known breaches | no | part | no evidence | no evidence | no evidence |

### Windows desktop

134 rows are level at the bottom; the first ten by number.

| # | Feature | built | linux | mac | looks | faster |
|---|---|---|---|---|---|---|
| 1 | "How Vulti works" sheet on the first start | no evidence | no evidence | no evidence | no evidence | no evidence |
| 5 | Make a two-device vault with an emergency key | no evidence | no evidence | no evidence | no evidence | no evidence |
| 6 | Make a three-device vault | no evidence | no evidence | no evidence | no evidence | no evidence |
| 7 | See each step of joining, with the device names | no evidence | no evidence | no evidence | no evidence | no evidence |
| 8 | Join as a new device by scanning the code of the first | no evidence | no evidence | no evidence | no evidence | no evidence |
| 9 | Cancel a setup or any other run half way | no evidence | no evidence | no evidence | no evidence | no evidence |
| 10 | "No vault on this device. Create one with that name?" (only on a Mac with no vault at all) | no evidence | no evidence | no evidence | no evidence | no evidence |
| 11 | Identity problem banner, "Make a new key" | no evidence | no evidence | no evidence | no evidence | no evidence |
| 12 | "Software key" mark when the Mac has no Secure Enclave key | no evidence | no evidence | no evidence | no evidence | no evidence |
| 13 | Unlock with another device: this Mac shows the code | no evidence | no evidence | no evidence | no evidence | no evidence |

## Citations that no longer hold (not counted)

- mac 63 linux: `blood/ui_app/walk.sh`
- linux 63 linux: `blood/ui_app/walk.sh`
- windows 1 built: `reports/windows/plan.md`
- windows 2 built: `reports/windows/plan.md`
- windows 3 built: `reports/windows/plan.md`
- windows 4 built: `reports/windows/plan.md`
- windows 5 built: `reports/windows/plan.md`
- windows 6 built: `reports/windows/plan.md`
- windows 7 built: `reports/windows/plan.md`
- windows 8 built: `reports/windows/plan.md`
- windows 9 built: `reports/windows/plan.md`
- windows 10 built: `reports/windows/plan.md`
- windows 11 built: `reports/windows/plan.md`
- windows 12 built: `reports/windows/plan.md`
- windows 13 built: `reports/windows/plan.md`
- windows 15 built: `reports/windows/plan.md`
- windows 18 built: `reports/windows/plan.md`
- windows 21 built: `reports/windows/plan.md`
- windows 22 built: `reports/windows/plan.md`
- windows 23 built: `reports/windows/plan.md`
- windows 25 built: `reports/windows/plan.md`
- windows 26 built: `reports/windows/plan.md`
- windows 27 built: `reports/windows/plan.md`
- windows 29 built: `reports/windows/plan.md`
- windows 30 built: `reports/windows/plan.md`
- windows 31 built: `reports/windows/plan.md`
- windows 33 built: `reports/windows/plan.md`
- windows 34 built: `reports/windows/plan.md`
- windows 35 built: `reports/windows/plan.md`
- windows 36 built: `reports/windows/plan.md`
- windows 37 built: `reports/windows/plan.md`
- windows 38 built: `reports/windows/plan.md`
- windows 39 built: `reports/windows/plan.md`
- windows 41 built: `reports/windows/plan.md`
- windows 43 built: `reports/windows/plan.md`
- windows 44 built: `reports/windows/plan.md`
- windows 45 built: `reports/windows/plan.md`
- windows 46 built: `reports/windows/plan.md`
- windows 47 built: `reports/windows/plan.md`
- windows 48 built: `reports/windows/plan.md`
- windows 50 built: `reports/windows/plan.md`
- windows 51 built: `reports/windows/plan.md`
- windows 52 built: `reports/windows/plan.md`
- windows 53 built: `reports/windows/plan.md`
- windows 54 built: `reports/windows/plan.md`
- windows 55 built: `reports/windows/plan.md`
- windows 56 built: `reports/windows/plan.md`
- windows 57 built: `reports/windows/plan.md`
- windows 58 built: `reports/windows/plan.md`
- windows 59 built: `reports/windows/plan.md`
- windows 60 built: `reports/windows/plan.md`
- windows 61 built: `reports/windows/plan.md`
- windows 62 built: `reports/windows/plan.md`
- windows 63 built: `reports/windows/plan.md`
- windows 64 built: `reports/windows/plan.md`
- windows 65 built: `reports/windows/plan.md`
- windows 66 built: `reports/windows/plan.md`
- windows 67 built: `reports/windows/plan.md`
- windows 68 built: `reports/windows/plan.md`
- windows 69 built: `reports/windows/plan.md`
- windows 70 built: `reports/windows/plan.md`
- windows 71 built: `reports/windows/plan.md`
- windows 72 built: `reports/windows/plan.md`
- windows 73 built: `reports/windows/plan.md`
- windows 74 built: `reports/windows/plan.md`
- windows 75 built: `reports/windows/plan.md`
- windows 76 built: `reports/windows/plan.md`
- windows 77 built: `reports/windows/plan.md`
- windows 78 built: `reports/windows/plan.md`
- windows 79 built: `reports/windows/plan.md`
- windows 80 built: `reports/windows/plan.md`
- windows 81 built: `reports/windows/plan.md`
- windows 82 built: `reports/windows/plan.md`
- windows 83 built: `reports/windows/plan.md`
- windows 84 built: `reports/windows/plan.md`
- windows 85 built: `reports/windows/plan.md`
- windows 88 built: `reports/windows/plan.md`
- windows 89 built: `reports/windows/plan.md`
- windows 91 built: `reports/windows/plan.md`
- windows 93 built: `reports/windows/plan.md`
- windows 94 built: `reports/windows/plan.md`
- windows 95 built: `reports/windows/plan.md`
- windows 96 built: `reports/windows/plan.md`
- windows 97 built: `reports/windows/plan.md`
- windows 98 built: `reports/windows/plan.md`
- windows 99 built: `reports/windows/plan.md`
- windows 100 built: `reports/windows/plan.md`
- windows 102 built: `reports/windows/plan.md`
- windows 103 built: `reports/windows/plan.md`
- windows 105 built: `reports/windows/plan.md`
- windows 106 built: `reports/windows/plan.md`
- windows 107 built: `reports/windows/plan.md`
- windows 108 built: `reports/windows/plan.md`
- windows 109 built: `reports/windows/plan.md`
- windows 110 built: `reports/windows/plan.md`
- windows 111 built: `reports/windows/plan.md`
- windows 112 built: `reports/windows/plan.md`
- windows 113 built: `reports/windows/plan.md`
- windows 114 built: `reports/windows/plan.md`
- windows 115 built: `reports/windows/plan.md`
- windows 119 built: `reports/windows/plan.md`
- windows 120 built: `reports/windows/plan.md`
- windows 121 built: `reports/windows/plan.md`
- windows 122 built: `reports/windows/plan.md`
- windows 123 built: `reports/windows/plan.md`
- windows 124 built: `reports/windows/plan.md`
- windows 125 built: `reports/windows/plan.md`
- windows 126 built: `reports/windows/plan.md`
- windows 128 built: `reports/windows/plan.md`
- windows 129 built: `reports/windows/plan.md`
- windows 130 built: `reports/windows/plan.md`
- windows 131 built: `reports/windows/plan.md`
- windows 132 built: `reports/windows/plan.md`
- windows 133 built: `reports/windows/plan.md`
- windows 134 built: `reports/windows/plan.md`
- windows 135 built: `reports/windows/plan.md`
- windows 136 built: `reports/windows/plan.md`
- windows 137 built: `reports/windows/plan.md`
- windows 138 built: `reports/windows/plan.md`
- windows 139 built: `reports/windows/plan.md`
- windows 140 built: `reports/windows/plan.md`
- windows 141 built: `reports/windows/plan.md`
- windows 142 built: `reports/windows/plan.md`
- windows 143 built: `reports/windows/plan.md`
- windows 144 built: `reports/windows/plan.md`
- windows 145 built: `reports/windows/plan.md`
- windows 146 built: `reports/windows/plan.md`
- windows 147 built: `reports/windows/plan.md`
- windows 148 built: `reports/windows/plan.md`
- windows 150 built: `reports/windows/plan.md`
- windows 151 built: `reports/windows/plan.md`
- windows 152 built: `reports/windows/plan.md`
- windows 153 built: `reports/windows/plan.md`
- windows 154 built: `reports/windows/plan.md`
- windows 155 built: `reports/windows/plan.md`
- windows 156 built: `reports/windows/plan.md`
- windows 158 built: `reports/windows/plan.md`
- windows 159 built: `reports/windows/plan.md`
- windows 161 built: `reports/windows/plan.md`
- windows 162 built: `reports/windows/plan.md`
- windows 163 built: `reports/windows/plan.md`
- windows 164 built: `reports/windows/plan.md`
- windows 165 built: `reports/windows/plan.md`
- windows 166 built: `reports/windows/plan.md`
- windows 167 built: `reports/windows/plan.md`
- windows 168 built: `reports/windows/plan.md`
- windows 169 built: `reports/windows/plan.md`
- windows 171 built: `reports/windows/plan.md`
- windows 179 built: `reports/windows/plan.md`
- windows 208 built: `reports/windows/plan.md`
- windows 209 built: `reports/windows/plan.md`
- windows 210 built: `reports/windows/plan.md`
- windows 211 built: `reports/windows/plan.md`
- windows 212 built: `reports/windows/plan.md`
- windows 213 built: `reports/windows/plan.md`
- windows 215 built: `reports/windows/plan.md`
- windows 216 built: `reports/windows/plan.md`
- windows 217 built: `reports/windows/plan.md`
- windows 218 built: `reports/windows/plan.md`
- windows 219 built: `reports/windows/plan.md`
- windows 220 built: `reports/windows/plan.md`
- windows 221 built: `reports/windows/plan.md`
- ios 15 linux: `ios/ui_shell/scripts/again.txt`
- ios 59 linux: `ios/ui_shell/scripts/again.txt`
- chrome 183 built: `checks/ext/chrome/run.py`
- chrome 183 linux: `checks/ext/chrome/run.py`
- chrome 186 built: `checks/ext/chrome/run.py`
- chrome 186 linux: `checks/ext/chrome/run.py`
- chrome 187 built: `checks/ext/chrome/run.py`
- chrome 187 linux: `checks/ext/chrome/run.py`
- chrome 188 built: `checks/ext/chrome/run.py`
- chrome 188 linux: `checks/ext/chrome/run.py`
- chrome 191 built: `checks/ext/chrome/run.py`
- chrome 191 linux: `checks/ext/chrome/run.py`
- chrome 185 built: `checks/ext/chrome/run.py`
- chrome 185 linux: `checks/ext/chrome/run.py`
- chrome 189 built: `checks/ext/chrome/run.py`
- chrome 189 linux: `checks/ext/chrome/run.py`
- chrome 190 built: `checks/ext/chrome/run.py`
- chrome 190 linux: `checks/ext/chrome/run.py`

## Mac app: every row

| # | Feature | built | linux | mac | looks | faster |
|---|---|---|---|---|---|---|
| 1 | "How Vulti works" sheet on the first start | yes [1] | yes [2] | part [3] | no [4] | no evidence |
| 2 | Choose how many devices the vault gets: one, two or three (three recommended) | yes [1] | yes [5] | yes [6] | no [4] | no evidence |
| 3 | Name the vault, typed twice, with a warning that the name can't be recovered | yes [1] | yes [5] | part [6] | no [4] | no evidence |
| 4 | Make a one-device vault: this Mac with a QR code (and passphrase) or a picture key, both checked before the vault is saved | yes [7] | yes [8] | yes [6] | no [4] | no evidence |
| 5 | Make a two-device vault with an emergency key | yes [1] | yes [9] | yes [10] | no evidence | no evidence |
| 6 | Make a three-device vault | yes [1] | yes [9] | yes [10] | no evidence | no evidence |
| 7 | See each step of joining, with the device names | yes [1] | yes [9] | no evidence | no evidence | no evidence |
| 8 | Join as a new device by scanning the code of the first | yes [11] | part [9] | part [12] | no evidence | no evidence |
| 9 | Cancel a setup or any other run half way | yes [1] | yes [9] | part [12] | no evidence | no evidence |
| 10 | "No vault on this device. Create one with that name?" (only on a Mac with no vault at all) | yes [1] | yes [13] | no evidence | no evidence | no evidence |
| 11 | Identity problem banner, "Make a new key" | part [14] | part [14] | no evidence | no evidence | no evidence |
| 12 | "Software key" mark when the Mac has no Secure Enclave key | yes [1] | part [15] | yes [12] | no evidence | no evidence |
| 13 | Unlock with another device: this Mac shows the code | yes [1] | yes [16] | yes [12] | no evidence | part [17] |
| 14 | Unlock with another device: this Mac scans the code | yes [11] | part [16] | part [12] | no evidence | no evidence |
| 15 | Unlock a one-device vault: scan its QR code and type the passphrase, or use its picture key | yes [11] | part [8] | yes [18] | no [4] | no evidence |
| 16 | Unlock by a co-signer (Apple Watch) near by | n/a: the released Mac app does not offer it |||||
| 17 | A code read from a picture or a dropped image instead of the camera | yes [11] | yes [19] | yes [20] | no evidence | no evidence |
| 18 | "Not a Vulti code" for any other code; a note for a passkey sign-in code | yes [1] | yes [11] | no evidence | no evidence | no evidence |
| 19 | The camera opens by itself when another device shows a code to scan | yes [1] | part [21] | part [22] | no evidence | no evidence |
| 20 | Allow the camera, or open its settings when it was refused | yes [11] | part [11] | part [23] | no evidence | no evidence |
| 21 | Show this vault's code again to link one more device while unlocked | yes [1] | yes [24] | no evidence | no evidence | no evidence |
| 22 | Lock button | yes [25] | yes [26] | part [27] | no evidence | part [17] |
| 23 | Locks after 15 idle minutes (10 more while a question waits, not during a run) | yes [1] | yes [28] | part [29] | no evidence | no evidence |
| 24 | Locks when the Mac sleeps, the screen locks or the account switches | yes [1] | part [28] | no evidence | no evidence | no evidence |
| 25 | Locks when the window closes, and quits unless the SSH agent is on | yes [1] | yes [28] | yes [29] | no evidence | no evidence |
| 26 | A second copy of the app brings the first to the front and quits | yes [1] | no evidence | yes [3] | no evidence | no evidence |
| 27 | Add device locks the open vault first, and the run goes on | yes [1] | yes [30] | part [31] | no evidence | no evidence |
| 28 | Get: type a site, app or file, one device check, see the login | yes [1] | part [14] | part [32] | no [4] | no evidence |
| 29 | Get finds nothing: "None found", Add, or "Try the full site" | yes [1] | part [14] | part [12] | no [4] | no evidence |
| 30 | Hold Get for half a second: searches what the decoy vault shows | yes [1] | yes [33] | no evidence | no evidence | no evidence |
| 31 | Reveal and copy from a found card | yes [1] | part [5] | no evidence | no [4] | no evidence |
| 32 | A copied secret leaves the clipboard after 60 s, and at quit | yes [1] | part [28] | no evidence | no evidence | no evidence |
| 33 | Get slows down after many misses or many hits | yes [1] | yes [34] | no evidence | no evidence | no evidence |
| 34 | Edit a login while locked | yes [1] | part [14] | no evidence | no evidence | no evidence |
| 35 | Get a card, an ID, a Wi-Fi network or a secret key | yes [1] | part [33] | part [12] | no [4] | no evidence |
| 36 | Show a Wi-Fi network's QR code from a found card | yes [1] | yes [33] | no evidence | no evidence | no evidence |
| 37 | A found file: "Unlock to open"; a file shared with me: Open, Save | yes [1] | part [14] | part [32] | no evidence | no evidence |
| 38 | See the one-time code of a found login, with its countdown | yes [1] | part [35] | no evidence | no evidence | no evidence |
| 39 | Add while locked, from +: login, note, card, file, ID, Wi-Fi, secret key | part [1] | part [36] | part [4] | no [4] | no evidence |
| 40 | Drop files on the locked home to save them | yes [1] | yes [37] | part [38] | no evidence | no evidence |
| 41 | Scan, Unlock and Add vault buttons; the version at the foot | yes [1] | part [5] | yes [3] | no [4] | no evidence |
| 42 | Several vaults on one Mac: each opened by its typed name, none of them listed | yes [1] | part [39] | no evidence | no evidence | no evidence |
| 43 | Leave a shared vault from the locked home | yes [1] | part [14] | no evidence | no evidence | no evidence |
| 44 | The list, in letter sections, with a letter grid from 40 rows | yes [1] | yes [5] | yes [17] | no [4] | part [17] |
| 45 | Search | yes [1] | yes [5] | yes [17] | no [4] | part [17] |
| 46 | Passwords or Files | yes [1] | part [40] | part [4] | no [4] | no evidence |
| 47 | Sort by name, newest, recently changed, label, user name, or retired | yes [1] | part [40] | part [12] | no [4] | no evidence |
| 48 | Show only one kind: passwords, files, 2FA, cards, IDs, Wi-Fi, notes, secrets | yes [1] | part [40] | part [17] | no [4] | part [17] |
| 49 | "2FA by kind" | yes [1] | yes [41] | no evidence | no evidence | no evidence |
| 50 | Recently used at the top | yes [1] | yes [15] | part [20] | no [4] | no evidence |
| 51 | Several accounts of one site under one row | yes [1] | yes [42] | yes [43] | no [43] | no evidence |
| 52 | Groups by label or user name that fold; Show more | yes [1] | yes [5] | part [4] | no [4] | no evidence |
| 53 | A row's menu: share, decoy, move | part [14] | yes [44] | no evidence | no evidence | no evidence |
| 54 | The pill: this vault, shared, decoy, and "with me" | yes [1] | yes [45] | part [4] | no [4] | no evidence |
| 55 | The + menu | yes [1] | part [5] | part [4] | no [4] | no evidence |
| 56 | "Preparing Get and AutoFill" and "Syncing with your other device" lines | yes [1] | part [41] | no evidence | no evidence | no evidence |
| 57 | How the devices are linked (local, direct or relay), at the foot | yes [1] | yes [24] | part [46] | no [4] | no evidence |
| 58 | Add a login | yes [1] | yes [5] | yes [47] | no [4] | part [48] |
| 59 | See a login | yes [49] | part [49] | yes [47] | no [4] | part [48] |
| 60 | Edit a login | yes [27] | yes [50] | yes [46] | no [4] | no evidence |
| 61 | Delete a login | yes [1] | part [8] | yes [32] | no [4] | no evidence |
| 62 | Retire a login, and restore it | part [51] | yes [52] | part [20] | no [4] | no evidence |
| 63 | Notes on a login | yes [1] | no evidence | yes [47] | no [4] | no evidence |
| 64 | Other addresses of the same login | yes [1] | part [53] | no evidence | no evidence | no evidence |
| 65 | Label, from the list or "Your own" | part [54] | part [40] | no [4] | no [4] | no evidence |
| 66 | Quick access on or off for one login | yes [1] | part [55] | no evidence | no evidence | no evidence |
| 67 | Password history | yes [1] | yes [52] | no evidence | no evidence | no evidence |
| 68 | When and where it was used | yes [1] | yes [56] | part [20] | no [4] | no evidence |
| 69 | Open the site | yes [1] | yes [5] | no evidence | no [4] | no evidence |
| 70 | Other two-factor way (text message, email, app, key) and where it goes | yes [1] | yes [57] | no evidence | no [4] | no evidence |
| 71 | Two devices changed one login: Update, Keep both or Discard | yes [1] | yes [58] | part [4] | no [4] | no evidence |
| 72 | Generate a password | yes [1] | yes [53] | yes [47] | no [4] | no evidence |
| 73 | Choose words (2 to 5), numbers and special characters | yes [1] | part [59] | no evidence | no evidence | no evidence |
| 74 | Strength of a password | yes [1] | part [59] | no evidence | no evidence | no evidence |
| 75 | See and copy a login's code, with its countdown | yes [1] | yes [52] | part [60] | no [4] | no [17] |
| 76 | Add a code with the camera or a picture of the QR | yes [1] | part [61] | no evidence | no evidence | no evidence |
| 77 | Add a code by typing the setup key | yes [1] | part [8] | yes [20] | no [4] | no evidence |
| 78 | Remove a code | yes [1] | yes [52] | no evidence | no evidence | no evidence |
| 79 | Keep the code split over two devices, or whole on one ("Code on one device") | yes [1] | part [35] | no evidence | no evidence | no evidence |
| 80 | Get a split code: the other device sends its half | yes [1] | yes [35] | no evidence | no evidence | no evidence |
| 81 | See the code or the card's CVV here instead ("Show code") | yes [1] | yes [35] | no evidence | no evidence | no evidence |
| 82 | Ask the vault's owner for a code (as a member) | part [62] | yes [63] | no evidence | no evidence | no evidence |
| 83 | Add a code from an otpauth link opened on the Mac | yes [1] | yes [64] | no evidence | no evidence | no evidence |
| 84 | Import codes: Google Authenticator by camera or picture | yes [1] | part [11] | part [4] | no [4] | no evidence |
| 85 | Import codes from an Aegis, 2FAS or otpauth file | yes [1] | yes [65] | no evidence | no evidence | no evidence |
| 86 | Create a passkey on a site | part [62] | part [66] | no evidence | no evidence | no evidence |
| 87 | Sign in with a passkey | part [62] | part [66] | no evidence | no evidence | no evidence |
| 88 | See that a login has a passkey, and remove it | yes [1] | yes [67] | part [4] | no [4] | no evidence |
| 89 | Add and edit a card, with its network | yes [1] | yes [67] | part [20] | no [4] | no evidence |
| 90 | Scan a card from a picture | yes [1] | part [61] | part [68] | no evidence | no evidence |
| 91 | Add an ID, with date pickers | yes [1] | yes [67] | part [4] | no [4] | no evidence |
| 92 | Scan an ID from a picture | yes [1] | part [61] | part [68] | no evidence | no evidence |
| 93 | Add a Wi-Fi network, by hand or from its code | yes [1] | yes [61] | part [20] | no [4] | no evidence |
| 94 | Show a Wi-Fi network's QR code | yes [1] | yes [67] | no evidence | no evidence | no evidence |
| 95 | Add a private key or an API key | yes [69] | yes [67] | part [4] | no [4] | no evidence |
| 96 | See, reveal and copy an item's fields | yes [1] | yes [67] | part [4] | no [4] | no evidence |
| 97 | Delete an item | yes [1] | yes [70] | no evidence | no evidence | no evidence |
| 98 | Up to four photos on an item | yes [1] | yes [70] | no evidence | no evidence | no evidence |
| 99 | Add a file | yes [1] | yes [71] | part [38] | no [4] | no evidence |
| 100 | A file over 16 MB is refused | yes [1] | yes [71] | no evidence | no evidence | no evidence |
| 101 | Preview, open in Quick Look, and export a file | yes [1] | part [71] | no evidence | no [4] | no evidence |
| 102 | A file not on this Mac yet says so and is fetched from another device | yes [1] | yes [71] | no evidence | no evidence | no evidence |
| 103 | Rename, edit or delete a file | yes [1] | yes [71] | part [4] | no [4] | no evidence |
| 104 | Drop files on the list, a folder, or the Dock icon; "Open With" | yes [1] | part [37] | part [38] | no evidence | no evidence |
| 105 | Add pictures from a file, Photos, or an iPhone's camera | yes [1] | part [72] | no evidence | no evidence | no evidence |
| 106 | Look through pictures: arrows, Left and Right, Esc | yes [1] | yes [72] | no evidence | no evidence | no evidence |
| 107 | New note, saved as you type; an empty one goes | yes [73] | yes [74] | part [20] | no [4] | no evidence |
| 108 | Format a note: headings, bold, italic, strike, checklist, bullets, numbers, quote, code, link, table | yes [73] | yes [74] | no evidence | no [4] | no evidence |
| 109 | Tick a box and open a link in a note | yes [73] | yes [74] | no evidence | no evidence | no evidence |
| 110 | Pictures inside a note | yes [73] | yes [74] | no evidence | no evidence | no evidence |
| 111 | A note's menu: move, show in decoy, shared, delete | yes [75] | part [76] | no evidence | no evidence | no evidence |
| 112 | Make, rename and delete a folder | yes [1] | yes [67] | part [4] | no [4] | no evidence |
| 113 | Go in and out of folders | yes [1] | yes [67] | part [4] | no [4] | no evidence |
| 114 | Move a file or folder, by menu or by dragging | yes [1] | part [44] | part [77] | no evidence | no evidence |
| 115 | Import passwords from a CSV file | yes [1] | yes [78] | no evidence | no evidence | no evidence |
| 116 | Import while locked: the file waits for the unlock | part [79] | yes [80] | no evidence | no evidence | no evidence |
| 117 | Move the CSV to the Trash afterwards | yes [1] | yes [78] | no evidence | no evidence | no evidence |
| 118 | Take logins from Apple Passwords' "Export to app" | part [79] | yes [80] | no evidence | no evidence | no evidence |
| 119 | Export everything as CSV | yes [1] | yes [78] | part [4] | no [4] | no evidence |
| 120 | Save an encrypted backup | yes [1] | yes [81] | part [4] | no [4] | no evidence |
| 121 | Restore from a backup into the open vault | yes [1] | yes [81] | no evidence | no evidence | no evidence |
| 122 | Automatic backup to a folder (one-device vault): change folder, include files, stop | yes [1] | part [78] | no evidence | no evidence | no evidence |
| 123 | "No backup yet" banner, with Back up and "Not now" | yes [1] | yes [78] | part [20] | no [4] | no evidence |
| 124 | Restore on a new device from a backup and the emergency key or another device | yes [1] | part [82] | no evidence | no evidence | no evidence |
| 125 | Choose the key's form: a picture, or a QR with a passphrase of 8 or more | yes [1] | yes [83] | part [6] | no [4] | no evidence |
| 126 | Hide the key in a gallery picture or one of your own | yes [1] | yes [84] | part [85] | no [4] | no evidence |
| 127 | Save the key image: file, drag out, or full screen | yes [86] | yes [87] | part [88] | no evidence | no evidence |
| 128 | Check that the saved key works | yes [1] | yes [89] | yes [6] | no [4] | no evidence |
| 129 | "Saved on my other device", and "not saved" banner until checked | yes [1] | yes [9] | yes [90] | no evidence | no evidence |
| 130 | A new key picture goes to the other device | yes [1] | yes [89] | yes [91] | no evidence | no evidence |
| 131 | Make a new code and key (one-device vault); the old key stops working | yes [1] | yes [83] | yes [22] | no evidence | no evidence |
| 132 | Keep the backup and key: the last pages of a one-device setup | yes [1] | part [84] | part [6] | no evidence | no evidence |
| 133 | Open the vault with the emergency key: scan, choose or drop, then the vault's name | yes [11] | yes [83] | part [20] | no [4] | no evidence |
| 134 | "Opened with your key": what to do next | yes [1] | part [92] | part [6] | no evidence | no evidence |
| 135 | Add a device after opening with the key | yes [1] | yes [93] | yes [31] | no evidence | no evidence |
| 136 | Replace a lost device with the emergency key | yes [1] | yes [93] | no evidence | no evidence | no evidence |
| 137 | In the decoy, making an emergency key looks the same, but the key is for show | yes [1] | yes [83] | no evidence | no evidence | no evidence |
| 138 | Show an entry in the decoy | yes [1] | yes [94] | no evidence | no [4] | no evidence |
| 139 | Use retired logins as decoys (on by default) | yes [1] | yes [94] | no evidence | no [4] | no evidence |
| 140 | Any other valid name opens the decoy vault; it looks like a real one | part [14] | part [94] | part [12] | no evidence | no evidence |
| 141 | What is done in the decoy goes in its own activity | yes [1] | part [95] | no evidence | no evidence | no evidence |
| 142 | Delete vault from the decoy deletes everything on this Mac | yes [1] | yes [39] | no evidence | no evidence | no evidence |
| 143 | Choose what is shared: everything, or by kind | yes [1] | yes [96] | part [4] | no [4] | no evidence |
| 144 | Share or stop sharing one entry | yes [1] | yes [96] | part [32] | no [4] | no evidence |
| 145 | Show a share code (QR, Copy code, Send code) | yes [1] | yes [97] | no evidence | no evidence | no evidence |
| 146 | "Share with ‹name›?" Share or Don't | yes [1] | yes [98] | no evidence | no evidence | no evidence |
| 147 | Progress of a share, files after | yes [1] | yes [97] | no evidence | no evidence | no evidence |
| 148 | Take shared logins by scanning someone's code | yes [1] | yes [98] | no evidence | no evidence | no evidence |
| 149 | Share with another account on this Mac; "Use" or "Not now" there | yes [1] | yes [99] | no evidence | no evidence | no evidence |
| 150 | What a member may see and change: one page per member | yes [1] | yes [96] | no evidence | no evidence | no evidence |
| 151 | Remove a member | yes [1] | yes [96] | no evidence | no evidence | no evidence |
| 152 | A member's edits and new logins come back to the owner | yes [1] | part [97] | no evidence | no evidence | no evidence |
| 153 | A member edits a shared note, or opens a shared file | yes [1] | part [14] | no evidence | no evidence | no evidence |
| 154 | The vault's devices, with last sync | yes [1] | yes [100] | no evidence | no evidence | no evidence |
| 155 | Add a third device, or replace one | yes [1] | yes [93] | part [10] | no evidence | no evidence |
| 156 | Join an existing vault as the new device | yes [11] | yes [93] | part [12] | no evidence | no evidence |
| 157 | "‹name› will refresh its key" question | yes [1] | yes [101] | no evidence | no evidence | no evidence |
| 158 | "SSH keys for two devices will stop working" question | yes [1] | yes [93] | no evidence | no evidence | no evidence |
| 159 | Rename the vault | yes [1] | yes [102] | yes [10] | no [4] | no evidence |
| 160 | "Hasn't synced in a month. Still have it?" | yes [1] | part [100] | no evidence | no evidence | no evidence |
| 161 | Where the key is stored | yes [1] | part [100] | no evidence | no evidence | no evidence |
| 162 | Delete the vault from this Mac, by typing DELETE | yes [1] | yes [39] | yes [12] | no [4] | no evidence |
| 163 | Devices sync by themselves when both are open on the same network | yes [1] | part [103] | yes [12] | no evidence | no evidence |
| 164 | Locked devices sync too: Get finds what the other just saved | yes [1] | yes [103] | part [104] | no evidence | no evidence |
| 165 | Sync away from home, over tailcat or iroh | part [1] | part [105] | part [22] | no evidence | no evidence |
| 166 | After an unlock the link stays open and carries each change | yes [1] | yes [92] | yes [12] | no evidence | no evidence |
| 167 | Files follow the sync, with progress | yes [1] | part [103] | no evidence | no evidence | no evidence |
| 168 | A device left behind by a key change is told so | yes [1] | no evidence | no evidence | no evidence | no evidence |
| 169 | Inbox: what arrived, what waits, and the connections with their last try | yes [1] | yes [106] | part [104] | no evidence | no evidence |
| 170 | Remind me about unsynced passwords (daily at 10:00, once a save is 12 hours old) | yes [1] | yes [106] | no evidence | no evidence | no evidence |
| 171 | "Saved. Joins the vault at next unlock." and the row that waits | yes [1] | part [14] | no evidence | no evidence | no evidence |
| 172 | See the vault's co-signers in Settings | yes [1] | yes [107] | no evidence | no evidence | no evidence |
| 173 | Remove a co-signer (it needs a new emergency key) | yes [1] | yes [83] | no evidence | no evidence | no evidence |
| 174 | Add a co-signer (Apple Watch) | n/a: the released Mac app does not offer it |||||
| 175 | Turn the SSH agent on; the line for ~/.ssh/config, with Copy | yes [1] | yes [108] | part [3] | no [4] | no evidence |
| 176 | Menu bar item while the agent is on; opens at login | yes [1] | part [108] | part [3] | no evidence | no evidence |
| 177 | Make an SSH key on this Mac (Secure Enclave, Touch ID) | yes [69] | part [108] | no evidence | no [4] | no evidence |
| 178 | Make an SSH key that two devices sign with | yes [69] | yes [108] | no evidence | no [4] | no evidence |
| 179 | Paste an existing SSH key; copy the public key | yes [69] | part [108] | part [4] | no [4] | no evidence |
| 180 | Sign in to a server with a key on this Mac | yes [1] | part [109] | part [3] | no evidence | no evidence |
| 181 | Sign with two devices: "Sign once", "Allow for 15 minutes", Decline | yes [1] | yes [108] | no evidence | no evidence | no evidence |
| 182 | Steps to add the extension, per browser | yes [1] | yes [110] | part [32] | no [4] | no evidence |
| 183 | Fill a login from the popup or with Shift-Command-L | yes [1] | part [111] | no evidence | no evidence | no evidence |
| 184 | Search and copy in the popup | yes [1] | part [111] | no evidence | no evidence | no evidence |
| 185 | Add or edit a login in the popup | yes [1] | part [111] | no evidence | no evidence | no evidence |
| 186 | "Save?" after signing in with a new password | yes [1] | part [66] | no evidence | no evidence | no evidence |
| 187 | Generate a password in the page | yes [1] | part [111] | no evidence | no evidence | no evidence |
| 188 | Fill a card (vault unlocked) | yes [1] | part [111] | no evidence | no evidence | no evidence |
| 189 | Fill a one-time code; ask the other device or the owner for it | yes [1] | part [112] | no evidence | no evidence | no evidence |
| 190 | Save a 2FA code from the page's QR or setup key | yes [1] | part [113] | no evidence | no evidence | no evidence |
| 191 | Fill on another address adds it to the login | yes [1] | part [111] | no evidence | no evidence | no evidence |
| 192 | Safari extension: the same popup | part [114] | no evidence | part [27] | no evidence | no evidence |
| 193 | Only Vulti's own signed helpers may talk to the app | yes [1] | part [109] | part [27] | no evidence | no evidence |
| 194 | Turn Vulti on for Safari and apps | yes [1] | part [110] | no evidence | no evidence | no evidence |
| 195 | Fill a password in Safari or an app | yes [1] | part [66] | no evidence | no evidence | no evidence |
| 196 | A warning when the site is only similar; search for another | yes [1] | part [66] | no evidence | no evidence | no evidence |
| 197 | Fill a one-time code (macOS 15 or newer), waiting for the other device | yes [1] | part [115] | no evidence | no evidence | no evidence |
| 198 | Connect Claude Code, Codex or another agent by the bundled helper | yes [116] | yes [117] | no evidence | no evidence | no evidence |
| 199 | Allow an agent: which logins, for how long | yes [1] | yes [118] | no evidence | no evidence | no evidence |
| 200 | Banner while an agent has access; End | yes [1] | yes [118] | no evidence | no evidence | no evidence |
| 201 | An agent changes a password: start, fill, commit or abort | yes [1] | yes [118] | no evidence | no evidence | no evidence |
| 202 | An agent checks that a login still works | yes [1] | part [118] | no evidence | no evidence | no evidence |
| 203 | An agent sorts logins: label, site, user name, second factor, note, retire | yes [1] | part [118] | no evidence | no evidence | no evidence |
| 204 | An agent moves a secret out of notes, converts an entry, adds a secret | yes [1] | part [118] | no evidence | no evidence | no evidence |
| 205 | An agent lists and settles pending saves | yes [1] | part [119] | no evidence | no evidence | no evidence |
| 206 | A bot asks for logins: allow for a day, week, month or year, or decline | yes [1] | yes [120] | no evidence | no evidence | no evidence |
| 207 | Each bot's logins: ask first or always available; end access | yes [1] | yes [120] | no evidence | no evidence | no evidence |
| 208 | Reused, weak and to-change passwords, with counts | yes [1] | yes [67] | yes [20] | no [4] | no evidence |
| 209 | Not used in six months, with Retire | yes [1] | part [121] | no evidence | no evidence | no evidence |
| 210 | Change password on the site | yes [1] | yes [71] | no evidence | no evidence | no evidence |
| 211 | Check passwords against known breaches | yes [1] | part [122] | no evidence | no evidence | no evidence |
| 212 | Last 100 events of this vault | yes [123] | yes [124] | part [20] | no [4] | no evidence |
| 213 | Settings page | yes [1] | part [110] | yes [32] | no [4] | no evidence |
| 214 | On trial: "Use iroh as well as tailcat", with counts of each | no [79] | no evidence | no evidence | no evidence | no evidence |
| 215 | Help topics, and (?) buttons that go after "Got it" | part [14] | yes [2] | part [4] | no [4] | no evidence |
| 216 | Vulti Help window (Command-?) | yes [1] | yes [110] | no evidence | no evidence | no evidence |
| 217 | Docs, Privacy, Terms and Version | yes [1] | yes [110] | no evidence | no [4] | no evidence |
| 218 | Error message in one alert | yes [1] | yes [2] | no evidence | no evidence | no evidence |
| 219 | Eleven languages, light and dark | yes [75] | part [110] | part [125] | no [4] | no evidence |
| 220 | Window at least 460 by 600; no "New" menu item | yes [1] | part [110] | yes [29] | no evidence | no evidence |
| 221 | Keys: Return for the main button, Esc for Cancel, note shortcuts | yes [1] | part [126] | part [127] | no evidence | no evidence |

Sources: [1] `reports/ui/screens-plan.md` 262b0d49; [2] `blood/ui_app/tests/d_help_tests.blood` 262b0d49; [3] `reports/handoff/mac/ui/screens-mac-2.md` 262b0d49; [4] `reports/handoff/mac/ui/parity-mac.md` 812cfe94; [5] `blood/ui_app/tests/screens_tests.blood` 262b0d49; [6] `reports/handoff/mac/ui/screens-mac-3/walk-create.txt` 262b0d49; [7] `blood/ui_app/tests/camera_tests.blood` f6e53e71; [8] `blood/ui_app/walk.sh` 262b0d49; [9] `blood/ui_app/tests/setup_screens_tests.blood` 262b0d49; [10] `reports/handoff/mac/road-mac-3.md` 262b0d49; [11] `blood/ui_app/tests/camera_tests.blood` 262b0d49; [12] `reports/handoff/mac/road-mac.md` 262b0d49; [13] `blood/ui_app/tests/no_vault_tests.blood` 262b0d49; [14] `reports/review-2026-12-30/ui-app.md` d1963867; [15] `blood/ui_app/tests/list_keys_tests.blood` 262b0d49; [16] `blood/ui_app/pair.sh` 262b0d49; [17] `reports/handoff/mac/baseline-mac.md` 262b0d49; [18] `reports/handoff/mac/road-mac-2/key/one-prr/nk2-blood.log` 262b0d49; [19] `blood/ui_app/tests/late_tests.blood` 262b0d49; [20] `reports/handoff/mac/ui/screens-mac-3/walk-items.txt` 262b0d49; [21] `blood/ui_app/tests/scan_asks_tests.blood` 262b0d49; [22] `reports/handoff/mac/road-mac-2.md` 262b0d49; [23] `reports/handoff/mac/QUEUE.md` 262b0d49; [24] `blood/ui_app/tests/link_code_tests.blood` 262b0d49; [25] `blood/ui_app/saves.blood` 8e4ba34f; [26] `blood/ui_app/tests/full_disk_tests.blood` 8e4ba34f; [27] `reports/handoff/mac/ui/system-mac-12.md` 96535024; [28] `blood/ui_app/tests/jobs_tests.blood` 262b0d49; [29] `reports/handoff/mac/ui/screens-mac.md` 262b0d49; [30] `blood/ui_app/tests/checks_tests.blood` 262b0d49; [31] `reports/handoff/mac/road-mac/logs/blood-first-add-A-blood.log` 262b0d49; [32] `reports/handoff/mac/ui/screens-mac-3.md` 262b0d49; [33] `blood/ui_app/tests/get_held_tests.blood` 262b0d49; [34] `blood/ui_app/tests/throttle_tests.blood` 262b0d49; [35] `blood/ui_app/tests/pieces_tests.blood` 262b0d49; [36] `blood/ui_app/tests/locked_tests.blood` 262b0d49; [37] `blood/ui_app/tests/d_drops_tests.blood` 262b0d49; [38] `reports/handoff/mac/ui/system-mac-8.md` 262b0d49; [39] `blood/ui_app/tests/core_tests.blood` 262b0d49; [40] `blood/list_model/list_model_tests.blood` 262b0d49; [41] `blood/ui_app/tests/ways_tests.blood` 262b0d49; [42] `blood/ui_app/tests/site_page_tests.blood` 4862725c; [43] `reports/handoff/mac/ui/system-mac-11.md` 4095472e; [44] `blood/ui_app/tests/d_rowmenu_tests.blood` 262b0d49; [45] `blood/ui_app/tests/pills_tests.blood` 262b0d49; [46] `reports/handoff/mac/road-mac/logs/blood-first-unlock-A-blood.log` 262b0d49; [47] `reports/handoff/mac/ui/screens-mac-3/walk-login.txt` 262b0d49; [48] `reports/handoff/mac/baseline-mac-2.md` 54d987dc; [49] `reports/walks/README.md` fab79102; [50] `blood/ui_app/tests/full_disk_tests.blood` d6dfbcfe; [51] `blood/ui_app/screens/list.blood` 262b0d49; [52] `blood/ui_app/tests/items_tests.blood` 5cc38fe8; [53] `blood/ui_app/tests/whole_tests.blood` 262b0d49; [54] `blood/ui_app/screens/menus.blood` fcccac0e; [55] `blood/ui_app/tests/quick_sites_tests.blood` 262b0d49; [56] `blood/ui_app/tests/uses_tests.blood` 262b0d49; [57] `blood/ui_app/tests/factor_tests.blood` 262b0d49; [58] `blood/ui_app/tests/held_tests.blood` 262b0d49; [59] `blood/genpass/genpass_tests.blood` 262b0d49; [60] `reports/handoff/mac/ui/render-mac-5.md` 262b0d49; [61] `blood/ui_app/tests/scan_tests.blood` 262b0d49; [62] `reports/ui/screens-b.md` c0194985; [63] `blood/ui_app/tests/asks_tests.blood` 262b0d49; [64] `blood/ui_app/tests/add_code_tests.blood` 262b0d49; [65] `blood/ui_app/tests/import_codes_tests.blood` 262b0d49; [66] `blood/ui_app/tests/d_fill_tests.blood` 262b0d49; [67] `blood/ui_app/tests/items_tests.blood` 262b0d49; [68] `reports/handoff/mac/ui/shell-mac-3.md` 262b0d49; [69] `reports/ui/screens-plan.md` 9585768a; [70] `blood/ui_app/tests/photos_tests.blood` 262b0d49; [71] `blood/ui_app/tests/files_tests.blood` 262b0d49; [72] `blood/ui_app/tests/pictures_tests.blood` 262b0d49; [73] `reports/ui/screens-plan.md` c0194985; [74] `reports/ui/screens-d.md` c0194985; [75] `reports/ui/screens-plan.md` ae4e32ef; [76] `blood/ui_app/tests/d_note_tests.blood` 262b0d49; [77] `reports/handoff/mac/ui/system-mac-10.md` cefa77b4; [78] `blood/ui_app/tests/backup_tests.blood` 262b0d49; [79] `reports/ui/screens-plan.md` b4cca77a; [80] `blood/ui_app/tests/exchange_tests.blood` b4cca77a; [81] `blood/ui_app/tests/keep_tests.blood` 262b0d49; [82] `blood/ui_app/tests/restore_tests.blood` 262b0d49; [83] `blood/ui_app/tests/d_export_tests.blood` 262b0d49; [84] `blood/ui_app/tests/images_tests.blood` 262b0d49; [85] `reports/handoff/mac/ui/system-mac-9.md` 9ea6db30; [86] `reports/ui/screens-plan.md` 101b3163; [87] `blood/ui_app/tests/key_drag_tests.blood` 101b3163; [88] `reports/handoff/mac/QUEUE.md` 89cfa48a; [89] `blood/ui_app/tests/key_pictures_tests.blood` 262b0d49; [90] `reports/handoff/mac/road-mac-2/pair/keepA.txt` 262b0d49; [91] `reports/handoff/mac/road-mac-4.md` 54d987dc; [92] `blood/ui_app/tests/two_tests.blood` 262b0d49; [93] `blood/ui_app/tests/adding_tests.blood` 262b0d49; [94] `blood/ui_app/tests/decoy_tests.blood` 262b0d49; [95] `blood/ui_app/tests/activity_tests.blood` 262b0d49; [96] `blood/ui_app/tests/share_tests.blood` 262b0d49; [97] `blood/ui_app/tests/share_host_tests.blood` 262b0d49; [98] `blood/ui_app/tests/joined_tests.blood` 262b0d49; [99] `blood/ui_app/tests/d_accounts_tests.blood` 262b0d49; [100] `blood/ui_app/tests/devices_tests.blood` 262b0d49; [101] `blood/ui_app/tests/refresh_tests.blood` 262b0d49; [102] `blood/ui_app/tests/renaming_tests.blood` 262b0d49; [103] `blood/ui_app/tests/auto_tests.blood` 262b0d49; [104] `reports/handoff/mac/road-mac/logs/swift-first-sync-B-blood.log` 262b0d49; [105] `checks/net/road/app.sh` 262b0d49; [106] `blood/ui_app/tests/inbox_screens_tests.blood` 262b0d49; [107] `blood/ui_app/tests/d_cosign_tests.blood` 262b0d49; [108] `blood/ui_app/tests/d_ssh_tests.blood` 262b0d49; [109] `blood/ui_app/helpers-check.py` 262b0d49; [110] `blood/ui_app/tests/d_settings_tests.blood` 262b0d49; [111] `blood/ui_app/tests/d_work_tests.blood` 262b0d49; [112] `blood/ui_app/tests/d_ways_tests.blood` 262b0d49; [113] `blood/ui_app/tests/core_tests.blood` 82185b04; [114] `reports/ext/report.md` 8820301d; [115] `mac/ui-shell/extensions/fill/fill_test.c` 262b0d49; [116] `reports/ui/screens-d.md` a8b46671; [117] `blood/ui_app/tests/d_setup_tests.blood` a8b46671; [118] `blood/ui_app/tests/d_agent_tests.blood` 262b0d49; [119] `blood/helpers/agent/desk_tests.blood` 262b0d49; [120] `blood/ui_app/tests/d_bots_tests.blood` 262b0d49; [121] `blood/ui_app/tests/reach_tests.blood` 1447ea7a; [122] `blood/ui_app/tests/d_breach_tests.blood` 262b0d49; [123] `reports/ui/screens-plan.md` 1447ea7a; [124] `blood/actlog/activity_tests.blood` 262b0d49; [125] `reports/handoff/mac/i18n-mac.md` cefa77b4; [126] `blood/ui_app/tests/return_tests.blood` 262b0d49; [127] `reports/handoff/mac/ui/a11y-mac-4.md` 262b0d49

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
| 15 | Unlock a one-device vault: scan its QR code and type the passphrase, or use its picture key | part [3] | no evidence | no evidence | no evidence | no evidence |
| 16 | Unlock by a co-signer (Apple Watch) near by | no evidence | no evidence | no evidence | no evidence | no evidence |
| 17 | A code read from a picture or a dropped image instead of the camera | part [3] | no evidence | no evidence | no evidence | no evidence |
| 18 | "Not a Vulti code" for any other code; a note for a passkey sign-in code | part [3] | no evidence | no evidence | no evidence | no evidence |
| 19 | The camera opens by itself when another device shows a code to scan | part [3] | no evidence | no evidence | no evidence | no evidence |
| 20 | Allow the camera, or open its settings when it was refused | part [3] | part [6] | no evidence | no evidence | no evidence |
| 21 | Show this vault's code again to link one more device while unlocked | part [3] | no evidence | no evidence | no evidence | no evidence |
| 22 | Lock button | part [3] | no evidence | no evidence | no evidence | no evidence |
| 23 | Locks after 15 idle minutes (10 more while a question waits, not during a run) | part [3] | part [2] | no evidence | no evidence | no evidence |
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
| 53 | A row's menu: share, decoy, move | part [3] | part [8] | no evidence | no evidence | no evidence |
| 54 | The pill: this vault, shared, decoy, and "with me" | part [3] | no evidence | no evidence | no evidence | no evidence |
| 55 | The + menu | part [3] | no evidence | no evidence | no evidence | no evidence |
| 56 | "Preparing Get and AutoFill" and "Syncing with your other device" lines | part [3] | no evidence | no evidence | no evidence | no evidence |
| 57 | How the devices are linked (local, direct or relay), at the foot | part [3] | no evidence | no evidence | no evidence | no evidence |
| 58 | Add a login | yes [3] | yes [4] | no evidence | no evidence | no evidence |
| 59 | See a login | yes [3] | no evidence | no evidence | no evidence | no evidence |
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
| 90 | Scan a card from a picture | part [3] | part [9] | no evidence | no evidence | no evidence |
| 91 | Add an ID, with date pickers | part [3] | no evidence | no evidence | no evidence | no evidence |
| 92 | Scan an ID from a picture | part [3] | part [9] | no evidence | no evidence | no evidence |
| 93 | Add a Wi-Fi network, by hand or from its code | part [3] | no evidence | no evidence | no evidence | no evidence |
| 94 | Show a Wi-Fi network's QR code | part [3] | no evidence | no evidence | no evidence | no evidence |
| 95 | Add a private key or an API key | part [3] | no evidence | no evidence | no evidence | no evidence |
| 96 | See, reveal and copy an item's fields | part [3] | no evidence | no evidence | no evidence | no evidence |
| 97 | Delete an item | part [3] | no evidence | no evidence | no evidence | no evidence |
| 98 | Up to four photos on an item | part [3] | no evidence | no evidence | no evidence | no evidence |
| 99 | Add a file | part [3] | part [10] | no evidence | no evidence | no evidence |
| 100 | A file over 16 MB is refused | part [3] | no evidence | no evidence | no evidence | no evidence |
| 101 | Preview, open in Quick Look, and export a file | part [3] | no evidence | no evidence | no evidence | no evidence |
| 102 | A file not on this Mac yet says so and is fetched from another device | part [3] | no evidence | no evidence | no evidence | no evidence |
| 103 | Rename, edit or delete a file | part [3] | no evidence | no evidence | no evidence | no evidence |
| 104 | Drop files on the list, a folder, or the Dock icon; "Open With" | part [3] | no evidence | no evidence | no evidence | no evidence |
| 105 | Add pictures from a file, Photos, or an iPhone's camera | part [3] | part [11] | no evidence | no evidence | no evidence |
| 106 | Look through pictures: arrows, Left and Right, Esc | part [3] | part [12] | no evidence | no evidence | no evidence |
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
| 122 | Automatic backup to a folder (one-device vault): change folder, include files, stop | part [3] | part [13] | no evidence | no evidence | no evidence |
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
| 162 | Delete the vault from this Mac, by typing DELETE | part [14] | no evidence | no evidence | no evidence | no evidence |
| 163 | Devices sync by themselves when both are open on the same network | part [3] | no evidence | no evidence | no evidence | no evidence |
| 164 | Locked devices sync too: Get finds what the other just saved | part [3] | no evidence | no evidence | no evidence | no evidence |
| 165 | Sync away from home, over tailcat or iroh | part [3] | no evidence | no evidence | no evidence | no evidence |
| 166 | After an unlock the link stays open and carries each change | part [3] | no evidence | no evidence | no evidence | no evidence |
| 167 | Files follow the sync, with progress | part [3] | no evidence | no evidence | no evidence | no evidence |
| 168 | A device left behind by a key change is told so | part [3] | no evidence | no evidence | no evidence | no evidence |
| 169 | Inbox: what arrived, what waits, and the connections with their last try | part [3] | no evidence | no evidence | no evidence | no evidence |
| 170 | Remind me about unsynced passwords (daily at 10:00, once a save is 12 hours old) | part [3] | part [15] | no evidence | no evidence | no evidence |
| 171 | "Saved. Joins the vault at next unlock." and the row that waits | part [3] | no evidence | no evidence | no evidence | no evidence |
| 172 | See the vault's co-signers in Settings | part [3] | no evidence | no evidence | no evidence | no evidence |
| 173 | Remove a co-signer (it needs a new emergency key) | part [3] | no evidence | no evidence | no evidence | no evidence |
| 174 | Add a co-signer (Apple Watch) | no evidence | no evidence | no evidence | no evidence | no evidence |
| 178 | Make an SSH key that two devices sign with | part [3] | no evidence | no evidence | no evidence | no evidence |
| 179 | Paste an existing SSH key; copy the public key | part [3] | no evidence | no evidence | no evidence | no evidence |
| 181 | Sign with two devices: "Sign once", "Allow for 15 minutes", Decline | part [3] | no evidence | no evidence | no evidence | no evidence |
| 194 | Turn Vulti on for Safari and apps | part [16] | no evidence | no evidence | no evidence | no evidence |
| 206 | A bot asks for logins: allow for a day, week, month or year, or decline | part [3] | no evidence | no evidence | no evidence | no evidence |
| 207 | Each bot's logins: ask first or always available; end access | part [3] | no evidence | no evidence | no evidence | no evidence |
| 208 | Reused, weak and to-change passwords, with counts | part [3] | no evidence | no evidence | no evidence | no evidence |
| 209 | Not used in six months, with Retire | part [3] | no evidence | no evidence | no evidence | no evidence |
| 210 | Change password on the site | part [3] | no evidence | no evidence | no evidence | no evidence |
| 211 | Check passwords against known breaches | part [3] | no evidence | no evidence | no evidence | no evidence |
| 212 | Last 100 events of this vault | part [3] | no evidence | no evidence | no evidence | no evidence |
| 213 | Settings page | part [3] | no evidence | no evidence | no evidence | no evidence |
| 214 | On trial: "Use iroh as well as tailcat", with counts of each | no [17] | no evidence | no evidence | no evidence | no evidence |
| 215 | Help topics, and (?) buttons that go after "Got it" | part [3] | part [18] | no evidence | no evidence | no evidence |
| 216 | Vulti Help window (Command-?) | part [3] | no evidence | no evidence | no evidence | no evidence |
| 217 | Docs, Privacy, Terms and Version | part [3] | no evidence | no evidence | no evidence | no evidence |
| 218 | Error message in one alert | part [3] | no evidence | no evidence | no evidence | no evidence |
| 219 | Eleven languages, light and dark | part [3] | part [19] | no evidence | no evidence | no evidence |
| IOS-1 | Share sheet "Vulti" action on a web address: Get the login and copy it, without opening the app | part [20] | part [21] | no evidence | no evidence | no evidence |
| IOS-2 | Share sheet "Vulti" action: New login for the shared page, saved while locked | part [20] | part [21] | no evidence | no evidence | no evidence |
| IOS-3 | Set up a one-device vault that an Apple Watch opens when near, with its code as fallback | no evidence | no evidence | no evidence | no evidence | no evidence |
| IOS-4 | After that setup, make a spare picture key in case the phone is lost | no evidence | no evidence | no evidence | no evidence | no evidence |
| IOS-5 | Scan a card or ID with a live camera frame; the photo is kept with the item | part [9] | part [9] | no evidence | no evidence | no evidence |
| IOS-6 | Join a saved Wi-Fi network from its detail or found card | no evidence | no evidence | no evidence | no evidence | no evidence |
| IOS-7 | A Vulti code read by the Camera app (vulti.org/c link) opens in Vulti | no evidence | no evidence | no evidence | no evidence | no evidence |
| IOS-8 | A passkey sign-in code scanned in Vulti is handed on to the system, or explained | no evidence | no evidence | no evidence | no evidence | no evidence |
| IOS-9 | Get a login's one-time code from the Apple Watch near by | no evidence | no evidence | no evidence | no evidence | no evidence |
| IOS-10 | Take Photo from the + menu, straight into the vault | part [22] | no evidence | no evidence | no evidence | no evidence |
| IOS-11 | Pinch to zoom a photo in the gallery | part [23] | part [23] | no evidence | no evidence | no evidence |
| IOS-12 | A plain cover hides the app's content in the app switcher | part [24] | no evidence | no evidence | no evidence | no evidence |
| IOS-13 | The screen stays awake while codes, pairing or key work are on it | part [25] | part [26] | no evidence | no evidence | no evidence |
| IOS-14 | Haptic feedback on taps, success and errors | part [27] | no evidence | no evidence | no evidence | no evidence |

Sources: [1] `reports/handoff/ios/first-screen-1.md` 790e8f4b; [2] `ios/ui_shell/entry_tests.blood` 4cdc84f2; [3] `reports/handoff/ios/sim-1.md` 851f2431; [4] `ios/ui_shell/scripts/first.txt` 4cdc84f2; [5] `ios/ui_shell/scripts/first.txt` 75a87709; [6] `ios/ui_shell/check/scan_worker_tests.blood` 47e0c0bb; [7] `reports/handoff/ios/stage-2.md` 86724012; [8] `ios/ui_shell/check/hold_router_tests.blood` 91aa116f; [9] `ios/ui_shell/check/item_still_tests.blood` ca8a3578; [10] `ios/ui_shell/check/document_tests.blood` 6cdcc63f; [11] `ios/ui_shell/check/photos_tests.blood` 2088a974; [12] `ios/ui_shell/check/photo_key_tests.blood` 7ab202d9; [13] `ios/ui_shell/check/backup_tests.blood` 1aa26de4; [14] `reports/review-2026-12-30/secure.md` 4d36532d; [15] `ios/ui_shell/check/reminders.sh` 3b72c467; [16] `ios/ext/AutoFill.m` c10c1433; [17] `reports/review-2026-12-30/net.md` 6a1aaa6f; [18] `blood/ui_app/tests/os_names.blood` 248fcada; [19] `ios/ui_shell/check/theme.sh` a2b3453c; [20] `ios/ext/sheet.blood` c10c1433; [21] `ios/ext/check/sheet_test.c` c10c1433; [22] `ios/ui_shell/photos_ios.blood` 30e7e337; [23] `ios/ui_shell/check/pinch_router_tests.blood` 5dce7a94; [24] `ios/ui_shell/main.m` 86724012; [25] `ios/ui_shell/idle.blood` 8e9ed4d2; [26] `ios/ui_shell/idle_tests.blood` 8e9ed4d2; [27] `ios/ui_shell/links.blood` cf0bfdba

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
| 23 | Locks after 15 idle minutes (10 more while a question waits, not during a run) | part [3] | part [6] | no evidence | no evidence | no evidence |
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
| 37 | A found file: "Unlock to open"; a file shared with me: Open, Save | part [7] | part [7] | no evidence | no evidence | no evidence |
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
| 53 | A row's menu: share, decoy, move | part [2] | part [8] | no evidence | no evidence | no evidence |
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
| 76 | Add a code with the camera or a picture of the QR | part [9] | part [5] | no evidence | no evidence | no evidence |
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
| 90 | Scan a card from a picture | part [10] | part [10] | no evidence | no evidence | no evidence |
| 91 | Add an ID, with date pickers | part [2] | no evidence | no evidence | no evidence | no evidence |
| 92 | Scan an ID from a picture | part [11] | part [5] | no evidence | no evidence | no evidence |
| 93 | Add a Wi-Fi network, by hand or from its code | part [9] | part [5] | no evidence | no evidence | no evidence |
| 94 | Show a Wi-Fi network's QR code | part [2] | no evidence | no evidence | no evidence | no evidence |
| 95 | Add a private key or an API key | part [2] | no evidence | no evidence | no evidence | no evidence |
| 96 | See, reveal and copy an item's fields | part [4] | no evidence | no evidence | no evidence | no evidence |
| 97 | Delete an item | part [2] | no evidence | no evidence | no evidence | no evidence |
| 98 | Up to four photos on an item | part [2] | no evidence | no evidence | no evidence | no evidence |
| 99 | Add a file | part [4] | no evidence | no evidence | no evidence | no evidence |
| 100 | A file over 16 MB is refused | part [2] | no evidence | no evidence | no evidence | no evidence |
| 101 | Preview, open in Quick Look, and export a file | part [4] | part [12] | no evidence | no evidence | no evidence |
| 102 | A file not on this Mac yet says so and is fetched from another device | part [2] | no evidence | no evidence | no evidence | no evidence |
| 103 | Rename, edit or delete a file | part [2] | no evidence | no evidence | no evidence | no evidence |
| 104 | Drop files on the list, a folder, or the Dock icon; "Open With" | part [2] | no evidence | no evidence | no evidence | no evidence |
| 105 | Add pictures from a file, Photos, or an iPhone's camera | part [4] | part [13] | no evidence | no evidence | no evidence |
| 106 | Look through pictures: arrows, Left and Right, Esc | part [14] | no evidence | no evidence | no evidence | no evidence |
| 107 | New note, saved as you type; an empty one goes | part [2] | no evidence | no evidence | no evidence | no evidence |
| 108 | Format a note: headings, bold, italic, strike, checklist, bullets, numbers, quote, code, link, table | part [2] | no evidence | no evidence | no evidence | no evidence |
| 109 | Tick a box and open a link in a note | part [2] | no evidence | no evidence | no evidence | no evidence |
| 110 | Pictures inside a note | part [2] | no evidence | no evidence | no evidence | no evidence |
| 111 | A note's menu: move, show in decoy, shared, delete | part [2] | no evidence | no evidence | no evidence | no evidence |
| 112 | Make, rename and delete a folder | part [2] | no evidence | no evidence | no evidence | no evidence |
| 113 | Go in and out of folders | part [2] | no evidence | no evidence | no evidence | no evidence |
| 114 | Move a file or folder, by menu or by dragging | part [2] | part [15] | no evidence | no evidence | no evidence |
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
| 170 | Remind me about unsynced passwords (daily at 10:00, once a save is 12 hours old) | part [4] | part [16] | no evidence | no evidence | no evidence |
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
| 214 | On trial: "Use iroh as well as tailcat", with counts of each | no [17] | no evidence | no evidence | no evidence | no evidence |
| 215 | Help topics, and (?) buttons that go after "Got it" | part [2] | part [18] | no evidence | no evidence | no evidence |
| 216 | Vulti Help window (Command-?) | no evidence | no evidence | no evidence | no evidence | no evidence |
| 217 | Docs, Privacy, Terms and Version | part [2] | no evidence | no evidence | no evidence | no evidence |
| 218 | Error message in one alert | part [2] | no evidence | no evidence | no evidence | no evidence |
| 219 | Eleven languages, light and dark | part [3] | part [19] | no evidence | no evidence | no evidence |
| AND-1 | Share a web address to Vulti: Get the login and copy it, without opening the app | yes [2] | yes [20] | no evidence | no evidence | no evidence |
| AND-2 | Share a web address to Vulti: New login for that page | yes [2] | yes [20] | no evidence | no evidence | no evidence |
| AND-3 | Set up a one-device vault that a Wear OS watch opens when near, with its code as fallback | no [4] | no evidence | no evidence | no evidence | no evidence |
| AND-4 | After that setup, make a spare picture key in case the phone is lost | no evidence | no evidence | no evidence | no evidence | no evidence |
| AND-5 | Scan a card or ID with a live camera frame; the photo is kept with the item | part [10] | part [10] | no evidence | no evidence | no evidence |
| AND-6 | Join a saved Wi-Fi network from its detail or found card | no evidence | no evidence | no evidence | no evidence | no evidence |
| AND-7 | A Vulti code read by the Camera app (vulti.org/c link) opens in Vulti | yes [2] | no evidence | no evidence | no evidence | no evidence |
| AND-8 | Get a login's one-time code from the watch near by | no [4] | no evidence | no evidence | no evidence | no evidence |
| AND-9 | Take Photo from the + menu with an in-app camera, straight into the vault | part [21] | part [21] | no evidence | no evidence | no evidence |
| AND-10 | Pinch to zoom a photo in the gallery | part [14] | part [14] | no evidence | no evidence | no evidence |
| AND-11 | Secret screens are blocked from screenshots and the recents preview | yes [22] | no evidence | no evidence | no evidence | no evidence |
| AND-12 | The screen stays awake while codes, pairing or key work are on it | part [23] | part [24] | no evidence | no evidence | no evidence |
| AND-13 | Haptic feedback on taps, success, questions and errors | part [25] | no evidence | no evidence | no evidence | no evidence |
| AND-14 | The system Back gesture steps back through screens, results and searches | part [26] | part [26] | no evidence | no evidence | no evidence |

Sources: [1] `reports/android/ui-plan.md` 0b953198; [2] `reports/android/ui-plan.md` 972980d4; [3] `reports/android/ui-plan.md` df21b5e4; [4] `reports/android/ui-plan.md` 4bc37d6f; [5] `blood/pkg_zxing/zxing_tests.blood` 18addc26; [6] `android/ui_shell/tests/idle_tests.blood` f9bb7e39; [7] `android/ui_shell/tests/file_actions_tests.blood` 66fc261b; [8] `android/ui_shell/tests/row_focus_tests.blood` 076cb900; [9] `reports/packages/zxing.md` 18addc26; [10] `android/ui_shell/tests/item_camera_tests.blood` 659258bd; [11] `android/ui_shell/tests/licence_tests.blood` 5e0f1a58; [12] `android/ui_shell/tests/preview_tests.blood` eb6ec9a6; [13] `android/ui_shell/tests/replies_tests.blood` ccfc43c5; [14] `android/ui_shell/tests/preview_tests.blood` f8b5c267; [15] `android/ui_shell/tests/row_focus_tests.blood` 8f93c43b; [16] `reports/android/ui-plan.md` 95e2074c; [17] `reports/decisions.md` 262b0d49; [18] `blood/ui_app/tests/os_names.blood` 248fcada; [19] `android/ui_shell/tests/locales.sh` a17ddce7; [20] `android/ui_shell/tests/sheet_tests.blood` 972980d4; [21] `android/ui_shell/tests/photo_tests.blood` bd0c680b; [22] `android/ui_shell/java/com/vulti/blood/Main.java` f95285b2; [23] `android/ui_shell/java/com/vulti/blood/Main.java` 4bc37d6f; [24] `reports/android/linux-sdk.md` 2247d1df; [25] `android/ui_shell/java/com/vulti/blood/Phone.java` 1baedfce; [26] `reports/android/linux-sdk.md` 329075d3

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

Sources: [1] `ios/ext/sheet.blood` c10c1433; [2] `ios/ext/check/sheet_test.c` c10c1433; [3] `blood/ui_app/tests/d_fill_tests.blood` 262b0d49; [4] `ios/ext/AutoFill.m` c10c1433; [5] `reports/android/ui-plan.md` 972980d4; [6] `android/ui_shell/tests/sheet_tests.blood` 972980d4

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
| 183 | Fill a login from the popup or with Shift-Command-L | no evidence | no evidence | no evidence | no evidence | no evidence |
| 184 | Search and copy in the popup | part [1] | part [1] | no evidence | no evidence | no evidence |
| 185 | Add or edit a login in the popup | no evidence | no evidence | no evidence | no evidence | no evidence |
| 186 | "Save?" after signing in with a new password | no evidence | no evidence | no evidence | no evidence | no evidence |
| 187 | Generate a password in the page | no evidence | no evidence | no evidence | no evidence | no evidence |
| 188 | Fill a card (vault unlocked) | no evidence | no evidence | no evidence | no evidence | no evidence |
| 189 | Fill a one-time code; ask the other device or the owner for it | no evidence | no evidence | no evidence | no evidence | no evidence |
| 190 | Save a 2FA code from the page's QR or setup key | no evidence | no evidence | no evidence | no evidence | no evidence |
| 191 | Fill on another address adds it to the login | no evidence | no evidence | no evidence | no evidence | no evidence |
| 201 | An agent changes a password: start, fill, commit or abort | part [1] | part [2] | no evidence | no evidence | no evidence |
| 202 | An agent checks that a login still works | no evidence | part [2] | no evidence | no evidence | no evidence |
| 219 | Eleven languages, light and dark | no evidence | no evidence | no evidence | no evidence | no evidence |
| CHR-1 | A Get that fills the first step goes on to fill the password and code pages as they appear | no evidence | no evidence | no evidence | no evidence | no evidence |
| CHR-2 | After a Get fills a sign-in form, the form is sent when nothing is left for the user | no evidence | no evidence | no evidence | no evidence | no evidence |
| CHR-3 | Popup "Fill" fills the page again with the login held, without a new approval | no evidence | no evidence | no evidence | no evidence | no evidence |
| CHR-4 | Popup reopens on the login last filled in the tab, with its own Get | no evidence | no evidence | no evidence | no evidence | no evidence |
| CHR-5 | A "+" badge on the toolbar button while a captured login waits to be saved | no evidence | no evidence | no evidence | no evidence | no evidence |
| CHR-6 | Fill the current and new password into a change-password form after Edit or Generate | no evidence | no evidence | no evidence | no evidence | no evidence |
| CHR-7 | Fill a card into a payment provider's frame inside a shop page, naming the provider | no evidence | no evidence | no evidence | no evidence | no evidence |

Sources: [1] `blood/ui_app/tests/d_browser_tests.blood` 262b0d49; [2] `checks/ext/chrome/blood_app.mjs` a7746fc5

## Wasm app: every row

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
| 214 | On trial: "Use iroh as well as tailcat", with counts of each | no [2] | no evidence | no evidence | no evidence | no evidence |
| 215 | Help topics, and (?) buttons that go after "Got it" | part [3] | yes [1] | no evidence | no evidence | no evidence |
| 216 | Vulti Help window (Command-?) | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 217 | Docs, Privacy, Terms and Version | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 218 | Error message in one alert | yes [1] | no evidence | no evidence | no evidence | no evidence |
| 219 | Eleven languages, light and dark | yes [1] | yes [1] | no evidence | no evidence | no evidence |
| 220 | Window at least 460 by 600; no "New" menu item | no [1] | no evidence | no evidence | no evidence | no evidence |
| 221 | Keys: Return for the main button, Esc for Cancel, note shortcuts | yes [1] | yes [1] | no evidence | no evidence | no evidence |

Sources: [1] `reports/web/demo.md` dc780b5b; [2] `reports/review-2026-12-30/net.md` 6a1aaa6f; [3] `reports/review-2026-12-30/ui-app.md` d1963867

## Linux desktop: every row

| # | Feature | built | linux | mac | looks | faster |
|---|---|---|---|---|---|---|
| 1 | "How Vulti works" sheet on the first start | yes [1] | part [2] | yes [1] | no evidence | no evidence |
| 2 | Choose how many devices the vault gets: one, two or three (three recommended) | part [1] | part [2] | part [1] | no evidence | no evidence |
| 3 | Name the vault, typed twice, with a warning that the name can't be recovered | yes [1] | part [3] | yes [1] | no evidence | no evidence |
| 4 | Make a one-device vault: this Mac with a QR code (and passphrase) or a picture key, both checked before the vault is saved | yes [1] | yes [3] | yes [1] | no evidence | no evidence |
| 5 | Make a two-device vault with an emergency key | part [4] | part [5] | no evidence | no evidence | no evidence |
| 6 | Make a three-device vault | part [4] | part [5] | no evidence | no evidence | no evidence |
| 7 | See each step of joining, with the device names | part [4] | part [5] | no evidence | no evidence | no evidence |
| 8 | Join as a new device by scanning the code of the first | part [4] | part [5] | no evidence | no evidence | no evidence |
| 9 | Cancel a setup or any other run half way | part [4] | part [5] | no evidence | no evidence | no evidence |
| 10 | "No vault on this device. Create one with that name?" (only on a Mac with no vault at all) | part [4] | part [6] | no evidence | no evidence | no evidence |
| 11 | Identity problem banner, "Make a new key" | part [7] | part [8] | no evidence | no evidence | no evidence |
| 12 | "Software key" mark when the Mac has no Secure Enclave key | part [1] | part [9] | part [1] | no evidence | no evidence |
| 13 | Unlock with another device: this Mac shows the code | part [4] | part [10] | no evidence | no evidence | no evidence |
| 14 | Unlock with another device: this Mac scans the code | part [4] | part [10] | no evidence | no evidence | no evidence |
| 15 | Unlock a one-device vault: scan its QR code and type the passphrase, or use its picture key | part [1] | part [3] | part [1] | no evidence | no evidence |
| 17 | A code read from a picture or a dropped image instead of the camera | part [1] | part [3] | part [1] | no evidence | no evidence |
| 18 | "Not a Vulti code" for any other code; a note for a passkey sign-in code | part [4] | part [11] | no evidence | no evidence | no evidence |
| 19 | The camera opens by itself when another device shows a code to scan | part [4] | part [12] | no evidence | no evidence | no evidence |
| 20 | Allow the camera, or open its settings when it was refused | no evidence | no evidence | no evidence | no evidence | no evidence |
| 21 | Show this vault's code again to link one more device while unlocked | part [4] | part [13] | no evidence | no evidence | no evidence |
| 22 | Lock button | yes [3] | yes [3] | yes [3] | no evidence | no evidence |
| 23 | Locks after 15 idle minutes (10 more while a question waits, not during a run) | part [4] | part [14] | no evidence | no evidence | no evidence |
| 24 | Locks when the Mac sleeps, the screen locks or the account switches | part [15] | part [3] | part [1] | no evidence | no evidence |
| 25 | Locks when the window closes, and quits unless the SSH agent is on | part [1] | part [3] | part [1] | no evidence | no evidence |
| 26 | A second copy of the app brings the first to the front and quits | yes [1] | yes [16] | yes [1] | no evidence | no evidence |
| 27 | Add device locks the open vault first, and the run goes on | part [4] | part [17] | no evidence | no evidence | no evidence |
| 28 | Get: type a site, app or file, one device check, see the login | part [18] | yes [3] | yes [1] | no evidence | no evidence |
| 29 | Get finds nothing: "None found", Add, or "Try the full site" | part [4] | part [19] | no evidence | no evidence | no evidence |
| 30 | Hold Get for half a second: searches what the decoy vault shows | part [4] | part [20] | no evidence | no evidence | no evidence |
| 31 | Reveal and copy from a found card | yes [1] | part [3] | part [1] | no evidence | no evidence |
| 32 | A copied secret leaves the clipboard after 60 s, and at quit | part [21] | yes [3] | yes [1] | no evidence | no evidence |
| 33 | Get slows down after many misses or many hits | part [4] | part [22] | no evidence | no evidence | no evidence |
| 34 | Edit a login while locked | part [4] | part [19] | no evidence | no evidence | no evidence |
| 35 | Get a card, an ID, a Wi-Fi network or a secret key | part [4] | part [20] | no evidence | no evidence | no evidence |
| 36 | Show a Wi-Fi network's QR code from a found card | part [4] | part [20] | no evidence | no evidence | no evidence |
| 37 | A found file: "Unlock to open"; a file shared with me: Open, Save | part [4] | part [23] | no evidence | no evidence | no evidence |
| 38 | See the one-time code of a found login, with its countdown | part [4] | part [24] | no evidence | no evidence | no evidence |
| 39 | Add while locked, from +: login, note, card, file, ID, Wi-Fi, secret key | part [4] | part [19] | no evidence | no evidence | no evidence |
| 40 | Drop files on the locked home to save them | part [4] | part [25] | no evidence | no evidence | no evidence |
| 41 | Scan, Unlock and Add vault buttons; the version at the foot | part [4] | part [26] | no evidence | no evidence | no evidence |
| 43 | Leave a shared vault from the locked home | part [4] | part [23] | no evidence | no evidence | no evidence |
| 44 | The list, in letter sections, with a letter grid from 40 rows | part [4] | part [26] | no evidence | no evidence | no evidence |
| 45 | Search | part [4] | part [26] | no evidence | no evidence | no evidence |
| 46 | Passwords or Files | part [4] | part [27] | no evidence | no evidence | no evidence |
| 47 | Sort by name, newest, recently changed, label, user name, or retired | part [4] | part [27] | no evidence | no evidence | no evidence |
| 48 | Show only one kind: passwords, files, 2FA, cards, IDs, Wi-Fi, notes, secrets | part [4] | part [27] | no evidence | no evidence | no evidence |
| 50 | Recently used at the top | part [4] | part [9] | no evidence | no evidence | no evidence |
| 51 | Several accounts of one site under one row | part [4] | part [28] | no evidence | no evidence | no evidence |
| 52 | Groups by label or user name that fold; Show more | part [4] | part [26] | no evidence | no evidence | no evidence |
| 53 | A row's menu: share, decoy, move | part [7] | part [29] | no evidence | no evidence | no evidence |
| 54 | The pill: this vault, shared, decoy, and "with me" | part [4] | part [30] | no evidence | no evidence | no evidence |
| 55 | The + menu | part [4] | part [26] | no evidence | no evidence | no evidence |
| 56 | "Preparing Get and AutoFill" and "Syncing with your other device" lines | part [4] | part [31] | no evidence | no evidence | no evidence |
| 57 | How the devices are linked (local, direct or relay), at the foot | part [4] | part [13] | no evidence | no evidence | no evidence |
| 58 | Add a login | yes [3] | yes [3] | yes [3] | no evidence | no evidence |
| 59 | See a login | part [1] | part [32] | part [1] | no evidence | no evidence |
| 60 | Edit a login | yes [3] | yes [3] | yes [3] | no evidence | no evidence |
| 61 | Delete a login | part [4] | part [33] | no evidence | no evidence | no evidence |
| 62 | Retire a login, and restore it | part [4] | part [34] | no evidence | no evidence | no evidence |
| 63 | Notes on a login | part [4] | no evidence | no evidence | no evidence | no evidence |
| 64 | Other addresses of the same login | part [4] | part [35] | no evidence | no evidence | no evidence |
| 65 | Label, from the list or "Your own" | part [4] | part [27] | no evidence | no evidence | no evidence |
| 66 | Quick access on or off for one login | part [4] | part [36] | no evidence | no evidence | no evidence |
| 67 | Password history | part [4] | part [34] | no evidence | no evidence | no evidence |
| 68 | When and where it was used | part [4] | part [37] | no evidence | no evidence | no evidence |
| 69 | Open the site | yes [3] | yes [3] | yes [1] | no evidence | no evidence |
| 70 | Other two-factor way (text message, email, app, key) and where it goes | part [4] | part [38] | no evidence | no evidence | no evidence |
| 71 | Two devices changed one login: Update, Keep both or Discard | part [4] | part [39] | no evidence | no evidence | no evidence |
| 72 | Generate a password | part [4] | part [35] | no evidence | no evidence | no evidence |
| 73 | Choose words (2 to 5), numbers and special characters | part [4] | part [40] | no evidence | no evidence | no evidence |
| 74 | Strength of a password | part [4] | part [40] | no evidence | no evidence | no evidence |
| 75 | See and copy a login's code, with its countdown | part [4] | part [34] | no evidence | no evidence | no evidence |
| 76 | Add a code with the camera or a picture of the QR | part [4] | part [41] | no evidence | no evidence | no evidence |
| 77 | Add a code by typing the setup key | part [4] | part [33] | no evidence | no evidence | no evidence |
| 78 | Remove a code | part [4] | part [34] | no evidence | no evidence | no evidence |
| 79 | Keep the code split over two devices, or whole on one ("Code on one device") | part [4] | part [24] | no evidence | no evidence | no evidence |
| 80 | Get a split code: the other device sends its half | part [4] | part [24] | no evidence | no evidence | no evidence |
| 81 | See the code or the card's CVV here instead ("Show code") | part [4] | part [24] | no evidence | no evidence | no evidence |
| 82 | Ask the vault's owner for a code (as a member) | part [4] | part [42] | no evidence | no evidence | no evidence |
| 83 | Add a code from an otpauth link opened on the Mac | part [1] | part [16] | part [1] | no evidence | no evidence |
| 84 | Import codes: Google Authenticator by camera or picture | part [4] | part [11] | no evidence | no evidence | no evidence |
| 85 | Import codes from an Aegis, 2FAS or otpauth file | part [4] | part [43] | no evidence | no evidence | no evidence |
| 88 | See that a login has a passkey, and remove it | part [4] | part [44] | no evidence | no evidence | no evidence |
| 89 | Add and edit a card, with its network | part [4] | part [44] | no evidence | no evidence | no evidence |
| 91 | Add an ID, with date pickers | part [4] | part [44] | no evidence | no evidence | no evidence |
| 92 | Scan an ID from a picture | part [45] | part [41] | no evidence | no evidence | no evidence |
| 93 | Add a Wi-Fi network, by hand or from its code | part [4] | part [41] | no evidence | no evidence | no evidence |
| 94 | Show a Wi-Fi network's QR code | part [4] | part [44] | no evidence | no evidence | no evidence |
| 95 | Add a private key or an API key | part [4] | part [44] | no evidence | no evidence | no evidence |
| 96 | See, reveal and copy an item's fields | part [4] | part [44] | no evidence | no evidence | no evidence |
| 97 | Delete an item | part [4] | part [46] | no evidence | no evidence | no evidence |
| 98 | Up to four photos on an item | part [4] | part [46] | no evidence | no evidence | no evidence |
| 99 | Add a file | part [4] | part [47] | no evidence | no evidence | no evidence |
| 100 | A file over 16 MB is refused | part [4] | part [47] | no evidence | no evidence | no evidence |
| 101 | Preview, open in Quick Look, and export a file | part [45] | part [47] | no evidence | no evidence | no evidence |
| 102 | A file not on this Mac yet says so and is fetched from another device | part [4] | part [47] | no evidence | no evidence | no evidence |
| 103 | Rename, edit or delete a file | part [4] | part [47] | no evidence | no evidence | no evidence |
| 104 | Drop files on the list, a folder, or the Dock icon; "Open With" | part [4] | part [48] | no evidence | no evidence | no evidence |
| 105 | Add pictures from a file, Photos, or an iPhone's camera | part [4] | part [49] | no evidence | no evidence | no evidence |
| 106 | Look through pictures: arrows, Left and Right, Esc | part [4] | part [49] | no evidence | no evidence | no evidence |
| 107 | New note, saved as you type; an empty one goes | part [4] | part [50] | no evidence | no evidence | no evidence |
| 108 | Format a note: headings, bold, italic, strike, checklist, bullets, numbers, quote, code, link, table | part [4] | part [50] | no evidence | no evidence | no evidence |
| 109 | Tick a box and open a link in a note | part [4] | part [50] | no evidence | no evidence | no evidence |
| 110 | Pictures inside a note | part [4] | part [50] | no evidence | no evidence | no evidence |
| 111 | A note's menu: move, show in decoy, shared, delete | part [4] | part [50] | no evidence | no evidence | no evidence |
| 112 | Make, rename and delete a folder | part [4] | part [44] | no evidence | no evidence | no evidence |
| 113 | Go in and out of folders | part [4] | part [44] | no evidence | no evidence | no evidence |
| 114 | Move a file or folder, by menu or by dragging | part [4] | part [29] | no evidence | no evidence | no evidence |
| 115 | Import passwords from a CSV file | part [4] | part [51] | no evidence | no evidence | no evidence |
| 117 | Move the CSV to the Trash afterwards | part [52] | part [51] | no evidence | no evidence | no evidence |
| 119 | Export everything as CSV | part [4] | part [51] | no evidence | no evidence | no evidence |
| 120 | Save an encrypted backup | part [4] | part [53] | no evidence | no evidence | no evidence |
| 121 | Restore from a backup into the open vault | part [4] | part [53] | no evidence | no evidence | no evidence |
| 122 | Automatic backup to a folder (one-device vault): change folder, include files, stop | part [4] | part [51] | no evidence | no evidence | no evidence |
| 123 | "No backup yet" banner, with Back up and "Not now" | part [4] | part [51] | no evidence | no evidence | no evidence |
| 124 | Restore on a new device from a backup and the emergency key or another device | part [4] | part [54] | no evidence | no evidence | no evidence |
| 125 | Choose the key's form: a picture, or a QR with a passphrase of 8 or more | part [1] | part [3] | part [1] | no evidence | no evidence |
| 126 | Hide the key in a gallery picture or one of your own | part [1] | part [3] | part [1] | no evidence | no evidence |
| 127 | Save the key image: file, drag out, or full screen | part [1] | part [3] | part [1] | no evidence | no evidence |
| 128 | Check that the saved key works | part [4] | part [55] | no evidence | no evidence | no evidence |
| 129 | "Saved on my other device", and "not saved" banner until checked | part [4] | part [5] | no evidence | no evidence | no evidence |
| 130 | A new key picture goes to the other device | part [4] | part [55] | no evidence | no evidence | no evidence |
| 131 | Make a new code and key (one-device vault); the old key stops working | part [4] | part [56] | no evidence | no evidence | no evidence |
| 132 | Keep the backup and key: the last pages of a one-device setup | part [4] | part [57] | no evidence | no evidence | no evidence |
| 133 | Open the vault with the emergency key: scan, choose or drop, then the vault's name | part [4] | part [56] | no evidence | no evidence | no evidence |
| 134 | "Opened with your key": what to do next | part [4] | part [58] | no evidence | no evidence | no evidence |
| 135 | Add a device after opening with the key | part [4] | part [59] | no evidence | no evidence | no evidence |
| 136 | Replace a lost device with the emergency key | part [4] | part [59] | no evidence | no evidence | no evidence |
| 137 | In the decoy, making an emergency key looks the same, but the key is for show | part [4] | part [56] | no evidence | no evidence | no evidence |
| 138 | Show an entry in the decoy | part [4] | part [60] | no evidence | no evidence | no evidence |
| 139 | Use retired logins as decoys (on by default) | part [4] | part [60] | no evidence | no evidence | no evidence |
| 140 | Any other valid name opens the decoy vault; it looks like a real one | part [7] | yes [3] | yes [1] | no evidence | no evidence |
| 141 | What is done in the decoy goes in its own activity | part [4] | part [61] | no evidence | no evidence | no evidence |
| 142 | Delete vault from the decoy deletes everything on this Mac | part [4] | part [62] | no evidence | no evidence | no evidence |
| 143 | Choose what is shared: everything, or by kind | part [4] | part [63] | no evidence | no evidence | no evidence |
| 144 | Share or stop sharing one entry | part [4] | part [63] | no evidence | no evidence | no evidence |
| 145 | Show a share code (QR, Copy code, Send code) | part [4] | part [64] | no evidence | no evidence | no evidence |
| 146 | "Share with ‹name›?" Share or Don't | part [4] | part [65] | no evidence | no evidence | no evidence |
| 147 | Progress of a share, files after | part [4] | part [64] | no evidence | no evidence | no evidence |
| 148 | Take shared logins by scanning someone's code | part [4] | part [65] | no evidence | no evidence | no evidence |
| 149 | Share with another account on this Mac; "Use" or "Not now" there | no [45] | no evidence | no evidence | no evidence | no evidence |
| 150 | What a member may see and change: one page per member | part [4] | part [63] | no evidence | no evidence | no evidence |
| 151 | Remove a member | part [4] | part [63] | no evidence | no evidence | no evidence |
| 152 | A member's edits and new logins come back to the owner | part [4] | part [64] | no evidence | no evidence | no evidence |
| 153 | A member edits a shared note, or opens a shared file | part [4] | part [23] | no evidence | no evidence | no evidence |
| 154 | The vault's devices, with last sync | part [4] | part [66] | no evidence | no evidence | no evidence |
| 155 | Add a third device, or replace one | part [4] | part [59] | no evidence | no evidence | no evidence |
| 156 | Join an existing vault as the new device | part [4] | part [59] | no evidence | no evidence | no evidence |
| 158 | "SSH keys for two devices will stop working" question | part [4] | part [59] | no evidence | no evidence | no evidence |
| 159 | Rename the vault | part [4] | part [67] | no evidence | no evidence | no evidence |
| 161 | Where the key is stored | part [4] | part [66] | no evidence | no evidence | no evidence |
| 162 | Delete the vault from this Mac, by typing DELETE | part [4] | part [62] | no evidence | no evidence | no evidence |
| 163 | Devices sync by themselves when both are open on the same network | part [4] | part [68] | no evidence | no evidence | no evidence |
| 164 | Locked devices sync too: Get finds what the other just saved | part [4] | part [68] | no evidence | no evidence | no evidence |
| 165 | Sync away from home, over tailcat or iroh | part [4] | part [69] | no evidence | no evidence | no evidence |
| 166 | After an unlock the link stays open and carries each change | part [4] | part [58] | no evidence | no evidence | no evidence |
| 167 | Files follow the sync, with progress | part [4] | part [68] | no evidence | no evidence | no evidence |
| 168 | A device left behind by a key change is told so | part [4] | no evidence | no evidence | no evidence | no evidence |
| 169 | Inbox: what arrived, what waits, and the connections with their last try | part [4] | part [70] | no evidence | no evidence | no evidence |
| 170 | Remind me about unsynced passwords (daily at 10:00, once a save is 12 hours old) | part [1] | part [71] | part [1] | no evidence | no evidence |
| 171 | "Saved. Joins the vault at next unlock." and the row that waits | part [4] | part [19] | no evidence | no evidence | no evidence |
| 179 | Paste an existing SSH key; copy the public key | part [4] | part [72] | no evidence | no evidence | no evidence |
| 182 | Steps to add the extension, per browser | part [4] | part [73] | no evidence | no evidence | no evidence |
| 183 | Fill a login from the popup or with Shift-Command-L | part [4] | no evidence | no evidence | no evidence | no evidence |
| 184 | Search and copy in the popup | part [4] | no evidence | no evidence | no evidence | no evidence |
| 185 | Add or edit a login in the popup | part [4] | no evidence | no evidence | no evidence | no evidence |
| 186 | "Save?" after signing in with a new password | part [4] | no evidence | no evidence | no evidence | no evidence |
| 187 | Generate a password in the page | part [4] | no evidence | no evidence | no evidence | no evidence |
| 188 | Fill a card (vault unlocked) | part [4] | no evidence | no evidence | no evidence | no evidence |
| 189 | Fill a one-time code; ask the other device or the owner for it | part [4] | no evidence | no evidence | no evidence | no evidence |
| 190 | Save a 2FA code from the page's QR or setup key | part [4] | no evidence | no evidence | no evidence | no evidence |
| 191 | Fill on another address adds it to the login | part [4] | no evidence | no evidence | no evidence | no evidence |
| 193 | Only Vulti's own signed helpers may talk to the app | yes [4] | part [74] | part [4] | no evidence | no evidence |
| 198 | Connect Claude Code, Codex or another agent by the bundled helper | part [4] | no evidence | no evidence | no evidence | no evidence |
| 199 | Allow an agent: which logins, for how long | part [4] | part [75] | no evidence | no evidence | no evidence |
| 200 | Banner while an agent has access; End | part [4] | part [75] | no evidence | no evidence | no evidence |
| 201 | An agent changes a password: start, fill, commit or abort | part [4] | part [75] | no evidence | no evidence | no evidence |
| 202 | An agent checks that a login still works | part [4] | part [75] | no evidence | no evidence | no evidence |
| 203 | An agent sorts logins: label, site, user name, second factor, note, retire | part [4] | part [75] | no evidence | no evidence | no evidence |
| 204 | An agent moves a secret out of notes, converts an entry, adds a secret | part [4] | part [75] | no evidence | no evidence | no evidence |
| 205 | An agent lists and settles pending saves | part [4] | no evidence | no evidence | no evidence | no evidence |
| 206 | A bot asks for logins: allow for a day, week, month or year, or decline | part [4] | part [76] | no evidence | no evidence | no evidence |
| 207 | Each bot's logins: ask first or always available; end access | part [4] | part [76] | no evidence | no evidence | no evidence |
| 208 | Reused, weak and to-change passwords, with counts | part [4] | part [44] | no evidence | no evidence | no evidence |
| 209 | Not used in six months, with Retire | part [4] | no evidence | no evidence | no evidence | no evidence |
| 210 | Change password on the site | part [4] | part [47] | no evidence | no evidence | no evidence |
| 211 | Check passwords against known breaches | no [4] | part [77] | no evidence | no evidence | no evidence |
| 212 | Last 100 events of this vault | part [4] | part [44] | no evidence | no evidence | no evidence |
| 213 | Settings page | part [4] | part [73] | no evidence | no evidence | no evidence |
| 214 | On trial: "Use iroh as well as tailcat", with counts of each | no [78] | no evidence | no evidence | no evidence | no evidence |
| 215 | Help topics, and (?) buttons that go after "Got it" | part [7] | part [79] | no evidence | no evidence | no evidence |
| 216 | Vulti Help window (Command-?) | part [4] | part [73] | no evidence | no evidence | no evidence |
| 217 | Docs, Privacy, Terms and Version | part [4] | part [73] | no evidence | no evidence | no evidence |
| 218 | Error message in one alert | part [4] | part [80] | no evidence | no evidence | no evidence |
| 219 | Eleven languages, light and dark | part [4] | part [73] | no evidence | no evidence | no evidence |
| 220 | Window at least 460 by 600; no "New" menu item | part [4] | part [73] | no evidence | no evidence | no evidence |
| 221 | Keys: Return for the main button, Esc for Cancel, note shortcuts | part [4] | part [81] | no evidence | no evidence | no evidence |
| LIN-1 | Join on a Wi-Fi item: adds the network and connects (NetworkManager) | no evidence | no evidence | no evidence | no evidence | no evidence |
| LIN-2 | Take Photo: the computer camera takes a picture for Files | no evidence | no evidence | no evidence | no evidence | no evidence |
| LIN-3 | Scan can read a code picture pasted from the clipboard | no evidence | no evidence | no evidence | no evidence | no evidence |
| LIN-4 | Menu bar (File, Vault, Help) with Ctrl+N, Ctrl+F, Ctrl+L and Ctrl+, shortcuts | no evidence | no evidence | no evidence | no evidence | no evidence |
| LIN-5 | vulti-agent: a windowless sharing member with its own MCP tools, for an AI agent on a server | no evidence | no evidence | no evidence | no evidence | no evidence |
| LIN-6 | Browser extension also registered for Flatpak Chromium browsers | no evidence | no evidence | no evidence | no evidence | no evidence |

Sources: [1] `reports/linux/rows.tsv` 69c74339; [2] `checks/linux/vault.py` ea7cb909; [3] `checks/linux/vault.py` 093bff60; [4] `reports/linux/plan.md` ffa1acf8; [5] `blood/ui_app/tests/setup_screens_tests.blood` 262b0d49; [6] `blood/ui_app/tests/no_vault_tests.blood` 262b0d49; [7] `reports/review-2026-12-30/ui-app.md` d1963867; [8] `blood/ui_app/tests/own_keys_tests.blood` 262b0d49; [9] `blood/ui_app/tests/list_keys_tests.blood` 262b0d49; [10] `blood/ui_app/pair.sh` 262b0d49; [11] `blood/ui_app/tests/camera_tests.blood` 262b0d49; [12] `blood/ui_app/tests/scan_asks_tests.blood` 262b0d49; [13] `blood/ui_app/tests/link_code_tests.blood` 262b0d49; [14] `blood/ui_app/tests/jobs_tests.blood` 262b0d49; [15] `linux/ui_shell/on_linux/watched.blood` da90feb3; [16] `checks/linux/once.py` 093bff60; [17] `blood/ui_app/tests/checks_tests.blood` 262b0d49; [18] `linux/ui_shell/on_linux/keys_linux.blood` da90feb3; [19] `blood/ui_app/tests/locked_tests.blood` 262b0d49; [20] `blood/ui_app/tests/get_held_tests.blood` 262b0d49; [21] `linux/ui_shell/on_linux/real_app.blood` da90feb3; [22] `blood/ui_app/tests/throttle_tests.blood` 262b0d49; [23] `blood/ui_app/tests/with_me_tests.blood` 262b0d49; [24] `blood/ui_app/tests/pieces_tests.blood` 262b0d49; [25] `checks/linux/host.py` 85b78c96; [26] `blood/ui_app/tests/screens_tests.blood` 262b0d49; [27] `blood/list_model/list_model_tests.blood` 262b0d49; [28] `blood/ui_app/tests/site_page_tests.blood` 4862725c; [29] `blood/ui_app/tests/d_rowmenu_tests.blood` 262b0d49; [30] `blood/ui_app/tests/pills_tests.blood` 262b0d49; [31] `blood/ui_app/tests/ways_tests.blood` 262b0d49; [32] `reports/walks/README.md` fab79102; [33] `blood/ui_app/walk.sh` 262b0d49; [34] `blood/ui_app/tests/items_tests.blood` 5cc38fe8; [35] `blood/ui_app/tests/whole_tests.blood` 262b0d49; [36] `blood/ui_app/tests/quick_sites_tests.blood` 262b0d49; [37] `blood/ui_app/tests/uses_tests.blood` 262b0d49; [38] `blood/ui_app/tests/factor_tests.blood` 262b0d49; [39] `blood/ui_app/tests/held_tests.blood` 262b0d49; [40] `blood/genpass/genpass_tests.blood` 262b0d49; [41] `blood/ui_app/tests/scan_tests.blood` 262b0d49; [42] `blood/ui_app/tests/asks_tests.blood` 262b0d49; [43] `blood/ui_app/tests/import_codes_tests.blood` 262b0d49; [44] `blood/ui_app/tests/items_tests.blood` 262b0d49; [45] `reports/linux/plan.md` cefe68c6; [46] `blood/ui_app/tests/photos_tests.blood` 262b0d49; [47] `blood/ui_app/tests/files_tests.blood` 262b0d49; [48] `blood/ui_app/tests/d_drops_tests.blood` 262b0d49; [49] `blood/ui_app/tests/pictures_tests.blood` 262b0d49; [50] `blood/ui_app/tests/d_note_tests.blood` 262b0d49; [51] `blood/ui_app/tests/backup_tests.blood` 262b0d49; [52] `linux/ui_shell/on_linux/trash_linux.blood` da90feb3; [53] `blood/ui_app/tests/keep_tests.blood` 262b0d49; [54] `blood/ui_app/tests/restore_tests.blood` 262b0d49; [55] `blood/ui_app/tests/key_pictures_tests.blood` 262b0d49; [56] `blood/ui_app/tests/d_export_tests.blood` 262b0d49; [57] `blood/ui_app/tests/images_tests.blood` 262b0d49; [58] `blood/ui_app/tests/two_tests.blood` 262b0d49; [59] `blood/ui_app/tests/adding_tests.blood` 262b0d49; [60] `blood/ui_app/tests/decoy_tests.blood` 262b0d49; [61] `blood/ui_app/tests/activity_tests.blood` 262b0d49; [62] `blood/ui_app/tests/core_tests.blood` 262b0d49; [63] `blood/ui_app/tests/share_tests.blood` 262b0d49; [64] `blood/ui_app/tests/share_host_tests.blood` 262b0d49; [65] `blood/ui_app/tests/joined_tests.blood` 262b0d49; [66] `blood/ui_app/tests/devices_tests.blood` 262b0d49; [67] `blood/ui_app/tests/renaming_tests.blood` 262b0d49; [68] `blood/ui_app/tests/auto_tests.blood` 262b0d49; [69] `checks/net/road/app.sh` 262b0d49; [70] `blood/ui_app/tests/inbox_screens_tests.blood` 262b0d49; [71] `checks/linux/reminder.py` 84cc7888; [72] `blood/ui_app/tests/d_ssh_tests.blood` 262b0d49; [73] `blood/ui_app/tests/d_settings_tests.blood` 262b0d49; [74] `checks/linux/doors.py` 093bff60; [75] `blood/ui_app/tests/d_agent_tests.blood` 262b0d49; [76] `blood/ui_app/tests/d_bots_tests.blood` 262b0d49; [77] `blood/ui_app/tests/d_breach_tests.blood` 262b0d49; [78] `reports/review-2026-12-30/net.md` 6a1aaa6f; [79] `blood/ui_app/tests/os_names.blood` 248fcada; [80] `blood/ui_app/tests/d_help_tests.blood` 262b0d49; [81] `blood/ui_app/tests/return_tests.blood` 262b0d49

## Windows desktop: every row

| # | Feature | built | linux | mac | looks | faster |
|---|---|---|---|---|---|---|
| 1 | "How Vulti works" sheet on the first start | no evidence | no evidence | no evidence | no evidence | no evidence |
| 2 | Choose how many devices the vault gets: one, two or three (three recommended) | no evidence | no evidence | part [1] | no evidence | no evidence |
| 3 | Name the vault, typed twice, with a warning that the name can't be recovered | no evidence | no evidence | part [1] | no evidence | no evidence |
| 4 | Make a one-device vault: this Mac with a QR code (and passphrase) or a picture key, both checked before the vault is saved | no evidence | part [2] | part [1] | no evidence | no evidence |
| 5 | Make a two-device vault with an emergency key | no evidence | no evidence | no evidence | no evidence | no evidence |
| 6 | Make a three-device vault | no evidence | no evidence | no evidence | no evidence | no evidence |
| 7 | See each step of joining, with the device names | no evidence | no evidence | no evidence | no evidence | no evidence |
| 8 | Join as a new device by scanning the code of the first | no evidence | no evidence | no evidence | no evidence | no evidence |
| 9 | Cancel a setup or any other run half way | no evidence | no evidence | no evidence | no evidence | no evidence |
| 10 | "No vault on this device. Create one with that name?" (only on a Mac with no vault at all) | no evidence | no evidence | no evidence | no evidence | no evidence |
| 11 | Identity problem banner, "Make a new key" | no evidence | no evidence | no evidence | no evidence | no evidence |
| 12 | "Software key" mark when the Mac has no Secure Enclave key | no evidence | no evidence | no evidence | no evidence | no evidence |
| 13 | Unlock with another device: this Mac shows the code | no evidence | no evidence | no evidence | no evidence | no evidence |
| 14 | Unlock with another device: this Mac scans the code | part [3] | no evidence | no evidence | no evidence | no evidence |
| 15 | Unlock a one-device vault: scan its QR code and type the passphrase, or use its picture key | no evidence | part [2] | part [1] | no evidence | no evidence |
| 17 | A code read from a picture or a dropped image instead of the camera | part [4] | no evidence | part [1] | no evidence | no evidence |
| 18 | "Not a Vulti code" for any other code; a note for a passkey sign-in code | no evidence | no evidence | part [1] | no evidence | no evidence |
| 19 | The camera opens by itself when another device shows a code to scan | part [3] | no evidence | no evidence | no evidence | no evidence |
| 20 | Allow the camera, or open its settings when it was refused | no evidence | no evidence | no evidence | no evidence | no evidence |
| 21 | Show this vault's code again to link one more device while unlocked | no evidence | no evidence | no evidence | no evidence | no evidence |
| 22 | Lock button | no evidence | part [2] | part [1] | no evidence | no evidence |
| 23 | Locks after 15 idle minutes (10 more while a question waits, not during a run) | no evidence | no evidence | no evidence | no evidence | no evidence |
| 24 | Locks when the Mac sleeps, the screen locks or the account switches | part [4] | part [4] | no evidence | no evidence | no evidence |
| 25 | Locks when the window closes, and quits unless the SSH agent is on | no evidence | no evidence | no evidence | no evidence | no evidence |
| 26 | A second copy of the app brings the first to the front and quits | no evidence | no evidence | no evidence | no evidence | no evidence |
| 27 | Add device locks the open vault first, and the run goes on | no evidence | no evidence | no evidence | no evidence | no evidence |
| 28 | Get: type a site, app or file, one device check, see the login | part [5] | no evidence | part [1] | no evidence | no evidence |
| 29 | Get finds nothing: "None found", Add, or "Try the full site" | no evidence | no evidence | part [1] | no evidence | no evidence |
| 30 | Hold Get for half a second: searches what the decoy vault shows | no evidence | no evidence | no evidence | no evidence | no evidence |
| 31 | Reveal and copy from a found card | no evidence | no evidence | no evidence | no evidence | no evidence |
| 32 | A copied secret leaves the clipboard after 60 s, and at quit | part [4] | part [4] | no evidence | no evidence | no evidence |
| 33 | Get slows down after many misses or many hits | no evidence | no evidence | no evidence | no evidence | no evidence |
| 34 | Edit a login while locked | no evidence | no evidence | no evidence | no evidence | no evidence |
| 35 | Get a card, an ID, a Wi-Fi network or a secret key | no evidence | no evidence | part [1] | no evidence | no evidence |
| 36 | Show a Wi-Fi network's QR code from a found card | no evidence | no evidence | no evidence | no evidence | no evidence |
| 37 | A found file: "Unlock to open"; a file shared with me: Open, Save | no evidence | no evidence | no evidence | no evidence | no evidence |
| 38 | See the one-time code of a found login, with its countdown | no evidence | no evidence | no evidence | no evidence | no evidence |
| 39 | Add while locked, from +: login, note, card, file, ID, Wi-Fi, secret key | no evidence | no evidence | no evidence | no evidence | no evidence |
| 40 | Drop files on the locked home to save them | part [6] | no evidence | no evidence | no evidence | no evidence |
| 41 | Scan, Unlock and Add vault buttons; the version at the foot | no evidence | no evidence | no evidence | no evidence | no evidence |
| 43 | Leave a shared vault from the locked home | no evidence | no evidence | no evidence | no evidence | no evidence |
| 44 | The list, in letter sections, with a letter grid from 40 rows | no evidence | no evidence | no evidence | no evidence | no evidence |
| 45 | Search | no evidence | no evidence | part [1] | no evidence | part [7] |
| 46 | Passwords or Files | no evidence | no evidence | no evidence | no evidence | no evidence |
| 47 | Sort by name, newest, recently changed, label, user name, or retired | no evidence | no evidence | part [1] | no evidence | no evidence |
| 48 | Show only one kind: passwords, files, 2FA, cards, IDs, Wi-Fi, notes, secrets | no evidence | no evidence | no evidence | no evidence | no evidence |
| 50 | Recently used at the top | no evidence | no evidence | no evidence | no evidence | no evidence |
| 51 | Several accounts of one site under one row | no evidence | no evidence | no evidence | no evidence | no evidence |
| 52 | Groups by label or user name that fold; Show more | no evidence | no evidence | no evidence | no evidence | no evidence |
| 53 | A row's menu: share, decoy, move | no evidence | no evidence | no evidence | no evidence | no evidence |
| 54 | The pill: this vault, shared, decoy, and "with me" | no evidence | no evidence | no evidence | no evidence | no evidence |
| 55 | The + menu | no evidence | no evidence | no evidence | no evidence | no evidence |
| 56 | "Preparing Get and AutoFill" and "Syncing with your other device" lines | no evidence | no evidence | no evidence | no evidence | no evidence |
| 57 | How the devices are linked (local, direct or relay), at the foot | no evidence | no evidence | no evidence | no evidence | no evidence |
| 58 | Add a login | no evidence | part [2] | part [1] | no evidence | no evidence |
| 59 | See a login | no evidence | part [2] | part [1] | no evidence | no evidence |
| 60 | Edit a login | no evidence | no evidence | part [1] | no evidence | no evidence |
| 61 | Delete a login | no evidence | part [2] | part [1] | no evidence | no evidence |
| 62 | Retire a login, and restore it | no evidence | no evidence | part [1] | no evidence | no evidence |
| 63 | Notes on a login | no evidence | part [2] | part [1] | no evidence | no evidence |
| 64 | Other addresses of the same login | no evidence | no evidence | no evidence | no evidence | no evidence |
| 65 | Label, from the list or "Your own" | no evidence | no evidence | no evidence | no evidence | no evidence |
| 66 | Quick access on or off for one login | no evidence | no evidence | no evidence | no evidence | no evidence |
| 67 | Password history | no evidence | no evidence | no evidence | no evidence | no evidence |
| 68 | When and where it was used | no evidence | no evidence | no evidence | no evidence | no evidence |
| 69 | Open the site | no evidence | no evidence | no evidence | no evidence | no evidence |
| 70 | Other two-factor way (text message, email, app, key) and where it goes | no evidence | no evidence | no evidence | no evidence | no evidence |
| 71 | Two devices changed one login: Update, Keep both or Discard | no evidence | no evidence | no evidence | no evidence | no evidence |
| 72 | Generate a password | no evidence | no evidence | part [1] | no evidence | part [7] |
| 73 | Choose words (2 to 5), numbers and special characters | no evidence | no evidence | no evidence | no evidence | no evidence |
| 74 | Strength of a password | no evidence | no evidence | no evidence | no evidence | no evidence |
| 75 | See and copy a login's code, with its countdown | no evidence | no evidence | part [1] | no evidence | part [7] |
| 76 | Add a code with the camera or a picture of the QR | no evidence | no evidence | no evidence | no evidence | no evidence |
| 77 | Add a code by typing the setup key | no evidence | part [2] | part [1] | no evidence | no evidence |
| 78 | Remove a code | no evidence | no evidence | no evidence | no evidence | no evidence |
| 79 | Keep the code split over two devices, or whole on one ("Code on one device") | no evidence | no evidence | no evidence | no evidence | no evidence |
| 80 | Get a split code: the other device sends its half | no evidence | no evidence | no evidence | no evidence | no evidence |
| 81 | See the code or the card's CVV here instead ("Show code") | no evidence | no evidence | no evidence | no evidence | no evidence |
| 82 | Ask the vault's owner for a code (as a member) | no evidence | no evidence | no evidence | no evidence | no evidence |
| 83 | Add a code from an otpauth link opened on the Mac | no evidence | no evidence | no evidence | no evidence | no evidence |
| 84 | Import codes: Google Authenticator by camera or picture | no evidence | no evidence | no evidence | no evidence | no evidence |
| 85 | Import codes from an Aegis, 2FAS or otpauth file | no evidence | no evidence | no evidence | no evidence | no evidence |
| 88 | See that a login has a passkey, and remove it | no evidence | no evidence | no evidence | no evidence | no evidence |
| 89 | Add and edit a card, with its network | no evidence | no evidence | part [1] | no evidence | no evidence |
| 91 | Add an ID, with date pickers | no evidence | no evidence | no evidence | no evidence | no evidence |
| 92 | Scan an ID from a picture | part [3] | no evidence | no evidence | no evidence | no evidence |
| 93 | Add a Wi-Fi network, by hand or from its code | no evidence | no evidence | part [1] | no evidence | no evidence |
| 94 | Show a Wi-Fi network's QR code | no evidence | no evidence | no evidence | no evidence | no evidence |
| 95 | Add a private key or an API key | no evidence | no evidence | no evidence | no evidence | no evidence |
| 96 | See, reveal and copy an item's fields | no evidence | no evidence | no evidence | no evidence | no evidence |
| 97 | Delete an item | no evidence | no evidence | no evidence | no evidence | no evidence |
| 98 | Up to four photos on an item | no evidence | no evidence | no evidence | no evidence | no evidence |
| 99 | Add a file | no evidence | no evidence | no evidence | no evidence | no evidence |
| 100 | A file over 16 MB is refused | no evidence | no evidence | no evidence | no evidence | no evidence |
| 101 | Preview, open in Quick Look, and export a file | part [3] | part [8] | no evidence | no evidence | no evidence |
| 102 | A file not on this Mac yet says so and is fetched from another device | no evidence | no evidence | no evidence | no evidence | no evidence |
| 103 | Rename, edit or delete a file | no evidence | no evidence | no evidence | no evidence | no evidence |
| 104 | Drop files on the list, a folder, or the Dock icon; "Open With" | part [6] | part [6] | no evidence | no evidence | no evidence |
| 105 | Add pictures from a file, Photos, or an iPhone's camera | no evidence | part [9] | no evidence | no evidence | no evidence |
| 106 | Look through pictures: arrows, Left and Right, Esc | no evidence | no evidence | no evidence | no evidence | no evidence |
| 107 | New note, saved as you type; an empty one goes | no evidence | no evidence | part [1] | no evidence | no evidence |
| 108 | Format a note: headings, bold, italic, strike, checklist, bullets, numbers, quote, code, link, table | no evidence | no evidence | no evidence | no evidence | no evidence |
| 109 | Tick a box and open a link in a note | no evidence | no evidence | no evidence | no evidence | no evidence |
| 110 | Pictures inside a note | no evidence | no evidence | no evidence | no evidence | no evidence |
| 111 | A note's menu: move, show in decoy, shared, delete | no evidence | no evidence | no evidence | no evidence | no evidence |
| 112 | Make, rename and delete a folder | no evidence | no evidence | no evidence | no evidence | no evidence |
| 113 | Go in and out of folders | no evidence | no evidence | no evidence | no evidence | no evidence |
| 114 | Move a file or folder, by menu or by dragging | no evidence | no evidence | no evidence | no evidence | no evidence |
| 115 | Import passwords from a CSV file | no evidence | no evidence | no evidence | no evidence | part [7] |
| 117 | Move the CSV to the Trash afterwards | part [4] | no evidence | no evidence | no evidence | no evidence |
| 119 | Export everything as CSV | no evidence | no evidence | no evidence | no evidence | part [7] |
| 120 | Save an encrypted backup | no evidence | no evidence | no evidence | no evidence | no evidence |
| 121 | Restore from a backup into the open vault | no evidence | no evidence | no evidence | no evidence | no evidence |
| 122 | Automatic backup to a folder (one-device vault): change folder, include files, stop | no evidence | no evidence | no evidence | no evidence | no evidence |
| 123 | "No backup yet" banner, with Back up and "Not now" | no evidence | no evidence | no evidence | no evidence | no evidence |
| 124 | Restore on a new device from a backup and the emergency key or another device | no evidence | no evidence | no evidence | no evidence | no evidence |
| 125 | Choose the key's form: a picture, or a QR with a passphrase of 8 or more | no evidence | no evidence | part [1] | no evidence | no evidence |
| 126 | Hide the key in a gallery picture or one of your own | no evidence | no evidence | part [1] | no evidence | no [7] |
| 127 | Save the key image: file, drag out, or full screen | part [6] | no evidence | no evidence | no evidence | no evidence |
| 128 | Check that the saved key works | no evidence | no evidence | part [1] | no evidence | no evidence |
| 129 | "Saved on my other device", and "not saved" banner until checked | no evidence | no evidence | no evidence | no evidence | no evidence |
| 130 | A new key picture goes to the other device | no evidence | no evidence | no evidence | no evidence | no evidence |
| 131 | Make a new code and key (one-device vault); the old key stops working | no evidence | no evidence | no evidence | no evidence | no evidence |
| 132 | Keep the backup and key: the last pages of a one-device setup | no evidence | no evidence | no evidence | no evidence | no evidence |
| 133 | Open the vault with the emergency key: scan, choose or drop, then the vault's name | no evidence | no evidence | part [1] | no evidence | no evidence |
| 134 | "Opened with your key": what to do next | no evidence | no evidence | no evidence | no evidence | no evidence |
| 135 | Add a device after opening with the key | no evidence | no evidence | no evidence | no evidence | no evidence |
| 136 | Replace a lost device with the emergency key | no evidence | no evidence | no evidence | no evidence | no evidence |
| 137 | In the decoy, making an emergency key looks the same, but the key is for show | no evidence | no evidence | no evidence | no evidence | no evidence |
| 138 | Show an entry in the decoy | no evidence | no evidence | no evidence | no evidence | no evidence |
| 139 | Use retired logins as decoys (on by default) | no evidence | no evidence | no evidence | no evidence | no evidence |
| 140 | Any other valid name opens the decoy vault; it looks like a real one | no evidence | no evidence | part [1] | no evidence | no evidence |
| 141 | What is done in the decoy goes in its own activity | no evidence | no evidence | no evidence | no evidence | no evidence |
| 142 | Delete vault from the decoy deletes everything on this Mac | no evidence | no evidence | no evidence | no evidence | no evidence |
| 143 | Choose what is shared: everything, or by kind | no evidence | no evidence | no evidence | no evidence | no evidence |
| 144 | Share or stop sharing one entry | no evidence | no evidence | no evidence | no evidence | no evidence |
| 145 | Show a share code (QR, Copy code, Send code) | no evidence | no evidence | no evidence | no evidence | no evidence |
| 146 | "Share with ‹name›?" Share or Don't | no evidence | no evidence | no evidence | no evidence | no evidence |
| 147 | Progress of a share, files after | no evidence | no evidence | no evidence | no evidence | no evidence |
| 148 | Take shared logins by scanning someone's code | no evidence | no evidence | no evidence | no evidence | no evidence |
| 149 | Share with another account on this Mac; "Use" or "Not now" there | part [3] | no evidence | part [3] | no evidence | no evidence |
| 150 | What a member may see and change: one page per member | no evidence | no evidence | no evidence | no evidence | no evidence |
| 151 | Remove a member | no evidence | no evidence | no evidence | no evidence | no evidence |
| 152 | A member's edits and new logins come back to the owner | no evidence | no evidence | no evidence | no evidence | no evidence |
| 153 | A member edits a shared note, or opens a shared file | no evidence | no evidence | no evidence | no evidence | no evidence |
| 154 | The vault's devices, with last sync | no evidence | no evidence | no evidence | no evidence | no evidence |
| 155 | Add a third device, or replace one | no evidence | no evidence | no evidence | no evidence | no evidence |
| 156 | Join an existing vault as the new device | no evidence | no evidence | no evidence | no evidence | no evidence |
| 158 | "SSH keys for two devices will stop working" question | no evidence | no evidence | no evidence | no evidence | no evidence |
| 159 | Rename the vault | no evidence | no evidence | no evidence | no evidence | no evidence |
| 161 | Where the key is stored | no evidence | no evidence | no evidence | no evidence | no evidence |
| 162 | Delete the vault from this Mac, by typing DELETE | no evidence | no evidence | part [1] | no evidence | no evidence |
| 163 | Devices sync by themselves when both are open on the same network | no evidence | no evidence | no evidence | no evidence | no evidence |
| 164 | Locked devices sync too: Get finds what the other just saved | no evidence | no evidence | no evidence | no evidence | no evidence |
| 165 | Sync away from home, over tailcat or iroh | no evidence | no evidence | no evidence | no evidence | no evidence |
| 166 | After an unlock the link stays open and carries each change | no evidence | no evidence | no evidence | no evidence | no evidence |
| 167 | Files follow the sync, with progress | no evidence | no evidence | no evidence | no evidence | no evidence |
| 168 | A device left behind by a key change is told so | no evidence | no evidence | no evidence | no evidence | no evidence |
| 169 | Inbox: what arrived, what waits, and the connections with their last try | no evidence | no evidence | no evidence | no evidence | no evidence |
| 170 | Remind me about unsynced passwords (daily at 10:00, once a save is 12 hours old) | yes [10] | part [11] | no evidence | no evidence | no evidence |
| 171 | "Saved. Joins the vault at next unlock." and the row that waits | no evidence | no evidence | no evidence | no evidence | no evidence |
| 179 | Paste an existing SSH key; copy the public key | no evidence | no evidence | no evidence | no evidence | no evidence |
| 182 | Steps to add the extension, per browser | yes [12] | no evidence | part [12] | no evidence | no evidence |
| 183 | Fill a login from the popup or with Shift-Command-L | part [12] | no evidence | no evidence | no evidence | no evidence |
| 184 | Search and copy in the popup | part [12] | no evidence | no evidence | no evidence | no evidence |
| 185 | Add or edit a login in the popup | part [13] | no evidence | no evidence | no evidence | no evidence |
| 186 | "Save?" after signing in with a new password | part [13] | no evidence | no evidence | no evidence | no evidence |
| 187 | Generate a password in the page | part [13] | no evidence | no evidence | no evidence | no evidence |
| 188 | Fill a card (vault unlocked) | part [13] | no evidence | no evidence | no evidence | no evidence |
| 189 | Fill a one-time code; ask the other device or the owner for it | part [12] | no evidence | no evidence | no evidence | no evidence |
| 190 | Save a 2FA code from the page's QR or setup key | part [12] | no evidence | no evidence | no evidence | no evidence |
| 191 | Fill on another address adds it to the login | part [12] | no evidence | no evidence | no evidence | no evidence |
| 193 | Only Vulti's own signed helpers may talk to the app | part [13] | no evidence | part [14] | no evidence | no evidence |
| 198 | Connect Claude Code, Codex or another agent by the bundled helper | part [13] | no evidence | part [14] | no evidence | no evidence |
| 199 | Allow an agent: which logins, for how long | part [13] | no evidence | no evidence | no evidence | no evidence |
| 200 | Banner while an agent has access; End | part [13] | no evidence | no evidence | no evidence | no evidence |
| 201 | An agent changes a password: start, fill, commit or abort | part [13] | no evidence | no evidence | no evidence | no evidence |
| 202 | An agent checks that a login still works | part [13] | no evidence | no evidence | no evidence | no evidence |
| 203 | An agent sorts logins: label, site, user name, second factor, note, retire | part [13] | no evidence | no evidence | no evidence | no evidence |
| 204 | An agent moves a secret out of notes, converts an entry, adds a secret | part [13] | no evidence | no evidence | no evidence | no evidence |
| 205 | An agent lists and settles pending saves | part [13] | no evidence | no evidence | no evidence | no evidence |
| 206 | A bot asks for logins: allow for a day, week, month or year, or decline | part [13] | no evidence | no evidence | no evidence | no evidence |
| 207 | Each bot's logins: ask first or always available; end access | part [13] | no evidence | no evidence | no evidence | no evidence |
| 208 | Reused, weak and to-change passwords, with counts | no evidence | no evidence | part [1] | no evidence | part [7] |
| 209 | Not used in six months, with Retire | no evidence | no evidence | no evidence | no evidence | no evidence |
| 210 | Change password on the site | no evidence | no evidence | no evidence | no evidence | no evidence |
| 211 | Check passwords against known breaches | no evidence | no evidence | no evidence | no evidence | no evidence |
| 212 | Last 100 events of this vault | no evidence | no evidence | part [1] | no evidence | no evidence |
| 213 | Settings page | no evidence | no evidence | part [1] | no evidence | no evidence |
| 214 | On trial: "Use iroh as well as tailcat", with counts of each | no [15] | no evidence | no evidence | no evidence | no evidence |
| 215 | Help topics, and (?) buttons that go after "Got it" | no evidence | part [16] | no evidence | no evidence | no evidence |
| 216 | Vulti Help window (Command-?) | no evidence | no evidence | no evidence | no evidence | no evidence |
| 217 | Docs, Privacy, Terms and Version | no evidence | no evidence | no evidence | no evidence | no evidence |
| 218 | Error message in one alert | no evidence | no evidence | no evidence | no evidence | no evidence |
| 219 | Eleven languages, light and dark | no evidence | no evidence | no evidence | no evidence | no evidence |
| 220 | Window at least 460 by 600; no "New" menu item | no evidence | no evidence | no evidence | no evidence | no evidence |
| 221 | Keys: Return for the main button, Esc for Cancel, note shortcuts | no evidence | no evidence | no evidence | no evidence | no evidence |
| WIN-1 | Join on a Wi-Fi item: adds the network and connects (Windows WLAN) | no evidence | no evidence | no evidence | no evidence | no evidence |
| WIN-2 | Take Photo: the computer camera takes a picture for Files | no evidence | no evidence | no evidence | no evidence | no evidence |
| WIN-3 | Scan can read a code picture pasted from the clipboard | no evidence | no evidence | no evidence | no evidence | no evidence |
| WIN-4 | Menu bar (File, Vault, Help) with Ctrl+N, Ctrl+F, Ctrl+L and Ctrl+, shortcuts | no evidence | no evidence | no evidence | no evidence | no evidence |
| WIN-5 | vulti-agent: a windowless sharing member with its own MCP tools, for an AI agent on a server | no evidence | no evidence | no evidence | no evidence | no evidence |
| WIN-6 | Window is left out of screenshots and screen sharing while it shows secrets | no evidence | no evidence | no evidence | no evidence | no evidence |
| WIN-7 | Copied secrets are kept out of Windows clipboard history and cloud sync | no evidence | no evidence | no evidence | no evidence | no evidence |

Sources: [1] `reports/windows/needs-windows.md` 56199204; [2] `reports/windows/plan.md` d663e17b; [3] `reports/windows/plan.md` 861861ff; [4] `reports/windows/plan.md` 4a9a1206; [5] `reports/windows/plan.md` 4f75b6a5; [6] `reports/windows/plan.md` 5de58187; [7] `reports/windows/speed.md` 4f75b6a5; [8] `windows/ui_shell/pdf_win_tests.blood` b1a0892b; [9] `windows/ui_shell/hands_win_tests.blood` b934924e; [10] `reports/windows/plan.md` 6ed331e1; [11] `checks/windows/reminder.sh` 5de58187; [12] `reports/windows/plan.md` 9d60dada; [13] `windows/ui_shell/doors_win.blood` 89b2e455; [14] `reports/windows/plan.md` f67ab40e; [15] `reports/review-2026-12-30/net.md` 6a1aaa6f; [16] `blood/ui_app/tests/os_names.blood` 248fcada
