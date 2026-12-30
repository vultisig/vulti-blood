# Stand-ins, test doors, lab names and debug switches, by platform

2026-12-30, by reading main a7e2fda2 with `vulti-wip/review-secure`. The marks were looked for in one program that was built: the
Linux walk program (0.0.23, `--symbols`), and the two Linux helpers. No app for a Mac, iPhone, Android or Windows was built or searched here.
**Reached**: a person's build has it and something outside the source can turn it on.

## In the shared program (`blood/ui_app/main.blood`)

| What | Where | Mark in a built program | Reached |
|---|---|---|---|
| Tests' driver: `walk FOLDER SCRIPT...`, `window FOLDER`, `plain FILE`, `qr`, with software keys that lie open in `FOLDER/test-key` | `main.blood:280-345`, keys `:15-33` | `walk FOLDER`, `test-key` | **Linux, Windows: yes**, by the command line. Mac: left out by the linker (`app.sh`, `keys/no_driver.c`) |
| What the driver reads: `VULTI_NAME`, `VULTI_NET`, `VULTI_KIND`, `VULTI_PORT`, `VULTI_AREA`, `VULTI_ROOTS` (other certificate roots), `VULTI_LINK` (a folder in place of the network), `VULTI_XFER`, `VULTI_TIMES`, `VULTI_STOPS`, `VULTI_STAMPS`, `VULTI_THREADS` | `main.blood:54-60, 309-340` | each name | with the driver alone |
| `VULTI_WORDS`, `VULTI_LANGUAGE`: the words come from another folder | `main.blood:38-39` | each name | **yes, the real app too, on every desktop** |
| `VULTI_DARK` | `main.blood:187` | the name | yes, harmless |
| `Tray`: a picture `drop.png` in the app's folder is taken as dropped | `core/device.blood:438` | `drop.png` | **Windows: yes** (`windows/ui_shell/real_app.blood:73`) |
| The network's identity in a plain file | `core/net_identity.blood:53-67` | `org.vulti.blood.test` | with the driver, and the iPhone's before `enclave.py`; the real apps have a store each, below |
| Test Bonjour service | `core/way_out.blood:10` | `_vbuitest._tcp` | with the driver alone |

## In Blood's toolkit and runtime

| What | Where | Mark | Reached |
|---|---|---|---|
| `--headless-render FILE`: the window is drawn without being shown and saved as a PNG, past the protection against screenshots; `--headless-daemon`, `--frames N` with it | `pkg/ui/linux/shell_linux.c`, `mac/shell_mac.m`, `win/shell_win.c` | the words (UTF-16 on Windows) | a release build: **no**, by reading: `in_release/by_words.blood` ends the program when words are said to it, and Linux lets one through, `--remind` or an `otpauth:` link. A test build: `window FOLDER --headless-render FILE`, not tried. To be compiled out of the toolkit's release build |
| The runtime's and the toolkit's environment variables | `reports/secure/environment.md` | their names, once they are compiled out | test builds: yes. Release builds: taken away before the runtime looks (`blood/ui_app/in_release/no_switches.c`) |

## By platform

**Mac.** The driver is a second program (`app.sh --driver`); one for people has neither `walk FOLDER` nor `vulti_app_driver`.
The bundle still names the test service (`mac/ui-shell/bundle.sh:146`). Names are the experiment's: `org.vulti.blood.screens`
(`core/own_name.blood:9-16`), `org.vulti.blood.lab` in `on_mac/real_app.blood:108` and `bundle.sh:102`. The build named
`org.vulti.blood.restoremac` lets its window be recorded (`own_name.blood:34`): no build for people may have that name.
`keys/TestGroup.h` carries the quick key of the two experiments over: for people it is dead code.

**iPhone.** `main` builds the simulator's app; `build.sh device` turns it into the phone's by some thirty text replacements
(`enclave.py`, chosen by `VB_ENCLAVE=1`). What a proper switch has to choose in source:

| Of | Simulator's | Phone's |
|---|---|---|
| Keys | `soft(folder)`, `app.device.Soft`, `Guarded` (`entry.blood:78`) | `app.device_keys.All`, `Real` over the Secure Enclave, `PhoneTouch` |
| Identity of the network | `Paper` | the keychain, `phone_store()` |
| Files | `app.device.Folder` | `app.places.Selected`, the app group |
| `script` as the sixth line of the start, and `scripted` in `Kept` (about 20 places) | there | gone; the sixth line is the group's folder |
| `drive.m`, `VB_SCRIPT`, `VB_NO_COVER` | `-DVB_DRIVE` (`build.sh:12`) | not compiled |

