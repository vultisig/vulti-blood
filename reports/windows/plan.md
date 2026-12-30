# Vulti for Windows in Blood: the plan

2026-12-28. Decision 60: the released Windows desktop app is the bar for features and speed. Decision 61: the look is the Blood Mac app's. An EXPERIMENT for test vaults: nothing ships, no cryptographer has read the ports.

**What ran on a real Windows, and what did not: `needs-windows.md`.** The core's cases, the app's scripts, the installer and the toolkit's test have, on GitHub's runner. All else below was seen under Wine alone. This machine is Linux. "Under Wine" means Wine 9.0 from Ubuntu, which is another program's idea of Windows: it says that our code links, starts and calls what it should; it says nothing about Windows Hello, a TPM, the clipboard history, real drawing or speed. What needs a real machine: `needs-windows.md`.
The released app says the same of itself: "nothing in platform/windows has run on Windows yet" (`WindowsPlatform.kt`), and its checklist for a real machine (`desktop/PLATFORM-TESTING.md`) has no results in it.

## Now, 2026-12-30

Branch `vulti-wip/windows-production`, built with 0.0.23. Run 52728814827 on `windows-2025` (x64), every step but the core's cases and the speed: **green, for the first time whole.**

| | x64 |
|---|---|
| Keys, and the port of them with the relay's identity | 27; 33 |
| Helpers' door; accounts of one PC; pictures and PDF; a page of the web | 27; 23; 17; 16 |
| App scripts | 489 lines, 0 bad |
| Installer; browsers | 37; 14 |
| **A login filled by the app itself**, Chrome and Edge | 8 of 8: the fields are filled, another site gets none, without the app nothing |
| **A disk that never answers** | 19 of 19 |
| No dump: three faults of a test program, and `vulti.exe` and both helpers struck while they run | none; each control leaves one |
| The toolkit's own test | 14 of 14 |

arm64, the same run: the same, but for two reds that are the tests' own. The filled login read the page before that slow machine had filled it (Chrome; Edge passed): mended, not rerun yet. The
0.0.23 toolkit's drops wait for a pointer that the machine has not. The core's cases (3,560,991, 0 wrong) and the speed are of the morning's `c513f7a1`: `reports/review-2026-12-30/windows.md`.

What was wrong and is mended there:
- **The app that a person starts never opened its doors**: it took its own folder for empty (`std.path.parent` knows `/` alone), so its helpers for missing. AutoFill and the agents' tools reached
  nothing. No check had started the app that way.
- Who this device is on the relay lay in an open file; it is sealed for the Windows account, and an open one is taken in.
- The helpers had no answer to a fault, and passed a trap's words on to whoever keeps standard error.
- A save that was given up before it wrote anything was not told at the next start.
- A picture that was forgotten stopped Paste on the Scan page.

**Blood 0.0.27** (compiler `907a2307`, toolkit `75d21a8f`): the toolkit's 18 groups pass on real x64, and on arm64 all but the drops, for which that machine has no pointer. The core builds
(16.7 MB, 19.8 with 0.0.23); its cases have not run. The app does not build: the shared screens' `origin.patch` fits that toolkit no more, and they have not been moved to it yet.

Next, in this order:
1. The app on 0.0.27, once the shared screens are.
2. The released app's store, behind its switch (decision 74): the shared layer is the upgrade session's; the sealed secrets and the key names are to be written here.
3. A real PC: `on-a-pc.md`. The app's own speed beside the released one with it.
4. An MSI: the released app has one beside its EXE; ours is the EXE alone. For the coordinator.

## Where it stands

