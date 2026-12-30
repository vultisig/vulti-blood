# Review: Linux

30 December 2026. vulti-blood `c513f7a1` against `ffa1acf8` (28 December): `linux/`, `checks/linux`, and in vultisig/blood `vulti/cloud-linux-0.0.25` (`cc2f1798`) and `vulti/cloud-linux-png` (`bb982646`) against `vulti/ui-linux` (`027f9d95`). Review only: no code changed.

Everything ran on one Linux x86-64 container with 4 cores and no graphics card, on test vaults. Stand-ins, as before: polkit, logind, NetworkManager, the portal and the notification service. GNOME's keyring is the real one.

Two builds were made: `blood 0.0.23` with the toolkit the repo picks for it (`027f9d95`), and `blood 0.0.25` with the one it picks for that (`6975d555`).

**In short:** the Linux code itself is careful work and nothing that guards a secret got weaker. The problems are around it: a start screen that never stops drawing, a symbol font that no longer builds, and a toolkit branch that does not compile as it is checked out.

## Findings, worst first

### 1. The start screen draws without end
`blood/ui_app/main.blood:220`, `App.home_moves` in `blood/ui_app/screens/motion.blood`; from `fcccac0e`. A shared screen, found here.

While the locked start screen is in front, it asks for every frame (`OrbitFrame`). Medians of 5, software Vulkan driver, start screen:

| | 28 December | main, 0.0.23 | main, 0.0.25 |
|---|---|---|---|
| Start to a usable window, ms | 233 | 229 | 235 |
| CPU used in 5 idle seconds, ms | **10** | **16,000** | **16,130** |
| Memory (RSS), MB | 187 | 192 | 191 |

- That is 3.2 of 4 cores, the same after 60 seconds. It stops when another window has the focus, when minimised, and while the Unlock sheet is open.
- About 305 of the 319 % is the software driver's drawing threads. The other 15 % of a core is everything else, so a PC with a graphics card probably still pays some of that, and for the drawing. Not measured on one.
- The package allows the software driver as the only one ("one that needs no graphics card"), so this is a supported PC.
- **It can't be turned off on Linux.** The screen respects `reduce_motion`, but the Linux host never reports it, in either toolkit.

### 2. The symbol font no longer builds, so there is no clean package from main
`linux/ui_shell/symbols.py`, last block; broken by `fcccac0e`.

The script stops: `the screens name symbols that are not here: creditcard.fill, line.3.horizontal.decrease.circle.fill, minus.circle, number.square, plus.circle, tag.slash`. Its check is right; the shapes are missing from `android/ui_shell/res/drawable`.

With a font made for the screens before that commit (118 symbols) the app runs, and three of the badges on the start screen are plain dots. `windows/ui_shell/symbols.py` reads the same drawings; I did not run it. No gate runs either script.

### 3. The 0.0.25 toolkit does not compile as checked out
`linux/ui_shell/workspace.sh:21` picks `6975d555`. Its `pkg/ui` calls `std.crypto.reserve_wiping`, `wipe_spare`, `trap_wipe_begin` and `trap_wipe_end`, and its own `std` has none of them. The tip of `cloud-linux-png` is the same.

`blood/ui_app/workspace.sh` says to build the std from the toolkit's own checkout, and that build is refused. The functions came back in `cab85ffb`, which only `apple-ui-0.0.25` and `cloud-ui-0.0.25` have. With the std of that commit the app builds and passes what is below. Nothing in `linux/` says so.

### 4. The toolkit's own Linux tests are red
`pkg/ui/linux_shell_tests.blood`, with `cab85ffb`'s std applied locally:

| | Passed | Red |
|---|---|---|
| `027f9d95` (28 December) | 57 of 58 | theme_light, known |
| `6975d555` (the pin) | 60 of 65 | theme_light and 4 more |
| `bb982646` (the tip) | 62 of 66 | theme_light and 3 more |

