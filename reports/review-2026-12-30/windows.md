# Review, 30 December 2026: Windows

Looked at: `windows/`, `checks/windows`, `.github/workflows`, from `861861ff` (28 December) to `c513f7a1`, and what main took in while I worked, up to `502a6e27`;
`vulti/cloud-windows-0.0.25` (`65f5328b`) of the fork beside `vulti/ui-windows` (`8dce7591`).

"Real Windows" is GitHub's `windows-2025` (x64) and `windows-11-arm` (arm64). Main itself does not build there (finding 1), so the runs are of main with the mends of
branch `vulti-wip/review-windows` and nothing else.

| Run | What |
|---|---|
| 52696097308 | main `c513f7a1` as it is: red on Linux, no program made |
| 52697766848 | `c513f7a1` with the first two mends, every step, both processors |
| 52698588501 | the same without the mend of the held `roster.json`, the step `never` alone |
| 52699556856, 52702496528, 52703653424 and 52705214058 | the toolkits' own tests |
| 52707179815 | main `502a6e27` with the mends, without the cases and the speed |

## Findings, the worst first

**1. No Windows program could be built by the workflow from 29 December on, and nobody saw to it.** The last run that made programs was mine of 28 December. The run of 29
December (52575458855) and that of 30 December (52699709451) ended red on Linux, before a single Windows step. Three breaks, one behind the other:
- the font of symbols: the screens name six symbols that it had not. Mended on main since (`08315f5d`, `9e3a00d8`);
- `checks/windows/keys/pictures_probe.blood:33`: `hands_win.begin` asks for `app.host.Win32` since the Recycle Bin went to the workers (`c1fab753`), and the probe does
  not give it. One program holds the checks of the keys, the door, the accounts, pictures and the web, so all of them were gone. **Still so on `502a6e27`**;
- `windows/pkg/installer.sh:10` reads the font with `fontTools` (`79e3ad0d`), which the runner's Python has not. **Still so.**

So none of the 45 commits to these folders had run on a real Windows when it was pushed. Their reports say "Linux checks" where that is what ran; that is honest. The mends:
`vulti-wip/review-windows` (three files: the probe, its `build.sh`, one line of the workflow, `PATH`).

**2. The 0.0.25 toolkit that main pins falls on a real Windows, and would at Lock.** `pkg/ui/win/text_win.c:233`, `ui_text_forget`: since 0.0.25 the caches of drawn words grow
as needed (from 32 KB and 4,096 glyphs), and the merge kept our wipe over their greatest size (512 KB and 98,304 glyphs). It writes zeros far past the end. The toolkit's own
test ends with an access violation there, x64 and arm64, at `65f5328b` and `3c1f9dbb`; `8dce7591` passes. Under Wine all of them pass, which is why it was not seen.
In the same place `wipe_scratch` wipes `sizeof(t->shaped)`, and `shaped` is a pointer now: eight bytes. After a secret of 1,500 letters was drawn, 22,232 bytes that are not
zero stayed in it. Growing by `realloc` left old copies too.
Mended on `vultisig/blood`, `vulti/review-windows-0.0.25` (`55f6d229`): the test that fell passes on both processors, and 0 bytes are left. The workflow builds with 0.0.23, which
has neither fault. **Until the mend is taken, no 0.0.25 Windows build should be used.**

**3. Main fails an app test that `c513f7a1` passed**, `desktop_tests.blood:71`, "Paste on the Scan page": when the reading of a pasted picture was given up, the next Paste does
nothing. `App.can_paste_code` (`screens/desktop.blood`, `71f4b90a`) asks `no_panel()`, which I take to be the cause; not proven.
At `c513f7a1` the fast app tests were 655 of 664 (28 December: 571 of 571), with the 0.0.23 toolkit. In the nine, "Clear" lies 44 points over "Site, App or File" at 460 x 600, the smallest
size tested. The same days made the window's least width **320** on every desktop (`main.blood:171`), where the decision is 460 x 600: no test looks at 320 to 460.