| | |
|---|---|
| The whole of `blood/ui_app` (screens, core, network, tailcat) as one `vulti.exe` for windows-x64 | 22.0 MB; 19.5 on 28 December. Nearly all of the growth is the shared app: `reports/review-2026-12-30/windows.md` |
| The app's own scripts without a window (`walk.sh`), under Wine | **489 lines went well, 0 did not** |
| The window under Wine | **drawn**, by Direct3D 12 and DirectWrite, and driven by clicks and keys: first page, scan, passphrase and name typed into secret fields, the vault's list. `screens/` |
| The core's cases against the Rust, under Wine | **3,559,236 cases, 0 wrong, 0 traps**: `core.md` |
| Started from the Start menu | one of it for each account, in its own folder, with the keys below. With `VULTI_TEST_KEYS=1` software keys in a file and nobody asked, for machines without Hello: **test vaults alone**; the app never falls back to them by itself |
| Windows' file dialogs, links, the Recycle Bin, dates, sizes, names, the person's languages; locking with the session, at sleep, at sign-out | written: `host_win.blood`, `watched.blood`, `c/system.c`. **Seen under Wine:** a picture chosen in the dialog opens the vault, and the message that Win+L sends locks it (`screens/`). The rest compiles and was not seen |
| Keys and Windows Hello | **written**: `keys_win.blood`, `c/keys.c`, the released app's calls in its order, each key tried against Blood's own arithmetic when it is opened. `checks/windows/keys/` tries the port on a real Windows' software store: **27 checks of 27**. **The TPM and Hello have never run**: they need a PC with a person. Names and folder are the experiment's own |
| Copying a password | by the toolkit. **Seen under Wine:** another program reads the password with the three marks beside it, and nothing once the app is closed. That it goes after its time: the toolkit's own test, not seen in the app |
| Files dropped on the window | **seen under Wine**: a file and a folder dragged by OLE from another program; the folder came into the vault with the one inside it (`screens/dropped-wine.png`). An unlocked vault and its files' list alone; the other screens that take a drop were not tried |
| The daily reminder | the tray message, once a day after 10:00. **When it shows: 120,000 made-up times in six time zones as the released app's own `Reminder.kt`, 0 wrong; 6 broken copies of 6 caught** (`checks/windows/reminder.sh`). Seen under Wine from the app itself (`screens/reminder-wine.png`), and in a program of its own that a click on the message brings the window back. |
| The helpers' door, and the helpers for browsers and agents | **on a real Windows, 27 checks of 27** (`checks/windows/door.sh`), by themselves; with the app and real browsers in `fill.sh`: the browser's and the agents' helper are heard, another program and one of the same name elsewhere are not; a browser under Program Files is known by the pipe it made, one in the account's folder is not; 1 MiB and more; 80 strangers; 20 at once. In the installer |
| The browsers: the extension's folders, the manifests, the registry; which are here, their extensions page | **on a real Windows (run 52189459499), 14 checks of 14** (`checks/windows/browsers.sh`): real Chrome, Edge and Firefox each loaded the extension, and its word on a page with a password field came to the app's socket as a browser's. The app behind the socket was a test's, not the window. Opening the extensions page, and Brave and Vivaldi, were not tried: neither is there |
| Accounts of one PC that share | **on a real Windows, 23 checks of 23, with two real accounts** (`checks/windows/accounts.sh`): `accounts_win.blood`, `c/shared.c`. The folder is the experiment's own (`C:\Users\Public\Vulti Blood Screens`), its rights are the released app's; who owns a file is asked of the opened file, no link on the way is followed, and neither the app nor the commands of Windows let one account change, rename or remove what is another's. The vault's owner makes its inbox, so that they may take the saves away. The screens over it were not driven by two accounts |
| Pictures, codes in photos, a PDF's page | by Windows' own codecs and PDF reader, the codes by the ZXing port: `pictures_win.blood`, `hands_win.blood`, `c/pictures.c`; `checks/windows/pictures.sh`, **17 of 17 on a real Windows, x64 and arm64**. A key hidden in a picture is found again in the JPEG and the PNG that Windows writes. No reader of words: a card's photo is not read, as in the released app |
| Help pages, the breach check | WinHTTP: https alone, no cookie, nothing kept, no longer than a minute; `checks/windows/web.sh` is to ask a server on the same machine, **16 of 16 on a real Windows** |
| Camera | Media Foundation, `camera_win.blood`, `c/camera.c`; its picture is a surface of the toolkit's. **Seen under Wine with a picture played to it** (with test keys alone): the live view, mirrored, and a code read from it by the app. **No real camera was ever opened** |
| Wi-Fi Join | the calls and the network's profile, `wifi_win.blood`, `c/wifi.c`: the released app's own profile for 20,000 made-up networks, 0 wrong, 3 broken copies of 3 caught. **No adapter was ever asked.** The button is a patch for the shared screens |
| A disk that never answers | the shared screens' answer to it is in `real_app.blood`; `checks/windows/never.sh` holds a save's file by an oplock. 19 checks of 19 on a real Windows |
| Any PC | Blood builds for processors with AVX2 by itself; many cheaper PCs have none, and the released app runs there. Built for x86-64-v2 since 2026-12-28, and the build stops if an AVX instruction is in the app or a helper |
| Installer, by NSIS, 7.6 MB, unsigned | `windows/pkg/`; 37 checks of 37 on a real Windows, 40 under Wine with the released app's files beside it: on, over itself, over an older one, off, the vault's folder untouched; it does not replace an app that runs |
| arm64 | the app, the helpers, the installer and all checks link and **ran on GitHub's `windows-11-arm`**: all but what is named above |

## The bar: the released Windows app against the 221 rows

It is the same Kotlin program as Linux's; that session's reading (`reports/linux/released-rows.tsv`) is taken over, and the 16 rows that touch the system were read again for Windows. Every row: `released-rows.tsv`.