- `blood_ui_adopt rejects closing...`: its C probe does not compile, `no member named 'compose_mode'` (`a081658d`).
- `Linux host wake pipe drains...`: the test forbids `ti_entered`, which `a386e615` brought back with a use.
- `W1-A: shell_linux.c...`: forbids `__asm__` in `ui_linux.h`, where our wipe has one. From merging upstream's test with our code.
- At the pin alone: `X11 and Linux key repeat classification`.

These look like tests that were not adapted, not like faults in the app. But a suite that is red anyway hides the next real one.

### 5. One damaged frame ends the camera
`linux/ui_shell/on_linux/eye_linux.blood`, `Live.receive`, and `camera_linux_capture.blood`, `read_frame`.

With an MJPEG camera, the first frame that can't be decoded stops the session. I added a test in a copy: half a JPEG, then a whole one. The camera was cancelled and the whole one never read (red, 1 of 1). The existing test "clears its last frame after malformed camera data" expects this behaviour.

USB cameras are known to send a broken frame at the start; I had no camera to try. Packed formats are asked for first, so only cameras or sizes that offer MJPEG alone are hit. Counting it as a miss, as `capture` does for a short frame, would do.

### 6. vault.py was not rerun after the screens changed
25 of 26 on X11 and on Wayland, with both builds; it was 26 of 26. `refused` fails: Esc now empties the Get field and goes back to the start screen, so there is nothing to press Get for again. It reproduces every time.

If that is wanted, the check is out of date. I did not compare it with what the released app does on Esc.

### 7. With 0.0.23, much of the new toolkit work is not in the app
`workspace.sh` picks `027f9d95` for 0.0.23 and quietly cuts out what that toolkit lacks: pasting a picture into Scan, the app's id for Wayland, the input method and Compose fixes, wrapped alignment, one main window raised on a second start. The commit messages read as if these had shipped.

With 0.0.25 the pin is 13 commits behind the tip. Not in any app build: native fractional scale on Wayland, Ctrl shortcuts in other keyboard layouts, the Menu key, the screen reader's line and point fixes, reaping of link openers.

### 8. Two of the camera's four broken copies break code the app does not run
`capture_one`, `FirstFrame`, `read_frame`, `cancel`, `finish` and `scan` are called by tests alone; the app uses `watch_camera` and `Live`. So `camera.sh --broken-handoff` and `--broken-route` prove nothing about the app. `eye_linux_tests.blood` does cover the real path, but has no broken copy.

### 9. Smaller
- `trash_linux.blood`, `move_once`: `renameat2` with NOREPLACE never overwrites, which is better. But a file system without that flag refuses it, and an import that could be put in the Trash before now stays. Read, not run.
- At the toolkit's tip, `system_linux.inc` remembers 16 openers. While 16 are still running, a further link does not open; before, it opened.
- `checks/linux/reminder.py` skips 10 of its 13 checks before ten in the morning and says nothing about it. Run it with `TZ=Asia/Tokyo`, for example.

## Secrets, keys and cryptography

- **No cryptography was touched.** No diff at all in `shell/agreed.blood`, `shell/keyring.blood`, `shell/person.blood`, `shell/session.blood`, `shell/wifi.blood`, `dbus/`, `on_linux/keys_linux.blood` and `on_linux/doors_linux.blood`.
- No wipe was removed in my area. Several were added: jobs that find the queue full, answers that come after the window closed, camera frames, clipboard buffers on X11.
- No test was removed: every test name of 28 December in `linux/` is still there (21 then, 81 now, and 4 in `desktop/`). None of the existing checks in `checks/linux` was loosened.
- The web client is off unless `VB_LINUX_WEB=1`. It takes https alone, gives no credentials and stops at 4 MB.

## What was run

