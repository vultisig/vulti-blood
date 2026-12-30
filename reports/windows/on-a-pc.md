# On a real PC: one sitting, about 45 minutes

What no runner can show: a TPM, Windows Hello, a camera, Wi-Fi, a person's eyes. Windows 11, x64, with a TPM 2.0 (`tpm.msc` says so) and a Hello PIN. **Test vaults alone.** The program keeps to
its own folder, `%LOCALAPPDATA%\Vulti Blood Screens`, and its own two keys; the released app beside it is not touched.

Where the files come from: `checks/windows/runner-build.sh OUT` on Linux (`reports/windows/tools.md`); `setup-0.0.2.exe`, `vulti.exe` and `keys-port.exe` from `OUT`. Nothing is signed: SmartScreen
will warn (note its words), then "More info", "Run anyway".

Write beside each step: as said, or what was there instead. Send no picture that shows a recovery code or a key.

## Keys

| | Do | Must be |
|---|---|---|
| 1 | Install, start, make a vault | One Hello prompt, **in front of** the window, with words that say what for |
| 2 | Settings, Key storage | "TPM" |
| 3 | `certutil -csp "Microsoft Platform Crypto Provider" -key -user` | Two names: `Vulti Blood device key v1`, `Vulti Blood identity key v1` |
| 4 | Lock, Unlock, and press Cancel in the prompt | It stays locked and says so; nothing opens |
| 5 | Unlock again, then restart the PC and unlock | Opens each time with one prompt; the devices in Settings are the same as before |
| 6 | Take the PIN away (Settings, Accounts, Sign-in options), then Unlock | Words that say to set up a PIN; it does not open and does not end |
| 7 | Set the PIN again, then Unlock | Opens: the vault was not lost |
| 8 | On a PC or a virtual machine without a TPM: steps 1, 2 and 5 | The same, and Key storage says software |

## Lock

A vault open each time: Win+L; sleep and wake; another account; sign out. When the person is back the vault must be locked.

## Copying

Copy a password, press Win+V: not in the history. A minute later Ctrl+V gives nothing. Copy one, then a word in Notepad: a minute later the word is still there.

## Camera and Wi-Fi

| Do | Must be |
|---|---|
| Scan, and hold up a phone's code | A picture within two seconds, as in a mirror; the code is read; the camera's light goes off at once |
| Files, Take Photo | The photo, upright, not mirrored, red is red |
| Privacy settings: no camera for desktop apps; Scan again | It says so and leads to the settings |
| Scan, and pull the USB camera out | It says so; the app goes on |
| A Wi-Fi login, Join | The PC is on that network; with a wrong password it says so |

## Looks and hands

At 100, 150 and 200 percent, light and dark: the first page, the list, a login, Settings. Then the keyboard alone from start to a copied password. Narrator over the first page: each button by its name.

## Installer

Over itself; over itself with the app open (it must ask, and change nothing); uninstall: the vault's folder stays, and the next install opens the vault.
On an ARM PC: `setup` for x64 must say which one to take if Windows cannot run it.