| The released Windows app | Rows |
|---|--:|
| has it | 164 |
| has it in another form | 33 |
| lacks it | 18: 16, 42, 49, 86, 87, 90, 116, 157, 160, 172 to 178, 180, 181 |
| Apple's alone | 6: 118, 192, 194 to 197 |

So **197 rows are owed**. Beside the 221 it has what `reports/linux/released-only.md` lists, in Windows' forms: Join on a Wi-Fi network (WLAN API), a menu bar with Ctrl+N, F, L and comma, the second start that hands over its arguments, the registry entries of five browsers, `C:\Users\Public\Vulti`, Paste and Take Photo, and **the window kept out of screen pictures** while it shows something secret (Windows alone).
It has **no** updater, no start at sign-in, no tray item but the reminder's, no file associations, and its installer registers **no `otpauth:` links** (Linux's does): none is owed. Offered, not planned: the `otpauth:` registration, which row 83 is about.

## What upstream and our fork have for Windows

| | State |
|---|---|
| Compiler, `std`, runtime on Win32 | targets `windows-x64` ("experimental; tested in CI") and `windows-arm64` (cross-compile only). Files, network, processes, threads, traps with a backtrace: seen working under Wine |
| Static library | our fork's (`reports/fork/staticlib.md`). The core's 335 functions build with it |
| `@scrub`, wipes at a fault | our fork's; **no port uses either**, so there is nothing of them in the Windows code. What the code leaves in memory was searched for instead: `core.md`. As on every system, an object that a call had in hand when it trapped stays unwiped until the process ends (`reports/mac/status.md`, open for a cryptographer) |
| Linking for Windows on Linux | upstream asks for Visual Studio's folders. `windows/pkg/toolchain/` does it with clang, lld, Microsoft's SDK packages and 100 lines of start-up code |
| Window, Direct3D 12, DirectWrite, input methods, DPI for each monitor, UI Automation, hotkeys, keeping out of screen pictures | upstream's `pkg/ui/win`, 9,800 lines of C. Its own smoke test under Wine: 7 of 9 groups pass on the toolkit as it is; the 2 others ask for Windows' fonts and its window manager |

## What the toolkit's Windows host lacks

Branch `vulti/ui-windows`, from the app's pinned `a350b25c`.

| Piece | State there | Plan |
|---|---|---|
| Waking the window from another thread | `blood_ui_watch_fd` did nothing | **done**: an event of the kernel's, no polling. Under Wine: signalled at 150 ms, heard at 152 |
| Copying a secret | refused | **done**: the released app's three formats, gone after its time unless something else was copied, and at the program's end; the block is wiped |
| Symbols | Apple's names give a dot | **done**: `symbols.otf` beside the program, the shapes that Android and Linux have. One that a help sheet asks for is missing (the fingerprint) |
| Dark or light, reduced motion, contrast, idle time | not told to the app | **done**: the registry and `SystemParametersInfo`; idle time by what is done in the app's own windows. A change to dark and back while it runs: **seen under Wine** (`screens/dark-wine.png`) |
| Files dropped on the window | none | **done**: `IDropTarget`. Files alone, as the released app; copied, never moved. Under Wine OLE carries ten drags in the smoke test |
| A file dragged out | none | not planned: the released app has none here |
| Menus at a point, a menu bar | none | the screens draw their own menus. The bar's keys (Ctrl+N, F, L, comma) in the app |
| A revealed secret in the renderer's caches | it stayed whole in the cache of shaped text, and its beginnings by the caret's measuring | **done**: a secret is never cached, the shared buffers are wiped after it, and Lock wipes the caches of every window. The smoke test searches the process's memory: none left but in dead stack frames; the same text as an ordinary run is found. **Not covered:** DirectWrite's own memory, the glyphs' places in the buffers for the graphics card, the caret in a line from right to left |
| Pictures from bytes, date field, note's text view | the Mac's are AppKit's | the drawn forms the walks use; to be looked at one by one |
| Glass | Mica and Acrylic by the window manager | decision 61 asks for the Mac's look; after the rows |

## What the app needs of Windows

`windows/ui_shell/` takes the places that `blood/ui_app/on_mac/` has on a Mac. All by Windows' own libraries; nothing foreign ships. Key handling is not changed: the same keys, made and kept as the released app does. **Names and folders are the experiment's own**; whether it may open what the released app stored is the owner's question, as on the Mac and Linux.