**4. The new picture encoders leave the picture in memory.** `windows/ui_shell/pictures_win.blood:52` and `:233`: PNG and JPEG went from WIC to `pkg/image`, WebP in too. In
`pkg/image` there is not one wipe: rows, coefficients and a buffer that grew are freed as they are. Before, each row and the stream were wiped (WIC's own memory never was). A
picture here may be the emergency picture, a card or a scanned code. The first lines of `c/pictures.c` still promise the wipe. By reading; not measured in memory.

**5. Tests that no one runs.** `activation.sh`, `browser-path.sh`, `session.sh`, `extension.sh`, `machines.py`, `camera-preview.sh` and the `*_win_tests.blood` are named by no
script and no workflow. By hand: the six pass, and two that I gave the C file of 28 December (`session.sh`, `browser-path.sh`) fail as they should. Of the Blood tests with
"Windows" in the name 34 of 35 pass on Linux at `c513f7a1`; "Windows WebP imports ..." links only on Windows and so runs nowhere.

**6. The program grew by 11 percent in two days.** `vulti.exe`, x64, v2, same compiler:

| | Bytes |
|---|--:|
| `861861ff` | 19,501,568 |
| `c513f7a1` | 21,475,328 |
| `502a6e27` | 21,741,056 |

By the linker's maps nearly all is the shared app, not Windows: `App` +592 KB, the app's top level +673 KB (partly moved out of `std`, which lost 577 KB), `auto` +334 KB, `Adding` +226 KB,
`sharing` +179 KB, `system` +154 KB, `pkg/image` +154 KB (finding 4), `tidy` +61 KB, new. The installer is 7.45 MB (5.99 on 27 December).

**7. Smaller.**
- `windows/ui_shell/patches/pdf.patch` changes seven shared files with no slack allowed (`patch -F0`), so a change of theirs breaks the Windows build; `733769f7` already
  changed a shared file only so that the patch would fit. `Page { page }` and `Pixels.pages` belong into `blood/ui_shell` with a default.
- `ui_app-desktop.patch`, `ui_shell-join.patch` and `broken-copies-of-desktop.patch` (770 lines) are applied by nothing: the work is in the shared screens. To be deleted.
- Words are now read out of a card's photo by Windows' own reader (`vp_words`). The released desktop app has none (decision 55). It stays on the machine. Never run on a real Windows: no check covers it.
- The shutter makes its PNG on the window's thread: 36 ms for 1280 x 720 here, two frames.
- `reports/windows/plan.md` says 15.2 MB and 5.5 MB and does not know of the pickers on workers, PDF pages, WebP or the reader of words.

## The red item of 28 December: `roster.json` held

**Mended, by `cdb7dd1b`** (`blood/ui_app/core/auto.blood`): while the worker is stuck in a disk call the window no longer opens the roster itself. Real Windows:

| `main/roster.json` held | With it, x64 and arm64 | Without it, x64 / arm64 | 28 December, x64 |
|---|---|---|---|
| Copies of the password in memory | 0, after 14 s | 4, after 110 s / 129 s | 4, after 107 s |
| The program ends | yes | **no** | no |
| The locked home says it | yes | **no** | no |

The new app test fails without the mend too (`full_disk_tests.blood:327`).

`never.sh` is still red, 15 good and 4 bad: with `roster.json` or a slot held there is no half-made file, and the next start does not say that the vault was not saved. The first is what the
check wrongly expects (Windows waits at the opening). The second is a gap: the person is told on the locked home, and not after the program has ended.

## The other checks, `c513f7a1` with the mends

The same on x64 and arm64 unless said.

| | Result | 28 December |
|---|---|---|
| Core cases, 24 parts, two seeds | 3,560,991; 706,267 damaged; 0 traps; 0 wrong | the same |
| Keys, and the port of them | 27 of 27; 27 of 27 | pass |
| Helpers' door; accounts of one PC | 27 of 27; 23 of 23 | the same |
| Pictures, codes, PDF | 17 of 17 | the same |
| A page of the web | **16 of 16** | red: the test's own server. Their mend of it holds (`a7f41f5c`) |
| App scripts | 489 lines, 0 bad | pass |
| Installer | 36 of 36 | 34 |
| Browsers | 14 of 14 | the same |
| Dumps | none of ours; the control leaves one | the same |
| Toolkit 0.0.23 | x64 14 of 14; arm64 hangs in `drops` | the same |
| A login filled by the app itself | red: never began, Windows refuses the firewall rule (error 87) | the same |

Main as it was at `502a6e27`, with the two mends it still needs, gave the same in every step it ran, on both processors: keys, port, door, accounts, pictures, web, scripts, installer, browsers,
the held files (15 good, the same 4 bad), dumps, toolkit. Its cases and its speed were not run again.

## Speed, and x86-64-v2

Beside the Rust, 89 calls:

| | Faster | Middle | 28 December |
|---|--:|--:|---|
| x64, v2 (what is built) | 80 | 0.56 | 82, 0.55 |
| x64, v3 (AVX2) | 84 | 0.45 | 84, 0.44 |
| arm64 | 83 | 0.47 | 84, 0.46 |

No slower than before within a run's noise: the middle row moved by 1 to 2 percent. Slower than the Rust on x64 v2: `newLogin` 1.85, "mail" typed over 1,000 logins 1.31, the list by date 1.28 (28
December: under 1), `HiddenPicture.hide` 1.17, `EmergencyKey.fromPicture` 1.10, and four between 1.00 and 1.03. arm64: also `VaultLog.fromBytes` 1.34 (was 1.39).

