# Vulti for Windows in Blood: the plan

2026-12-27. Decision 60: the released Windows desktop app is the bar for features and speed. Decision 61: the look is the Blood Mac app's. An EXPERIMENT for test vaults: nothing ships, no cryptographer has read the ports.

**Nothing here has run on Windows.** This machine is Linux. "Under Wine" means Wine 9.0 from Ubuntu, which is another program's idea of Windows: it says that our code links, starts and calls what it should; it says nothing about Windows Hello, a TPM, the clipboard history, real drawing or speed. What needs a real machine: `needs-windows.md`.
The released app says the same of itself: "nothing in platform/windows has run on Windows yet" (`WindowsPlatform.kt`), and its checklist for a real machine (`desktop/PLATFORM-TESTING.md`) has no results in it.

## Where it stands

| | |
|---|---|
| The whole of `blood/ui_app` (screens, core, network, tailcat) as one `vulti.exe` for windows-x64 | **links**, the screens unchanged; 15.2 MB as a development build |
| The app's own scripts without a window (`walk.sh`), under Wine | **489 lines went well, 0 did not** |
| The first window under Wine | **drawn**, by Direct3D 12 and DirectWrite: `screens/first-window-wine.png` |
| The core's cases against the Rust, under Wine | running; `core.md` will hold the counts |
| Keys, Windows Hello, dialogs, the system's events, the helpers' door | stand-ins, as on Linux; see below |
| Installer | not begun |
| arm64 | not begun; the target is upstream's, cross-compile only |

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
| Static library | our fork's (`reports/fork/staticlib.md`). The core's 354 functions build with it |
| `@scrub`, wipes at a fault | our fork's; **on Windows not yet looked at** in the finished code |
| Linking for Windows on Linux | upstream asks for Visual Studio's folders. `windows/pkg/toolchain/` does it with clang, lld, Microsoft's SDK packages and 100 lines of start-up code |
| Window, Direct3D 12, DirectWrite, input methods, DPI for each monitor, UI Automation, hotkeys, keeping out of screen pictures | upstream's `pkg/ui/win`, 9,800 lines of C. Its own smoke test under Wine: 7 of 9 groups pass on the toolkit as it is; the 2 others ask for Windows' fonts and its window manager |

## What the toolkit's Windows host lacks

Branch `vulti/ui-windows`, from the app's pinned `a350b25c`. Not pushed yet.

| Piece | State there | Plan |
|---|---|---|
| Waking the window from another thread | `blood_ui_watch_fd` did nothing | **done**: an event of the kernel's, no polling. Under Wine: signalled at 150 ms, heard at 152 |
| Copying a secret | refused | **done**: the released app's three formats, gone after its time unless something else was copied, and at the program's end; the block is wiped |
| Symbols | Apple's names give a dot | the shapes that Android has (`symbols.py`), drawn by the host |
| Dark or light, reduced motion, idle time | not told to the app | next: the registry, `SPI_GETCLIENTAREAANIMATION`, `GetLastInputInfo` |
| Files dropped on the window; a file dragged out | none | `IDropTarget`, `IDropSource` |
| Menus at a point, a menu bar | none | the screens draw their own menus. The bar's keys (Ctrl+N, F, L, comma) in the app |
| A revealed secret in the renderer's caches | as on Android: not looked at | before any real vault |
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
| Dialogs | `FileDialog`, Swing's folder chooser | the toolkit's `IFileOpenDialog`, `IFileSaveDialog` |
| Links | `ShellExecute` after a check of the target | the same |
| Reminder | a tray message | the same |
| Helpers' door | AF_UNIX socket in `%LOCALAPPDATA%\Vulti`, the caller checked by its process and file | the same |
| Browsers | five registry keys and two manifest files | the same |
| Accounts on one PC | `C:\Users\Public\Vulti` with its own rights | the same |
| Camera, codes and text in pictures | Media Foundation; ZXing | Media Foundation; the packages session's ports |
| Wi-Fi Join | WLAN API | the same |
| Random bytes | the Rust's `getrandom` 0.4.3: `ProcessPrng` | the same call (`c/posix.c`), since Windows has no `getentropy`. **For the cryptographer to see** |
| No dumps (decision 63) | nothing | the program tells Windows' error reporting to leave it out |

## The installer

The released one is jpackage's: an MSI and an EXE, for one user, into `%LOCALAPPDATA%\Programs\Vulti`, with a Start-menu entry and a shortcut, data apart in `%LOCALAPPDATA%\Vulti` and never touched. Here: an MSI by `wixl` or an EXE by NSIS, both of which run on Linux; one program of some 7 MB in place of a Java runtime. Tried under Wine: install, again, over an older one, remove, data still there.
**No signing without the owner.** Unsigned, SmartScreen warns each person who downloads it. A certificate is the owner's to buy.

## For the owners of `core/` and `ui_shell`

Nothing there was changed. The Windows workspace replaces these on its way; a seam would be cleaner:
- `std.os.save_atomic`, `std.os.rmdir` and `std.os.fchmod` do not exist on Windows (six calls in `core/`): `app.win` stands in.
- `ui_shell.bell` is a pair of files; on Windows it is an event, reached by a service of its own. Every function that is given `std.os.Libc` is given that service too, by a script.

## Order

1. Done: tools, links, walks, first window, core's cases.
2. The toolkit: appearance, idle, symbols, drops. The app: keys, Hello, lock, dialogs, reminder, settings.
3. The installer. Then the helpers' door, browsers, accounts, camera, Wi-Fi.
4. The table of rows, each with how it was seen; the released app beside it needs a real Windows.
5. arm64.
