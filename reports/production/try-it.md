# Try it: a build of every app and extension, for test vaults

2026-12-30, first version, with holes (decision 78). Kept by the release session from what each platform session
sends. **Test vaults only**; these are separate apps (decision 73) that call themselves an experiment; nothing is
signed for distribution. **A row is filled only when somebody installed that very build and opened a test vault
with it**: who, where, when. Today six rows are filled in part, each by scripts and none by a person (the wasm app, Linux amd64, Windows, Android on an x86-64 emulator, Wear on an emulator, the extensions' try zip); for the others: the commands below make the packages (those marked *built*
were made here, twice, with the same bytes), but nobody has installed one of them and opened a vault.

Before any command, once (the names of the test builds; none is the released app's):

    export VB_REHEARSAL=1 VULTI_APP_NAME="Vulti Blood" VULTI_BUNDLE_ID=org.vulti.blood VULTI_HOST_NAME=com.vulti.blood.host
    export VULTI_ANDROID_ID=org.vulti.blood VULTI_CHROME_ID=- VULTI_EDGE_ID=- VULTI_TEAM=<the team the Mac signs test builds with>

and a compiler with its toolkit as `release/README.md` says. The commands are on branch `vulti-wip/release-2`
(not on main yet). Each ends with a check; today it ends red where a platform still keeps the network identity
in a plain file, which does not stop a try with a test vault.

| What | The command, and what comes out | Installed and a test vault opened? | Missing |
|---|---|---|---|
| Linux .deb, .rpm, amd64 | `sh release/build.sh linux-amd64 OUT` → `OUT/*.deb`, `OUT/*.rpm`. *Built.* | **yes, a test build by hand, by scripts**: the Linux session, 2026-12-30 about 13:30 UTC, a clean Ubuntu 24.04 (debootstrap, a chroot in a cloud container, x86-64): .deb installed, again, removed, purged 15 of 15; .rpm 13 of 13 (rpm on that Ubuntu, `--nodeps`); the installed app made a new test vault, locked, unlocked, added, restarted, found, edited, on X11 and Wayland (29 of 29 each). vulti-blood 27.0-1 from `vulti-wip/linux-2` 16eee985, Blood 0.0.27 f26e8fb6; .deb `dce43f7a…c6fb`, .rpm `1f9aa6e9…7068` | not that very build by `release/build.sh` (built with the two Linux scripts by hand, the back end by clang, not the pinned libLLVM); no Fedora; screen, keyring and Vulkan driver from outside the chroot; no graphics card, no real polkit; a person |
| Linux arm64 | on `vulti-wip/linux-2`: `linux/pkg/arm64.sh`, then `ARCH=arm64` builds (`linux/README.md`); not yet behind `release/build.sh linux-arm64` | no | an arm64 machine: **the owner's, or a rented one**; nothing arm64 has been started anywhere |
| Windows EXE and MSI, x64 and arm64 | `sh release/build.sh windows-x64 OUT`, `windows-arm64` → `OUT/*-setup.exe` and, with `VULTI_WINDOWS_UPGRADE_CODE=<a GUID>`, the `.msi` beside it. *Built* as unsigned rehearsals on the proposed pins (compiler 565f42c7, toolkit 7877893d) from `vulti-wip/windows-0.0.27` be541d788: here and on the workflow's machine the same bytes, all four (x64 EXE `05a36e60…a835fc`, x64 MSI `14221a4b…387740`, arm64 EXE `4d5a0bb6…7724cc`, arm64 MSI `e54ad075…05fcec`); the check finds 0 of 42 | **by scripts on the workflow's real Windows, x64 and arm64, no person**: the Windows session, 2026-12-30, run 52843577854, every step green. The TEST build installed from the EXE and from the MSI and walked by its window: 58 of 58 on both processors. The RELEASE build: 11 of 11 up to the Windows Hello page; **it makes no vault without Hello, so no release build has held a vault yet**. Also there: the core against the Rust, 3,560,991 cases each, 0 wrong; MSI 48, EXE 44, scripts 489, filled login 8, door 27, browsers 14 | TPM and Windows Hello: **a real PC, the owner's**; main's 2c0d0c6f5 is not in that run (merged at d28004047, whose run was not finished); figures in `reports/production/windows.md` on `vulti-wip/windows-report` |
| Android APK, arm64 | `sh release/build.sh android OUT` → `OUT/*.apk` (unsigned: sign with a test key, `apksigner sign --ks …`, then `adb install`). *Built* (branch `vulti-wip/release-android-2`). Beside it the Android session's own package, handed to the owner for the Pixel (Mac queue 117): `org.vulti.blood.try` 26.46 (4422), `8bd6ffde…322c`, from `android-production` ff0884b7e, compiler eb60a19b, toolkit d8f45f35 | **no**: never started by anyone here | an arm64 phone: **the owner's**; the emulator here is x86-64 |
| Android APK, x86-64 | none for people. A test build made by hand from the same tree for android-x64, with iroh's relay address changed to a relay on the machine | **by scripts, no person, on an emulator**: the Android session, 2026-12-30 18:15 to 19:14 UTC, Google's Android 14 image (x86-64, software keystore, no KVM, airplane mode): a vault made on three devices with two Linux apps by iroh, a login, Lock, unlocked by a Linux app's scan, the login arrived there, the app ended and started, Get with the PIN. AutoFill on the same emulator: a test app's form filled from the locked vault with the PIN | a package for people; a real browser; a passkey; details in `reports/production/android-app.md`. iroh for Android is on `android-production`, not on main |
| Wear OS | `sh release/build.sh wear OUT` → `watch-unsigned.apk`, `.aab` (the Wear session's `wear/release.sh`, branch `vulti-wip/wear-production`) | **by scripts on an emulator, no person, no real watch**: the Wear session, 2026-12-30. The package for people: org.vulti.blood "Vulti Blood" 26.46 (4421), arm64-v8a, unsigned, core source 28fb4b46, compiler eb60a19b (the candidate 565f42c7 gives the same core library, byte for byte), C and link by the NDK's clang-21; APK 4,134,971 bytes `37688c43…e3a1a4`, AAB 4,677,284 bytes `42b0194d…f8e0e7`; built twice, the same bytes; `wear/release.sh` ends 0 on it; in the Wear session's container only. In Google's Wear OS emulator it installs, starts and says "No wrist sensor", as the released app does on any emulator. Its emulator twin, the same sources and library built debuggable: 16 of 16 with a second emulator as the phone over virtual Bluetooth (paired, a one-time code, the vault and the decoy opened, the core changed from Rust to Blood and back twice while helping, the stop heard) | a real watch and phone: **the owner's**; the phone side was a test app with the released engine, not the Blood phone app; the join failed four times at the released 15 s limit (the emulated watch needs about 16 s); the notices; a 32-bit build |
| The wasm app | `sh release/build.sh wasm OUT` → one zip of the full app (vaults stay in the browser; it installs and opens without a network); unpack and serve from localhost. *Built* (branch `vulti-wip/wasm`, 64757a47; twice, the same bytes; check 0 of 28 files) | **yes, by a script, not a person**: the wasm session, 2026-12-30 13:39 UTC, Linux x86-64, on the unpacked archive with a server of its own: Chromium 159.0.8154.112 (14 checks, and two long walks of 30 and 21) and Firefox 162.0.2 (13), 0 bad. Step 4 holds: a new vault, a login, the tab closed, the server stopped, opened again, unlocked, the login found. Package `dd5b7473…1840` (Blood 0.0.23, libLLVM 20.1, a rehearsal) | a person; a real install; https; Safari, Edge, a phone's browser. The vault and the device's keys lie in the browser's profile: a copied profile has the keys (the page says so) |
| Chrome, Edge, Firefox extensions | `VULTI_CHROME_ID=- VULTI_EDGE_ID=- sh release/build.sh extensions OUT` → two zips, an .xpi and `…-try-….zip` (with the app's own key, to load unpacked). *Built* from `blood/ext/browser` on main 2743efe2 (until then the script packed the released extension): "Vulti Blood" 26.46.4421, host `com.vulti.blood.host`, 23 files each; twice from two clean checkouts, the same bytes (chrome = edge `a8b01da6…530989`, firefox `2d2af1c0…233f18`, try `1c3873e9…ec2d10`); the check finds 0 of 40. In the release session's container only. Load unpacked (Chrome, Edge) or as a temporary add-on (Firefox) | **by scripts, no person**: the extensions session, 2026-12-30 about 19:00 UTC, Linux x86-64 in the cloud; it built the four files itself from a clean checkout of 2743efe2 (the same sums) and loaded the try zip (`1c3873e9…`) unpacked beside the test app of `checks/ext/chrome` built at that commit, not an installed package: Chromium 174 of 174, Edge 159.0.4402.72 174 of 174, the vault locked 122 of 122 and two vaults 12 of 12 (Chromium). **Not loaded**: the chrome and edge zips (without a store's id the app refuses them unpacked, as meant) and the .xpi. A small change to the extension is on its way to main: these bytes will change once more | a desktop app built with the same host name beside it; the extensions session |
| Safari extension | inside the Mac app | no | the Mac row |
| Mac app (.app, .dmg) | on a Mac: `sh release/build.sh mac OUT` (asked of the Mac agent: queue 112) | no | the script and a run, on the Mac; a provisioning profile for AutoFill: **the owner's** |
| iPhone app | on a Mac: `sh release/build.sh ios OUT` → an Xcode project to run on a phone (queue 13) | no | the script; **the owner's phone and a development profile** |
| Apple Watch | none | no | the watch app in the iPhone project (shell session's branch); the arm64_32 slice; **a watch** |
| AutoFill on Mac | with the Mac app | no | the profile above |
| AutoFill on iPhone | with the iPhone app | no | the phone above |
| AutoFill on Android | with the APK | no | a phone, or the emulator once an x86-64 build exists |

## Half a page of steps, the same for every row

1. Build with the command; take the file from `OUT` (not from `OUT/work`).
2. Install it the system's way: `sudo apt install ./x.deb` / `sudo dnf install ./x.rpm`; run the `-setup.exe`;
   `adb install x.apk`; open the `.dmg` and drag; in Xcode, Run on the phone.
3. Start "Vulti Blood". Make a new vault with made-up logins.
   Never a real vault: no cryptographer has reviewed this.
4. Lock, unlock, add a login, close and open the app, find the login again.
5. Write into this page's row: who, which machine, the date, the package's SHA-256 from `OUT/SHA256SUMS`.

## Known limits

- **From builds of main d8705d51 on (backup D, decisions 81 and 83).** Do not open a new one-device vault with an older
  build, or with the released app, on the same device. An older build drops what the vault's backups need. Vulti
  notices the next time you open the vault and asks you to make a new key; backups made by the older build in between
  cannot be opened on a new device.
  (The core session, run with today's Blood core. The upgrade session ran the released engines 26.6 to 26.9 on such a
  vault over the desktop store on Linux: they drop the data as said, and Vulti put it back by itself from the decoy's
  copy, 4 of 4. A released version that rewrites both copies was not run, and the released Mac app itself was read
  from its source, not run: so the line stays on the safe side. No package in the table above is of d8705d51 or later
  yet.)

## Seeing iroh work (the iroh session; done by nobody with an installed package yet)

It is in a build only where the app has it: Linux once `vulti-wip/iroh-on` is on main; Mac with `vulti-wip/iroh-mac`
(never run on a Mac); not yet in Android, Windows, iPhone or AutoFill; never in the watches.

1. Settings, "On trial": the switch "Use iroh as well as tailcat" is on; under it two lines, "iroh: first 0, also
   connected 0, too slow 0, failed 0" and the same for tailcat.
2. Two devices with one test vault on two networks (one on Wi-Fi, one on a phone's hotspot). Unlock one with the
   other's code.
3. On the device that scanned, "first" has gone up by one for iroh or for tailcat; either is right. iroh only ever
   saying "failed" or "too slow" is worth a report.
4. Turn the switch off, close and open the app, repeat step 2: it works by tailcat and the counts stay.
iroh goes by its public relays only so far, so a large file may be slower than with the released app.

## Rows that cannot be filled without the owner

A real arm64 Android phone; a Wear watch; an iPhone and an Apple Watch with a development profile; a Mac
provisioning profile for the AutoFill extension; a Windows 11 PC with TPM and Hello; an arm64 Linux machine.