**v2 costs 5 percent in the middle row, and most in search**, where it is 2.5 to 3 times v3:

| Typed, 10,000 logins | v2 µs | v3 µs | Rust µs |
|---|--:|--:|--:|
| "a" | 452 | 352 | 1,079 |
| "mail" | 704 | 263 | 700 |
| "amber" | 213 | 79 | 438 |

Under a millisecond in all: nobody feels it. By the bar of "nothing slower than the Rust" it does not hold for "mail". Both could be had by choosing the search's inner loop by the
processor at the start. Session frames 1.98, opening a slot 1.7 to 1.8, sealing one 1.5.

No AVX in the three programs that ship. Their widening of that check (`vzeroall`, `vzeroupper`) is right, and it can fail: 0 places in our v2 library, 139,865 in the v3 one.

## The workflow and decision 68

`.github/workflows/windows.yml` is unchanged since `861861ff`: `contents: read`, no secrets, no signing or publishing, every action pinned by its commit, programs kept one day. It is the
only workflow. My branch changes one line of it (`PATH`).

## The fork: `vulti/cloud-windows-0.0.25`

It holds `vulti/ui-windows` whole: no commit and no line of our C is missing. On top: the caption's words wiped when it is dropped, lines aligned one by one, the menu key,
repeated letters, roles, links, headings and row menus for screen readers. `smoke_uia_win.c` passes on both real machines. Of `smoke_shell_win.c`, with the mend, the first
seven groups pass on both; `drops` then hangs. The 0.0.25 window is hidden from the desktop until its first frame (`shell_win.c:3871`) and the test drags onto it before one, so
the test is the likely fault; not proven. **The ten groups after it, among them the letters and the menu key, have not run on a real Windows.**
Upstream's own `f81cf33e` leaves 5 handles behind in `win32_dcomp`, so that group will be red.

## Cryptography and wipes

In the Windows folders nothing of a primitive, format, derivation, nonce or random source changed; `keys_win.blood`, `accounts_win.blood`, `doors_win.blood` and
`c/shared.c` are untouched. Wipes that went: those of the encoder (finding 4). The rest moved and are there: pickers, clipboard, camera, and what a queue refuses.

## Not checked

- Anything built with 0.0.25 but the toolkit's C. No 0.0.25 `vulti.exe` was made by me.
- By reading only: the workers for the pickers and the Recycle Bin, the camera, the tray, OCR, TIFF and DIB from the clipboard, paging a PDF, the ARM check of the installer.
- A person, a camera, a TPM, Hello, Wi-Fi, Narrator, an input method.
- Whether quitting waits for a backup to a folder on a network that does not answer (`hands_win.blood`, `end` joins its workers).
- The app's own speed on a screen; the slow app tests.