The settings page says "Lab" before the version (`main.m:359`). Left in the phone's build: one `getenv("VB_SCRIPT")` outside `#ifdef VB_DRIVE` (`main.m:382`), which only skips the welcome page: **reached**
by whoever starts the app from Xcode, no one else. `TestGroup.h` (`main.m:5`). The Face ID text speaks of "your test vault" (`build.sh:88`).
A gate can look for `test-key`, `VB_SCRIPT`, `drive: ` and `org.vulti.blood.test`: none may be there.

**Android.** No environment and no command line. By the build alone: `TEST_KEYS=1` (keys in the open, `emulator/keys/DeviceKeys.java`, file
`test-key`), `TEST_BROWSER`, `EMULATOR`, `APP_ID`; `apk.sh --sideload` refuses all four and checks that the package is not debuggable.
**Without `--sideload` the package is debuggable** (`apk.sh:52`), and a debuggable one lets the screen be recorded (`Main.java:27`,
`FillActivity.java:32`): on purpose, for tests, and so no build for people. **Reached:** a file `local-only` in the app's own folder moves it to the tests' network and
switches the relay off (`phone.blood:703`); who can write there needs a debuggable build or root. Marks: `application-debuggable` in `aapt2 dump badging`; `test-key` in `classes.dex`.

**Windows.** `VULTI_TEST_KEYS=1` in the environment starts the real app with software keys in a file and asks nobody
(`real_app.blood:45`); with it, `VULTI_TEST_CAMERA` is a picture in place of the camera (`c/camera.c:153-165`, UTF-16 in the program).
**Reached**: it opens no vault made with real keys, but a vault made while it is set lies open. Out of a build for people. Also the driver and `Tray`, above.

**Linux.** The driver, above. The packages are built of that same program (`linux/pkg/build.sh`). `VULTI_RESOURCES`: another folder of words and signs
when none is installed (`host_linux.blood:31`).

**Helpers** (`vulti-mcp`, `vulti-native-host`; all three desktops). `IN_THE_APP` is a constant that the build script changes by `sed` and then checks;
with it false they go where `VULTI_AGENT_SOCKET`, `VULTI_BROWSER_SOCKET` and `VULTI_HELPER_OPEN` say. In the Linux app's helpers
`VULTI_HELPER_OPEN` is gone; the other two names are still there, in a sentence of the message that says they are not set.
A gate should look for `VULTI_HELPER_OPEN`.

**Watch, Wear.** `watch/apple-preview` and `watch/wear-preview` draw fixtures and hold no vault: they are not to be shipped. The watch apps on the core were not read.

**Web demo.** Stand-ins by design (`web-demo/blood/web/stand_ins.blood`): invented data, no vault.

**Extensions.** `mac/ui-shell/extensions/fill/fill_stand.blood` reads `VULTI_STAND`; the build uses `fill_stock_mac.blood` in its place. Mark: `VULTI_STAND`.

## A trap's text

It has values in it (an index, a length). Hosts say its kind alone since `e3221d05` on `vulti-wip/review-secure` (Android, iOS);
`checks/crash/no-messages.py` looks for it. The toolkit's own hosts said it in 9 places (mended on branch `vulti/trap-kind-0.0.25`).
A program (Linux, Windows) prints it itself to standard error, and `blood trap: ` is in every one: no mark for a gate. The Linux app sends its
standard error nowhere unless a terminal shows it. So do its two helpers, whose exit
code 101 says that it was a trap (`checks/linux/dumps.py --quiet`). **Open: Windows**, the app's and the helpers' standard error.

## The network's identity

`tailcat.identity`: a node's private key and a pre-shared key. In each platform's own store, never in the open:

| | Where | Seen |
|---|---|---|
| Apple | the keychain | on a Mac |
| Linux | the system's keyring (`identity_linux.blood`) | `checks/linux/identity.py`, a stand-in for the keyring; not a real one |
| Windows | a file that DPAPI seals for this account | the Windows session's, on `vulti-wip/windows-production`: run on Windows x64 and arm64, without a relay |
| Android | a file sealed by a key of the keystore (`DeviceKeys.java`, `network`) | `tests/network.sh`, a keystore made up on the JDK; not a phone, and the library not linked (no NDK here) |

A file from an earlier build of ours goes in at the first start, and only then is it unlinked (`net_identity.begin`; what lay on the disk may still be in
its free blocks). `net_identity.Paper`, the plain file, stays for programs of test vaults: `blood/ui_app/main.blood`, and iOS before `enclave.py`.