| Piece | The released app | Here |
|---|---|---|
| Device key and identity (P-256) | CNG: the TPM's provider, else the software provider; not exportable; a self-test decides, and the choice is recorded | the same calls, in the same order |
| ML-DSA seed, provider's name | a file each, sealed by DPAPI with `vulti/secret/v1` and the name as entropy | the same |
| "Is it you?" | Windows Hello over the window (`IUserConsentVerifierInterop`), then a short window for the key, held in the program | the same |
| Lock | session messages, sleep, shutdown | the same |
| Dialogs | `FileDialog`, Swing's folder chooser | `IFileOpenDialog` and `IFileSaveDialog`, each on a thread of its own, so that the window goes on. One that is open when the vault locks stays until the person closes it, and what they choose goes nowhere |
| Links | `ShellExecute` after a check of the target | the same |
| Reminder | a tray message | the same |
| Helpers' door | AF_UNIX socket in `%LOCALAPPDATA%\Vulti`, the caller checked by its process and file | the same, in the experiment's folder. Blood's std has no such sockets on Windows, so `c/door.c` and `helpers/line.c` have them; `doors_win.blood` decides who comes in. Unlike there, a socket that another running app answers at is left alone. The MCP helper does not start its own newer file after an update: Windows does not let a running file be replaced |
| Browsers | five registry keys and two manifest files | the same, under the experiment's own host name; the uninstaller takes the entries away. Vivaldi and Arc have none of their own there |
| Accounts on one PC | `C:\Users\Public\Vulti` with its own rights | the same |
| Camera, codes and text in pictures | Media Foundation; ZXing | Media Foundation; the packages session's ports |
| Wi-Fi Join | WLAN API | the same |
| Random bytes | the Rust's `getrandom` 0.4.3: `ProcessPrng` | the same call (`c/posix.c`), since Windows has no `getentropy`. **For the cryptographer to see** |
| No dumps (decision 63) | nothing | **done**: a fault ends the program before Windows' error reporting hears of it, and `abort` asks for no report. Under Wine a write to nowhere and a bad instruction reach the debugger without this and not with it (`checks/windows/fault.c`); on a real Windows with dumps switched on it left none, where the control left one each time. Not the list of programs that error reporting leaves out: it goes by name, and the released app has the same name. A person's own dump from Task Manager is not prevented |

## The installer

The released one is jpackage's: an MSI and an EXE, for one user, into `%LOCALAPPDATA%\Programs\Vulti`, with a Start-menu entry and a shortcut, data apart in `%LOCALAPPDATA%\Vulti` and never touched. Here: an MSI by `wixl` or an EXE by NSIS, both of which run on Linux; one program in place of a Java runtime. Tried under Wine: install, again, over an older one, remove, data still there.
**No signing without the owner.** Unsigned, SmartScreen warns each person who downloads it. A certificate is the owner's to buy.

## For the owners of `core/` and `ui_shell`

Nothing there was changed. The Windows workspace replaces these on its way; a seam would be cleaner:
- `std.os.save_atomic`, `std.os.rmdir` and `std.os.fchmod` do not exist on Windows (six calls in `core/`): `app.win` stands in.
- `ui_shell.bell` is a pair of files; on Windows it is an event, reached by a service of its own. Every function that is given `std.os.Libc` is given that service too, by a script.

## Order

1. Done: tools, links, walks, first window, core's cases, installer.
2. Done: drops, what a secret leaves in the renderer, the reminder. Written: keys and Hello.
3. Done: the helpers' door, the browsers, accounts, pictures, codes, PDF, the web. Written: camera, Wi-Fi Join.
4. The table of rows, each with how it was seen; the released app beside it needs a real Windows.
5. arm64: its first run is above.

## Seen, and not mended

- Labels inside the help drawings lie too low, as on Android: the screens', not Windows'.
- The Settings of the app are files in its folder, as on Linux: nothing in the registry.
- The words that differ by system come by `blood/ui_app/core/os.blood` and one line here, `this_os.blood`: Windows Hello, "this computer", the browser extension in the help for filling.
- **Letters.** The toolkit asks DirectWrite for "Segoe UI" by name (Arial if it is not there), and for "Cascadia Mono" or "Consolas". Every Windows 10 and 11 has Segoe UI and Consolas; nothing of Microsoft's is shipped. Wine has none, so the pictures here show another letter.
- **Symbols** do not come from Windows: `symbols.otf` (11 KB) lies beside the program and is made by `symbols.py` from the vector drawings that the Blood Android app has. No font is installed.

## The released app's store (decision 67)

From the session OLD AND NEW TOGETHER, read by it in the released app at v26.9; not tried here. `%LOCALAPPDATA%\Vulti\store`; since 26.7 a vault lies in `homes\0` or `homes\1`. `core/homes.blood` finds the home (its patch is not on main yet); the names inside differ from the screens' and are a map of this shell's to write. Nothing that the released app laid down is moved, renamed or deleted. Until then the app keeps its own folder.