| Check | Result |
|---|---|
| Build, 0.0.23 and 0.0.25, with the helpers | both build; the helpers' 17 tests pass |
| `old_pc.sh`: app, helpers, wgpu | no AVX; an AVX2 build is refused (232,000 instructions) |
| `package-deb.sh`, `package-rpm.sh`, clean Ubuntu 24.04 | 14 of 14, 10 of 10 |
| `vault.py`, X11 and Wayland, both builds | 25 of 26 each time (finding 6) |
| `vault.py never`, X11 and Wayland | 5 of 5 |
| `blood/ui_app/walk.sh`, `blood/ui_app/never.py` (the shared program, 0.0.23) | 489 lines, 0 bad; 3 of 3, the vault gone from memory after 13 s |
| `doors.py`, `once.py` (both builds), `reminder.py` | 11 of 11, 10 of 10, 13 of 13 |
| `services.py`: keyring, plain, wifi, lock, notice, portal | 12, 3, 11, 9, 6 and 24, all pass |
| `keyring_broken.py` | 6 of 6 seen |
| `host.py`, X11 and Wayland, with the address sanitizer | 29 of 29 on `027f9d95`; 37 of 37 on the pin and on the tip |
| `a11y.py` | 25 of 25 on all three |
| `camera.sh` and its four broken copies | 20 of 20; 4 of 4 seen |
| `helper_launch.py` | passes |
| `linux_shell`, `dbus` | 13 of 13, 9 of 9 |
| The Linux workspace's tests by name (Linux, Trash, reminder, desktop, picker, portal) | 79 of 80; the red one expects the words "this Mac" |
| Web client, 0.0.25 | its 3 tests pass |
| **Wi-Fi Join in the app itself** (new, by hand of the test) | shown only with NetworkManager there; right name and password handed over; says "Joined" |

The first parallel runs of `vault.py` and `doors.py` had other failures, from my running them beside each other. Alone they passed.

This container's Ubuntu driver crashes on its own (an AVX512-FP16 instruction that the CPU lacks). The drawing tests and the timings used another build of the same driver.

## Sizes, bytes

| | 28 December | main, 0.0.23 | main, 0.0.25 |
|---|---|---|---|
| App | 16,286,248 | 16,145,768 | 15,972,224 |
| `vulti-mcp` | 146,248 | 145,904 | not compared |
| `vulti-native-host` | 123,296 | 123,016 | not compared |
| `.deb` | 7,604,968 | **7,767,120** | not packed |
| `.rpm` | 7,565,705 | **7,726,353** | not packed |

The app is smaller, but packs worse: compressed alone it went from 5,531,692 to 5,690,104, which is nearly all of the package's 162,152 more. The libraries and the texts are the same. I did not find which code packs worse. The released `.deb` is 80,153,048.

## Re-use

- Good: decoding pictures, turning them and writing to folders now lie once in `desktop/ui_shell`, for Linux and Windows.
- `linux/ui_shell/symbols.py` and `windows/ui_shell/symbols.py` are two copies of one script with small differences. One would do.
- `patches/app-camera-preview.patch` and `patches/ui_shell-camera.patch` change the shared app for Linux alone at build time. They belong in the shared sources, by the turn rule.
- `workspace.sh` edits sources with `sed` depending on what the toolkit has (finding 7). That goes away once one toolkit is chosen.

## Documents

- `reports/linux/` was not touched in two days of work. `rows.tsv`, `plan.md` and `for-the-owner.md` know nothing of the camera, Join in the app, pasted pictures, local dates or the web client.
- `for-the-owner.md`, point 4, is out of date: a window that can't open is now told by a notification, not only in a terminal.
- `linux/` has no README. How to build with 0.0.25 is written nowhere (finding 3).

## Not checked

- A real camera, NetworkManager, polkit, logind or portal; Fedora; a PC without AVX; a real graphics card.
- The whole fast test suite in the Linux workspace: stopped twice without a result, after about 60 and 25 minutes of CPU time. It belongs to the shared screens' review.
- Speed and memory beside the released app: never measured for Linux, so "not slower than the original" is still unproven here.
- Viewing PDF pages, breach checks and opening attachments: still not there on Linux.
- Not read line by line: the generated Wayland protocol files, and `clipboard` code for X11 beyond its diff.
