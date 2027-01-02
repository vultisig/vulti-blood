# Store rules (2026-12-30)

What stands between the Blood apps and each store or download channel, apart from signing and upload (the owner's).
Read at main `cfcb2e7f`. The released app, `vultisig/vulti` at `b0b518aa`, was cloned read-only as the pattern; the
toolkit and `std` were read from `vultisig/blood` at the pins the build scripts name (`f29d7ce1`, `b403ece4`, `70cbb1b1`,
`027f9d95`, `bb982646`).

**How.** This machine is Linux x86-64. Sections 1 to 3 are **by reading** build, link and packaging scripts, manifests
and plists: no Apple, Android or Windows program was built, signed, installed or run, and no store tool (Xcode
validation, Play pre-launch, lintian, the Windows App Certification Kit) was run. Section 4 says what was built and
searched. Nothing was registered, signed, uploaded or published. "GREEN" below means "the file says so", not "a store
accepted it".

**On `vulti-wip/review-store`** (not on main; no packaging script was changed, none could be run here):

- `NOTICE`, a new `THIRD-PARTY-NOTICES.md`, `checks/notices/check.sh` (on main: `missing=47`, exit 1; on the branch:
  `files=7 origins=38 texts=8 missing=0`).
- `apple-store/`: `PrivacyInfo.xcprivacy` from the calls really made, the usage strings in the released app's words
  and ten translations (22 files), and `check.sh` (a broken copy of the manifest: 1 fault). Files only: wired into no
  build, tried on no Mac.
- A page of the app's own, "Open-source components", made from `THIRD-PARTY-NOTICES.md`
  (`blood/ui_app/components.py`, `core/components.blood`) and put in the place of the site's in `app.help.read`,
  with a test. Run here with Blood 0.0.22 and the toolkit pin `e83a66ea` (`blood test app -k ...` in a workspace of
  `blood/ui_app/workspace.sh`): the new test and the changed one, `tests/d_settings_tests.blood:18` (three subjects
  become four), **fail with main's `help.blood` (2 of 2, `3 != 4`) and pass with the branch's (2 of 2)**. Of the 64
  tests whose names hold help, Help, Docs, Settings or components, 29 ran and passed and **35 were refused by this
  compiler** in files the branch does not touch (`screens/look.blood:383`, `screens/way_in.blood:690`,
  `core/cosigners.blood:117`, `pkg/ui/rich.blood:922`); they were not run on main for comparison, nor with 0.0.25.
  Not looked at on any screen: how its long tables draw on a phone. With no network and no kept `help.json` there
  is no Docs list, so no page either.

**Since (31 December, `notices.md`)**: gaps 1 to 3 are mended for Mac, iPhone, watch and wasm on `vulti-wip/linked-notices`, by files made in the build; no Mac has run it yet.

## The worst gaps

1. **Notices.** `NOTICE` on main names six things. No package but the web demo and the Linux one carries any
   third-party text, and no app shows one (section 1).
2. **The app's "Open-source components" page is the released app's**: help comes from `vulti.org/help.json`
   (`blood/ui_app/core/help.blood:5`), which lists the Rust core, UniFFI and JNA and links the released
   `licences.txt`. For a Blood build that is untrue and incomplete.
3. **Apple: no privacy manifest** in `ios/` or `mac/`, and three required-reason categories are really called.
4. **Apple: no export-compliance key**; one usage string missing; strings say "test vault"; none are translated.
5. **Android: TalkBack sees one opaque view**; and the toolkit announces radio buttons, links, tabs and menu items
   as buttons, check boxes as switches.
6. **Play: no bundle (AAB)**; the default build is debuggable; version code 1.
7. **Apple Watch: no arm64_32 slice**; its companion is the released Swift iPhone app renamed.
8. **Dumps (decision 63)** are not switched off on Linux or Android, nor in the Windows helpers.
9. **Lab identity** in what would be submitted (names, team id, `TestGroup.h`, a script door, hand-written versions).
10. **Parity**: Mac has no App Sandbox (as released: download only); Linux is x86-64 only and registers no browser
    host; Windows has no MSI and nothing for SmartScreen; no screen reader was ever run on a device, on any platform.

## 1. Licences: what a build contains

Found from: `blood/ui_app/workspace.sh:33-60`, `ios/ui_shell/workspace.sh:12`, `ios/ui_shell/build.sh`,
`ios/ext/build.sh`, `mac/ui-shell/bundle.sh`, `mac/ext/plugins.sh`, `watch/project.py`, `android/ui_shell/apk.sh:43-74`,
`android/ui_shell/toolkit.sh:13`, `android/ui_shell/symbols.py`, `wear/app.sh`, `linux/ui_shell/workspace.sh:19-21`,
`linux/pkg/build.sh`, `linux/pkg/notices.py`, `linux/ui_shell/symbols.py`, `windows/pkg/installer.sh`,
`windows/pkg/installer.nsi`, `checks/windows/runner-build.sh`, `web-demo/build.sh`.

"Closed build" = may it ship in a store build without giving source: yes for every row (MIT, BSD, Apache-2.0,
Unicode-3.0, HPND, zlib; MPL-2.0 for unchanged data with a pointer to its source). Nothing GPL or LGPL-only is linked;
JNA in the Wear repack is taken under Apache-2.0. "Named" = in `NOTICE` on main / on the branch.

| Piece | In | Licence | Text in our tree | Named: main / branch | A package ships the text |
|---|---|---|---|---|---|
| Blood runtime, `std`, packages `abi ui gpu color motion image objc cbor verify`; the toolkit's C, Objective-C, Java, JS, shaders | every app | MIT, © 2026 Anomaly | only `blood/net/tls/LICENSE`, `web-demo/page/LICENSES.txt` | no / yes | web demo yes; Linux a pointer only (`linux/pkg/files/copyright:3`); others no |
| Inside Blood: Unicode tables; deflate planner after Zstandard and libdeflate; FDLIBM coefficients; Żmij and Dragonbox; image-rs filters; musl maths (wasm only) | every app (which functions a build reaches: not traced) | Unicode-3.0, BSD, MIT, FDLIBM, Apache-2.0 WITH LLVM-exception | none | no / yes | no |
| Wayland protocol stubs in the toolkit: xdg-shell, xdg-decoration, cursor-shape, xdg-activation, fractional-scale, viewporter (MIT); wlr-layer-shell, text-input-v3 (HPND) | Linux | as said | none (headers kept in the fork) | no / yes | no |
| `blood/net/iroh`: bquic, biroh, iroh | no app yet (no app package depends on it); every app once decision 66 lands | MIT | yes, five files | no / yes | no |
| `blood/net/tls` | every app | MIT | yes | yes / yes | no |
| Public Suffix List | every app, web demo | MPL-2.0 | no (link) | yes / yes | no |
| Let's Encrypt roots as Tailscale's | every app | BSD-3-Clause | no | yes / yes | no |
| Material Icons: 148 `res/drawable/symbol_*.xml` (from the released `Icons.kt`, `android/ui_shell/symbols.py:4`), and `symbols.otf` made from them | Android; Linux, Windows | Apache-2.0 | no | no / yes | no |
| wgpu-native v29.0.1.1 and its crates | Linux | MIT or Apache-2.0 and others | `linux/pkg/files/copyright` (2,220 lines) | no / yes | yes |
| NSIS 3.09 stub and LZMA unpacker | Windows installer | zlib/libpng; CPL-1.0 with exception | no | no / yes (link) | no |
| The released app's extension folder, words in 11 languages, extension strings | Windows installer; Mac, iPhone bundles | Apache-2.0 (same authors) | `LICENSE` | no / yes | Windows: `LICENSE.txt` |
| The released watch APK (Compose, Material 3, Kotlin, JNA 5.17.0 + `libjnidispatch.so`) with one library exchanged | Wear (`wear/app.sh`) | Apache-2.0 (JNA by choice) | no | no / yes | no |
| The released Swift watch app | Apple Watch (`watch/project.py`) | Apache-2.0 (same authors) | `LICENSE` | - | - |
| compiler-rt builtins (`libclang_rt.osx.a`, `mac/ui-shell/link/clang:19`) | Mac, iPhone | Apache-2.0 WITH LLVM-exception (no notice needed in object form) | - | - | - |
| Originals the ports were written after: RustCrypto, libcrux, curve25519-dalek, frost; tailcat, Tailscale, wireguard-go, gVisor, x/crypto; ZXing; ONNX Runtime; JmDNS; dbus-java | every app, as Blood | MIT, Apache-2.0, BSD-3-Clause | no | no / yes | no |
| BIP-39 English list (same SHA-256 as bitcoin/bips `bip-0039/english.txt`, `2f5eed53…`; the BIP says "License: MIT"; read 30 December) | every app | MIT | words in `THIRD-PARTY-NOTICES.md` (branch) | no / yes | no |
| Fonts | none shipped (CoreText, DirectWrite, fontconfig, Android `Typeface`) | - | - | - | - |
| System libraries, dynamic (glibc, libdbus-1, wayland, xcb, xkbcommon, harfbuzz, fontconfig, freetype, Vulkan; UCRT; bionic) | not contained | - | - | - | - |
| Not in any build: AndroidX, Kotlin, JNA, CameraX, ONNX Runtime, PaddleOCR models, `libc++_shared` (phone APK: `apk.sh:43-45`, `android/ui_shell/package.blood:15`); Rust, Go, tailcat, iroh binaries (Apple) | - | - | - | - | - |

Per platform, "shows the notices as the released app does" (released: Docs, "Open-source components", a link to
`licences.txt`; the Windows and Linux packages carry the file):

| Platform | Carries notices | Shows notices |
|---|---|---|
| Mac, iPhone, watch | RED: nothing in the bundle (`bundle.sh:79-91`, `ios/ui_shell/build.sh:59-110`) | RED: the released page (gap 2) |
| Android, Wear | RED: nothing in `assets/` (`apk.sh:72`) | RED |
| Windows | RED: own `LICENSE.txt` only (`installer.nsi:125`) | RED |
| Linux | part: `/usr/share/doc/vulti-blood/copyright` has wgpu-native; Blood by pointer; nothing else (`build.sh:37`) | RED |
| Extensions | the released files; no third-party code in them | - |
| Web demo | part: `LICENSES.txt` has Blood's MIT; not Unicode, PSL, musl, the ports' originals | RED: `help.json` is the released one |

Owed after the branch: carry `THIRD-PARTY-NOTICES.md` in each package (one line each in `linux/pkg/build.sh`,
`installer.nsi`, `bundle.sh`, `ios/ui_shell/build.sh`, `apk.sh`, `web-demo/build.sh`); a page of the app's own that
shows it; NOTICE files of ZXing, PaddleOCR and gVisor; copyright lines read from JNA and JmDNS; NSIS's text. Settled since: the BIP-39 list is MIT
(above); decision 74 gives the copyright holder and the export answer, written into `apple-store/*/keys.plist`. The fork's own notice file calls text-input-v3 MIT and omits fractional-scale and viewporter.

## 2. Per store

### 2a. Notices and privacy manifest in the bundles

On main since 4442 (6abd2931, `vulti-wip/linked-notices`): `reports/production/notices.md`. No Mac has built it: red until one has.
`vulti-wip/apple-notices` was a second answer to the same task and is not landed.

### Apple (iPhone, extensions, Mac, watch)

| | Line | Rests on |
|---|---|---|
| RED until landed and built on a Mac | Mended on main in 4442, see section 2a. Before: no `PrivacyInfo.xcprivacy`; no script copies one into app or extension | `git ls-files` (0); `ios/ui_shell/build.sh:59-110`, `ios/ext/build.sh:54-75`, `ios/lab/project.yml:13-25`, `mac/ui-shell/bundle.sh:79-91` |
| RED | Required-reason APIs really called, undeclared: UserDefaults (`ios/ui_shell/main.m:325,348,375,382`; `blood/ui_shell/settings.blood:10-12`); file timestamps (`std` `stat`/`fstat`; `blood/ui_app/core/device.blood:68`, `places.blood:76`; `mac/ui-shell/keys/TestGroup.h:47-106`); boot time (`mach_absolute_time` in the toolkit's `metal_mac.m`, `clock_gettime` in `std/rt/libc.blood`; `mac/ui-shell/keys/AutoFillStatus.m:20`). The released manifest's three reasons (CA92.1, C617.1, 35F9.1) fit | as cited |
| GREEN | Disk space and active keyboards: not called (0 hits in ours, `std`, toolkit) | grep |
| GREEN | Tracking none, collected data none (nothing in code collects) | section 4 |
| GREEN | Watch keeps the released manifest (it is the released target) | `watch/project.py:72` |
| GREEN | Camera, Face ID, local network, Bonjour strings present and each used | `ios/lab/Info.plist:58-67`, `ios/ui_shell/build.sh:88-96` |
| RED | `NSPhotoLibraryAddUsageDescription` absent; the share sheet is given a PNG | `ios/ui_shell/activity_ios.blood:61` |
| RED | Strings say "test vault"; no `InfoPlist.strings` for the 11 languages declared | `ios/lab/Info.plist:17-30,65` |
| RED | `ITSAppUsesNonExemptEncryption` absent everywhere (released: `false` in phone and watch; decision 74: the same; `apple-store/ios/keys.plist` on the branch, wired into no build) | `ios/lab/Info.plist`, `ios/ui_shell/build.sh:83-108` |
| settled | Export answer: as the released app, by decision 74 | `reports/decisions.md` (74) |
| GREEN | AutoFill: extension point, capabilities (passwords, passkeys, codes, save), entitlement on app and extension, groups | `ios/lab/VultiAutoFill.plist:43-63`, `VultiAutoFill.entitlements:5-14`, `App.entitlements:5-15` |
| GREEN | Share activation rule is a count of web URLs, not TRUEPREDICATE; extension ids prefixed by the app's | `ios/lab/VultiShare.plist:47-51`, `project.yml:28,67,93` |
| RED | Versions by hand: 42 in the lab project; `build.sh` app 41, extensions 1; Mac appex 26.6/1 | `project.yml:7`, `ios/ui_shell/build.sh:42,94`, `ios/ext/build.sh:39`, `mac/ext/plugins.sh:53-54` |
| RED | `build.sh device` embeds no extensions | `ios/ui_shell/build.sh:38-40` |
| GREEN | iOS 17.4 everywhere | `project.yml:4`, `Info.plist:56-57`, both `build.sh:12-13` |
| UNKNOWN | Weak linking: the app links AuthenticationServices non-weak and names an iOS 18 class; needs `nm -m` on a Mac | `ios/ui_shell/build.sh:59-60`, `blood/ui_shell/listed.blood:71` |
| GREEN | Launch screen, capabilities (arm64, metal), portrait, iPhone only, no background modes, no StoreKit, no account | `ios/lab/Info.plist:85-95` |
| GREEN | No private API found (classes by name are public, with fallbacks) | `blood/apple_glass/views.blood:99-134` |
| RED | Lab identity: `org.vulti.blood.screens`/`.lab`, team id in the project, `TestGroup.h` compiled in, `VB_SCRIPT`, a test Bonjour name, stand-in keys in the simulator form | `blood/ui_app/core/own_name.blood:9-16`, `project.yml:29`, `main.m:5,382,406`, `entry.blood:78` |
| RED | Watch: no arm64_32 slice; floor 10.4 while Blood's slice needs 26.0; companion is the released Swift app | `watch/drop-in-local.sh:7`, `reports/watch/plan.md:5`, `watch/project.py:2-3,19` |
| RED for the Mac App Store; as released for download | Mac app has no App Sandbox (extensions have). Under one these break: native-messaging manifests in browsers' folders (`blood/ui_app/core/extension.blood:19-21`), helpers' sockets (`blood/helpers/relay/place.blood:16-19`), `/Users/Shared` (`own_name.blood:15`), all networking (no network entitlement) | `mac/ui-shell/bundle.sh:167-176` |
| GREEN | Download path: hardened runtime; Developer ID and notary steps exist for the owner (`dmg.sh`), not run | `bundle.sh:196-202`, `mac/ui-shell/dmg.sh:22-45` |
| RED | `NSHumanReadableCopyright` absent; `LSMinimumSystemVersion` 15.0 against the released 14.0 | `bundle.sh:124-156` |
| RED | Safari extension carries a probe page under `org.vulti.blood.probe.safari`; never run in Safari | `mac/ui-shell/extensions/build.sh:84-102` |

### Google Play (phone, Wear)

| | Line | Rests on |
|---|---|---|
| GREEN | min 31, target 36 (as released); Wear repack min 33, target 36 | `android/ui_shell/AndroidManifest.xml:2`, `wear/lib.sh:17-18` |
| RED | versionCode 1, name "0" unless `--sideload` | `AndroidManifest.xml:1`, `apk.sh:69` |
| RED | No AAB: `apk.sh` and `wear/app.sh` make APKs only | `apk.sh`, `wear/app.sh` |
| RED | Default build is debuggable (`--debug-mode`); only `--sideload` is not, and is checked | `apk.sh:52,69,89` |
| GREEN | Data safety, from the code: no account, no analytics; network: relay map and relays, breach range check, help page, a site's `assetlinks.json`, the text recognition's three files from GitHub after the person's yes, nearby devices; https only (`Phone.java:1010`). The released answer fits ("Device or other IDs, collected and shared, ephemeral"; nothing else) | section 4; `Phone.java:488,679` |
| OPEN, the owner's | iroh and its four relays are in every app now, always on (section 4): the form and the privacy text have to say so, and carry the line under "For the privacy text" in section 4 | the Linux program of 4443; `blood/net/iroh/app/app.blood:7-8` |
| GREEN | AutofillService and CredentialProviderService declared with BIND permissions and meta-data; no AccessibilityService; `<queries>` for five browsers, no QUERY_ALL_PACKAGES | `AndroidManifest.xml:12-15,35-42`, `res/xml/autofill.xml`, `res/xml/passkeys.xml` |
| GREEN | Permissions, each used: INTERNET (`Phone.java:1011`), ACCESS_NETWORK_STATE (`Nearby.java:228`), CAMERA (`Eye.java:91`), USE_BIOMETRIC (`Phone.java:253`), POST_NOTIFICATIONS (`Reminder.java:58`), RECEIVE_BOOT_COMPLETED (`AndroidManifest.xml:43-46`). No foreground service, exact alarm, VPN, install packages | `AndroidManifest.xml:4-10` |
| RED, small | No `dataExtractionRules` (released has); `allowBackup=false` is there; `supportsRtl` absent | `AndroidManifest.xml:16` |
| GREEN | No cleartext; exported components by need, services behind BIND permissions; FLAG_SECURE; `extractNativeLibs=false` | `AndroidManifest.xml:16-46`, `Main.java:27-28` |
| GREEN | 16 KB: `-z max-page-size=16384` where we link (`android-blood/link.sh:10`, `wear/lib.sh:22`), `zipalign -P 16` (`apk.sh:74,85`, `wear/app.sh:13`) | as cited |
| UNKNOWN | `libapp.so` is linked by the compiler, not by us; no library was here to measure with `readelf`; NDK not pinned | `apk.sh:29` |
| GREEN | 64-bit: arm64-v8a (released also x86_64) | `apk.sh:14` |
| RED | Wear: no 32-bit Blood slice, and `app.sh` deletes the ABI it is not given; the Wear app is the released APK with one library exchanged; `watch/wear-preview` is a fixture with no launcher | `wear/app.sh:10-12`, `reports/wear/plan.md`, `watch/wear-preview/AndroidManifest.xml:7-8` |
| UNKNOWN | Wear ambient, rotary, round screens on a device | `watch/wear-preview/README.md:162-163` |

### Microsoft: Store and download

| | Line | Rests on |
|---|---|---|
| RED | Microsoft Store: no MSIX, no AppxManifest (the released app is not there either) | `git ls-files` |
| GREEN | Download: one NSIS installer, per user, no admin; x64 and arm64 built and run in CI; refuses the wrong CPU; uninstall leaves the vault | `windows/pkg/installer.nsi:11-13,49-74,144-166`, `.github/workflows/windows.yml:18,67` |
| RED, parity | No MSI (released: MSI and EXE) | released `desktop/build.gradle.kts:139` |
| GREEN | Nothing signs; the workflow has no secrets | `installer.nsi:2`, `windows.yml:11-12` |
| RED, owner | SmartScreen: nothing prepared (certificate, reputation) | `reports/windows/needs-windows.md:69` |
| UNKNOWN | The program's manifest (asInvoker, DPI, supportedOS, long paths) is the linker's; its text is not in the tree | `windows/pkg/resources.py:18,29` |
| GREEN | No WebView2, no VC runtime to carry (UCRT, own start-up code) | `reports/windows/tools.md:3,24` |
| GREEN | Browser hosts in HKCU for Chrome, Brave, Edge, Chromium, Firefox; removed on uninstall; no autostart | `windows/ui_shell/browsers_win.blood:13,39`, `installer.nsi:154-158` |
| RED | Windows Hello and TPM written, never run on a PC | `reports/windows/needs-windows.md:68` |

### Linux

| | Line | Rests on |
|---|---|---|
| GREEN | .deb and .rpm from one tree, as the released app offers (it has no Flatpak, AppImage or Snap) | `linux/pkg/build.sh:2,66,102` |
| RED | x86-64 only (`BLOOD_CPU=x86-64-v2`); released ships arm64 too | `linux/ui_shell/build.sh:13` |
| GREEN | Depends from `dpkg-shlibdeps` plus Vulkan, xdg-utils, polkit; `.desktop` validated in the build; polkit policy; user timer | `build.sh:39-58` |
| UNKNOWN | What `libwgpu_native.so` opens by name is covered; lintian not run (`/opt`, a 1777 folder made in postinst) | `linux/pkg/files/after-install:8-9` |
| RED, small | The .rpm has no `%postun`: `after-remove` never runs there | `build.sh:94-97` |
| RED | No browser extension and no native-messaging registration in the package | `build.sh` |
| RED | No AppStream metainfo, no Flatpak manifest (needed only for Flathub and software centres; released has none) | `git ls-files` |

### Browser stores

The extension is the released one's files, re-keyed and renamed (`mac/ui-shell/extension/own.py:37-52`); its manifest
is not in this tree but for a Safari probe. So the answers are the released extension's.

| | Line | Rests on |
|---|---|---|
| GREEN | Manifest V3, service worker; permissions `nativeMessaging`, `activeTab`, `scripting`, `storage`, each used | released `extension/manifest.json:14-27` |
| RED, review risk | `https://*/*` host permission and an all-frames content script: needs the written justification (it exists in the released repo's store notes only) | released `manifest.json:20-24,36-48` |
| GREEN | Remote code: none (no eval, `new Function`, remote script, wasm); default CSP; no web-accessible resources | `reports/ext/report.md:53` |
| GREEN | Firefox manifest made by the app: gecko id, `strict_min_version` 128, `data_collection_permissions` "none" | `blood/ui_app/core/extension.blood:14-15,75` |
| GREEN | Native host: `stdio`, Chrome `allowed_origins` pinned to the id of our key, Firefox `allowed_extensions` | `extension.blood:89-108` |
| RED | Installed on Mac (7 browsers) and Windows (registry); Linux nowhere | `extension.blood:18-22`, `browsers_win.blood:39` |
| UNKNOWN | AMO may ask for source if the slimmed copy is sent (`mac/ext/browser/slim.mjs`) | `mac/ext/plugins.sh:31` |
| RED | Safari: section Apple, last line | - |
| - | No store upload is possible as it stands: the key's private half "was never written down" | `own.py:7-8` |

## 3. Accessibility, enough to pass (decision 57)

What review checks in practice: Apple reviewers do not audit, but a crash with VoiceOver on, or unlabelled main
controls, is rejected on report; Play's pre-launch report flags missing labels, small targets and low contrast and
does not block; Microsoft's kit checks only the Store package; browser stores check nothing.

| Platform | | Line | Rests on |
|---|---|---|---|
| Mac | part | Names and roles through the toolkit; 24 of 24 scripted checks on a Mac, tree check 0 faults on 122 screens (Linux); "nothing was heard through VoiceOver" | `reports/ui/a11y.md:3-11`, `reports/ui/a11y-app.md:5` |
| iPhone | UNKNOWN | Toolkit exposes labels, values, traits; the UIKit welcome page has labels; no VoiceOver run on a phone is recorded. Dynamic Type does not reach Blood-drawn screens (the app has its own zoom) | toolkit `pkg/ui/ios/BloodView.m`; `ios/ui_shell/main.m:269-284`; `reports/ui/a11y.md:25` |
| Android | **RED** | The phone exports no reader tree: `blood_android_reader` is only in `watch/wear-preview/entry.blood:32`, so TalkBack sees one view | `reports/android/ui-plan.md:157`; `android/ui_shell/entry.blood:107-170` |
| Android toolkit | **RED** | Roles are folded before Java (`Role.basic`, `pkg/ui/a11y.blood:84-93`, sent at `pkg/ui/android/access.blood:197`): RadioButton, Link, Tab, MenuItem, PopUpButton become Button (never checkable; the Java table's RadioButton row cannot be reached); CheckBox becomes Switch; Image and Progress become text. Reaching Android as themselves: Button, EditText (password flag), Switch, SeekBar, List, Grid, ScrollView, Heading | fork `70cbb1b1`, `BloodAccessibility.java:27-31,98-101,327` |
| Wear | UNKNOWN | The preview exports the tree; no TalkBack run | `watch/wear-preview/entry.blood:32` |
| Windows | UNKNOWN | UI Automation is in the toolkit; Narrator, keyboard and high contrast never tried | `reports/windows/needs-windows.md:33-45,71` |
| Linux | part | AT-SPI through the toolkit, `checks/linux/a11y.py` 25 of 25; no Orca run | `reports/linux/plan.md:14` |
| Web demo | part | 13 faults mended, keyboard walk in Chromium; no screen reader, no Safari or Firefox | `reports/web/a11y.md:5-29` |
| Extension popup | UNKNOWN | Nobody looked | - |

## 4. No crash reports, no analytics (decision 63); every host name

**What ran.** A search of everything compiled or packed into an app (`git ls-files` of `blood/ ios/ mac/ watch/ wear/
android/ android-blood/ linux/ windows/ desktop/ web-demo/`: 2,888 files; tests, 525 files, searched apart), of the
released extension's JavaScript at `3f6bfc16`, and of these programs: the Linux app and its two helpers, **built
here** by `linux/ui_shell/build.sh` (9.5 min; fork compiler `f81cf33e`, toolkit `bb982646`, std of `f29d7ce1` because
the pin's own std is refused, as `reports/review-2026-12-30/fork.md:10` records); the core library by
`mac/blood-ffi/build.sh`; and the committed `demo.wasm`, `hide.wasm`, `words.pack`. On each: `strings -n 6`, URL, host
and address patterns with the public suffix table cut out, `readelf -d` and `--dyn-syms`, the wasm imports.

| Program | Bytes | SHA-256 |
|---|--:|---|
| `vulti-blood` (Linux x86-64) | 15,750,312 | `c07fdfbf13f2746b995c72e868494094a216b6d105e3120eb08c31833701d659` |
| `vulti-mcp` | 147,376 | `cfdf5664e5697d842991e30a88ef2485fe7d1a981b861bad667ff9a4b0de4576` |
| `vulti-native-host` | 125,072 | `69d53bb8bda2ffb3af1cfcb042325ae79671c70881d86f699c0bbbcebff77375` |
| `libvulti_blood.a` | 17,473,254 | `260e631dcec2f9b13ec40d1dc3211576836e7933ba3808f7c3a977a48cce92ba` |
| `web-demo/page/demo.wasm` | 8,803,086 | `83883bf12b6c89a64ecb0771f2ff5474021c8303822b6231563fa2e0464bd8b0` |
| `web-demo/page/hide.wasm` | 466,084 | `3a75a3ce3f66250506c45aa2c79b8248417bd18e439a96b84178d394cab3bb32` |

**No reporter, no analytics.** 0 hits in shipped source and in the programs for: sentry (as a word), crashlytics,
bugsnag, appcenter, mixpanel, segment, posthog, datadog, newrelic, firebase and analytics (outside the public suffix
table and help text), MetricKit, PLCrashReporter, KSCrash, `NSSetUncaughtExceptionHandler`, `backtrace(`,
`MiniDumpWriteDump`, `WerRegister*`, `Thread.setDefaultUncaughtExceptionHandler`, `sendBeacon`, `window.onerror`,
`XMLHttpRequest`, `WebSocket` and `importScripts` in JavaScript. The one signal handler is a test driver's
(`blood/ui_scout/native_shell/drive.swift:11`). "telemetry", 39 times in the Linux program, is the path of
`std/sys/telemetry.blood`: it reads the machine's CPU quota from `/proc` and cgroups for the scheduler and sends
nothing. The Linux program needs `libc` and `libm` alone; no curl, no libsoup. The web demo's page has a policy of
`connect-src 'self'`, loads only its own files (`web-demo/page/index.html:9-13`), and `demo.wasm` has no network import.

**Every host name** in the built programs and shipped source:

| Host | Where | What for | Connects | Released app |
|---|---|---|---|---|
| `tailcat.dev` (`/derpmap.json`) | `blood/net/relaymap/fetch.blood:7` | the relay map for sync | yes, every app with sync | same |
| `tc301a` to `tc304a.ipn.dev`, with 4 IPv4 and 4 IPv6 addresses | `blood/net/relaymap/builtin.blood:6` | the relays, built in for when the map cannot be had (TLS, and STUN on 3478). A fetched map can name others | yes: the app's own sync | the same relays, read from the map |
| `use1-1`, `usw1-1`, `euc1-1`, `aps1-1` `.relay.n0.iroh.link` | `blood/net/iroh/app/app.blood:7-8` | iroh's relays, the link's second far way; a device that does not answer is looked for at all of them (since 4440). A device also connects to the relay that the OTHER device's address names: one of the four for our apps, but the address decides | yes, every app with sync | the released app has iroh too; which relays it asks was not compared |
| `api.pwnedpasswords.com` (`/range/`) | `blood/ui_shell/fetch.blood:44`, `android/ui_shell/java/com/vulti/blood/Phone.java:679` | breach check: five characters of a hash, padded, no redirect; when the person asks | yes, on every platform | same |
| `raw.githubusercontent.com` (`/vultisig/vulti-blood/<a fixed commit>/android/ocr/`) | `android/ui_shell/java/com/vulti/blood/OcrModels.java` | Android alone: the three files that text recognition needs, 11.5 MB, once, after the person's yes; no redirect, size and SHA-256 held to the app's own; GitHub sees the address and the time, nothing of the person, the picture or the vault | yes, on Android, when a picture's text is asked for | not compared |
| `vulti.org` (`/help.json`) | `blood/ui_app/core/help.blood:5` | help, privacy, terms | yes | same |
| `vulti.org/<picture>`, **or any https host that `help.json` names** | `help.blood:64-68`, `screens/d_shots.blood:54` | help screenshots; redirects are followed (`blood/ui_shell/fetch.blood:27-30`) | yes | not compared |
| `vulti.org/docs.html`, `vulti.org/c#` | `help.blood:6`, `blood/pairing/pairing.blood:71` | a page opened for the person; the pairing link's prefix | no | same |
| `<a site>/.well-known/assetlinks.json` | `Phone.java:488` | Android's check that an app belongs to a site, for AutoFill | yes, to the site being filled | same |
| `github.com/vultisig/vulti/releases/...` | `blood/ui_app/screens/d_setup.blood:16` | a command shown to the person | no | same |
| `chatgpt.com`, `grok.com`; five names in the agent's tool texts; 12 shared-hosting names (`blood/sites/rules.blood:28-31`); the public suffix list | text and tables | - | no | - |
| `_vultiblood._tcp`, `_vbuitest._tcp`, mDNS on 5353 | `blood/ui_app/core/way_out.blood:6,10` | devices on the same network | the local network only | `_vulti._tcp` |
| the proxy in `HTTPS_PROXY` | `blood/net/libtailcat/direct.blood:32-35` | a company's proxy on the way to the relays | if set | same |

Not found anywhere: Tailscale's control, login or log hosts, a DNS-over-HTTPS resolver, a time server, an update
check, a favicon service, a store link. (31 December: iroh's four relays added to the table; they are in the Linux program of 4443,
read with `strings`. The rest of the table was not read again since.) 539 host-like
strings are in tests alone (parser inputs).

iroh's part, by its session's reading of the source, not measured on the wire: it asks no host but relays, no discovery service and no name server of
iroh's (the system's own resolver sees the relays' names), and follows no redirect. Its direct way is on in test builds alone since 4455, off in every release build; once on, it asks the same
relays on UDP 7842 at which address they see the device, and two devices then know each other's network addresses: a change to this section and
to the text below.

**For the privacy text** (a draft; the owner decides and publishes). The review of secrets asked for this line as a condition of the search over
all relays, which is in since 4440; the page of the docs that tells people of iroh needs it too, and there is none on main yet:

> If a device does not answer, iroh's relays can see which of your devices is looking for which, and when. They never see your vault or what is sent.

**Against decision 63:**

| | Line | Rests on |
|---|---|---|
| RED | Linux: dumps are not switched off: the built program imports neither `prctl` nor `setrlimit` | `readelf --dyn-syms` of the program above |
| RED | Linux: the runtime's own trap printer is in the program (`blood trap: %s in ...`, `BLOOD_BACKTRACE`) and nothing silences it | `strings` of the same |
| RED | Android: a trap's text goes to the system log, which other tools can read (`reports/crash/switch-off.md` says a host must not); no `prctl`, no handler | `android/ui_shell/phone.c:46` |
| part | Windows: the app sets `SetErrorMode`, a filter that ends the process, `WerSetFlags`; the helpers do not | `windows/ui_shell/c/system.c:24-29` |
| part | Mac, iPhone: hardened runtime, no `get-task-allow`; no `RLIMIT_CORE`, nothing more | `mac/ui-shell/bundle.sh:196-202` |
| RED, small | Screenshots of help may be fetched from any https host the help file names, and redirects are followed: an address not the app's own, should that file ever say so | `blood/ui_app/core/help.blood:64-68` |
| note | Lines that print variable text: `blood/ui_app/core/link.blood:94` (relay trouble), `blood/net/libtailcat/tc.c:182` (a relay's name), `ios/ui_shell/main.m:406`. No secret seen in them | as cited |

Not built: Android (no NDK here), Windows, Apple; `linux/pkg/build.sh` (no `libwgpu_native.so` here, so that library
was not searched); the wasm was not rebuilt.

## Cells for the ledger

| Platform | Privacy manifest / data form | Permission texts | Accessibility to pass | Licences and notices | No reporter, hosts listed |
|---|---|---|---|---|---|
| Mac | no | part | part | no | part (source searched; not built) |
| iPhone + extensions | no | part | no evidence | no | part (source) |
| Apple Watch | yes (released target) | yes (released) | no evidence | no | no evidence |
| Android | part (answers derivable; no AAB) | yes | **no** | no | part (source; trap text logged) |
| Wear OS | part | yes (released) | no evidence | no | no evidence |
| Windows | n/a | n/a | no evidence | no | part (source; helpers lack dump switch) |
| Linux | n/a | n/a | part | part | part (built and searched; dumps not off) |
| Extensions | part (released answers) | part (justifications not here) | no evidence | yes (none inside) | yes (released JS searched) |
| Web demo | n/a | n/a | part | part | yes (wasm and page searched) |

Every "no" under Licences turns "part" when the branch's notices land, and "yes" only when a package carries them
and the app shows them.

## Not checked

Anything built for Apple, Android or Windows (`nm`, `otool`, `readelf`, `aapt2 dump`, the manifest inside the
Windows program); any store's own validator; any device, screen reader or pre-launch report; which functions of
Blood's `std` a build reaches (the notices name all that may be in it); the older toolkit pins (`e83a66ea`,
`1137f818`, `ee1454ea`); NOTICE files inside ZXing, PaddleOCR, gVisor; the dex of the released watch APK (its Gradle
file was read instead); origin of the icon art (`mac/ui-shell/AppIcon.icon/Assets/shield.svg`, `LabRed.icns`,
`icon-1024.png`); current store policy dates (taken from memory, not looked up today).
