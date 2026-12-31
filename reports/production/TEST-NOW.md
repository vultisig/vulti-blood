# Test now: every platform's package, where it is and what to do with it

The owner, 31 December: "get all platforms ready to test as fast as possible". One page, kept by the release
session. **Test builds, for made-up vaults only**: no cryptographer has reviewed this; nothing here is signed with
the owner's identities, uploaded to a store or published beyond workflow artifacts in this repository.

## The round: 26.46 (4435), main 6a7a7c4a94bc6cf2e0b112514670d07d927f1d64

New since 4430: Share as one button, two devices opened together linked within seconds, a member's save that waits for the owner,
the first run on every system, buttons and the file viewer by one code. Fast gate 980 of 980; the slow gate has not run on it yet
(it is green in every part on 4431 and 4432). Compiler 565f42c7, toolkit 7877893d. Begun 31 December 15:45 UTC.
**A line that names a 4430 file is waiting for its 4435: the 4430 is good to take until then.**

**The candidate comes next: 4436**, main b7af1c731076fc04cfacdfae297b89f819e94c04, fast gate 981 of 981. Its slow gate and more checks run until
about 16:45 UTC; if they are green, one whole round of 4436 replaces every line here, Wear OS too. Who wants to test once only waits for it.

| Platform | File | Install | Try first | Stands |
|---|---|---|---|---|
| Linux x64 | in the Linux session's chat: `vulti-blood_26.46-4435_amd64.deb` `35bf88ff8198692f9230898b00dca67a6e936881e69f73e5d1d797f035ea783a`, 8,161,824 bytes (4430: 8,141,432); `vulti-blood-26.46-4435.x86_64.rpm` `eb6e1cc70276f985ed496b2471d1111fa7bf0395387bc8313c69305794946194`, 8,594,813 (8,572,897); `vulti-blood_26.46-4435_x86_64.AppImage` `cd9af8b49450ec19b7eeb86d54097dde0281c4b1017e9a8304e024da416b5ea9`, 11,823,608 (11,786,744) | `sudo apt install ./FILE.deb`, or `sudo dnf install ./FILE.rpm`; over 4430 too | 1. Password health, "Let an agent change them": the copied line works as it is. 2. Settings, Sharing, Share: one login to a second person's computer. 3. A first start with a browser on the PC: "Set up this device" offers its extension; then sign in by Alt+Shift+L | **done (4435)**; check 0, red; .deb 15 of 15, .rpm 13 of 13, over 4430 by apt; vault 39 of 39 on X11 and Wayland, an older vault too; Chromium with its extension 33 of 33; the agent, sharing and two devices: running. .deb and .rpm the same bytes on two machines. No real computer |
| Linux arm64 | the same place: `vulti-blood_26.46-4430_arm64.deb` `776dc286102cb0412f461383bcc1b3adecef549b62f10ce3d9e4936671932d97`, 7,796,400 bytes (4424: 7,766,112); `vulti-blood-26.46-4430.aarch64.rpm` `20a818736a2d717747393989e3c9ec028a021100c037e64d15a585a5d59e19e0`, 7,791,601 (7,762,657); `vulti-blood_26.46-4430_aarch64.AppImage` `6f6106776869a5b23673fd5885436bccff4ec37d188ba65e461ef094ae94491d`, 11,475,464 (11,430,408) | as x64 | as x64 | **done**; check 0, red; the program starts and ends rightly under emulation. **No window and no install by anybody: the first person to open it is the test** |
| Windows x64, arm64 | [run 52954707069](https://github.com/vultisig/vulti-blood/actions/runs/52954707069), signed in to GitHub, 14 days: `vulti-blood-TEST-windows-x64` (20,101,100 bytes, 4424: 20,023,015): setup.exe `ab7eb89f142655cb4bcce03f66a499c8808cac8cdc2c5e69b553b0da2b5baf4a`, .msi `825ef8317d046378e419534fe40d626a5662bd75d51a8628356b4a77f4fa0ef2`; `vulti-blood-TEST-windows-arm64` (18,975,578; 18,900,617): setup.exe `94e865441e56392e5745aa3bc52bbec4ade1d39b5b117f7b325349e3adc7de3e`, .msi `d80bc2e564f51db285d475c7b9fce956c6fe265e105c59e49f4c25836920b3ab` | unzip, run the .exe or the .msi, one of them; SmartScreen: "More info", "Run anyway". Without Windows Hello: the `.cmd` beside it | 1. On a PC with Windows Hello (nobody has yet), from the Start menu: Continue, Add vault, "This computer and a picture key"; save the picture twice, the backup; a login; lock; open with the picture and the name. 2. Settings, the browser's extension: its steps in Chrome, Edge or Firefox, then fill a login. 3. Close it, restart the PC: the login is there | **done**; the whole run is green on both processors; the script installed, used and removed all four, the welcome page too: 56 good, 0 bad each. Red. No person yet |
| Android (arm64) | in the Android session's chat: `vulti-blood-try-26.46-4430-arm64-test-6e5d76349.apk` ("Vulti Blood Try", beside everything) `f151f1fd102fdc2989a70c7a1f5feea254ec55e2d1b4450e3c5f02a182c999e6`; `vulti-blood-26.46-4430-arm64-test-6e5d76349.apk` (`org.vulti.blood`) `a608913fac3482f2a8535db288ed92b567efb26195e8feaac8458888071620ae`; 14,211,485 bytes each (4424: 14,150,045) | `adb install -r FILE.apk`. **The second one over an app signed with another key (the Pixel's 4420) is refused; removing that app ends its vaults for good: "Android" below first** | 1. A test vault, a login, Lock, Unlock; then save a login and lock at once: any message, is it there? 2. A second device: link, the phone's screen off for five minutes, unlock: how many seconds until "Linked"? 3. Android's settings, Passwords & accounts: choose it; a passkey at webauthn.io in Chrome, the second time after the app was swept away | **done**; check 0, red. The same commit for x86-64 on the emulator (Android 14): over an earlier build with its vault, linked to a Linux app, 59 of 59 entries. **These arm64 files have been started by nobody** |
| Wear OS | in the Wear session's chat: `vulti-blood-wear-26.46-4430.apk` (64-bit) `9a46c6f34eb3100da9132ad7f75343f48e218afb3f08d0257b29f2e5321ad6a1`, 4,155,016 bytes (4424: the same) | `adb install -r FILE.apk`, over any earlier one | A phone with the released Vulti 26.9 and a TEST vault (the Blood phone app has no watch link yet). 1. Join: a screen lock on the watch, worn, Vulti Blood open, Nearby devices allowed; phone: Add device, Watch; accept "Be a co-signer". 2. Lock the vault on the phone, open it with the app open on the watch: no scan. 3. Take the watch off: "Put it on your wrist", no help; back on, step 2 again | **done**; check 0, red; its core is the one that was recounted; this very file starts on the emulator over 4424, red shield, no crash. No real watch yet |
| Web app | <https://vultisig.github.io/vulti-blood/app.html>: "Build b79b1934" on the page (`demo.wasm` `a5a412d28d50819ab348d2f3328d00f47c5e469b6f85bdff60bf617872bcfe4e`; the archive 4,609,372 bytes, 4424: 4,596,043) | nothing to install: Chrome or Edge on a computer; reload if it looks old | 1. Add vault, "One device and a key": choose a picture, save it twice, save the backup; add a login; reload the page, open the vault with the picture. 2. "Show a phone", a vault with "Two devices and a key": hold the phone up to the laptop's code; a login added on one shows on the other. 3. Settings, Backup and export: save a backup; "Delete everything"; Scan with the picture and the backup: the logins are back | **done**, on its address since 12:23 UTC (gh-pages 6a7c96c8); check 0, red; its whole suites on these files 0 bad, in Chromium and Firefox; vaults of 4424 and older open. Nobody here has opened the address. **4435 is built and stays off the address, which moves to 4436 if that is green**: `demo.wasm` `0acb39a45922a4da140b6b4b5bcb23c1fc9a9421b1a854110c9ddfc7aeaea0a8`, the archive 4,632,972 bytes (4430: 4,609,372); check 0, red; starts, opens a vault of 4430; its whole suites run |
| Browser extension | the app lays it in Downloads by itself; the zips by the commands in "Extensions" (26.46.4435: chrome = edge `d1a7104d3243bf29d26fca2d96fc34fdc972b28d43a55d378769c0e06aa7ba96`, 97,942 bytes, 4430: the same; firefox `89c90937…`, try `296aa0f2…`) | "Extensions" below: Settings, AutoFill, the browser; after a new app also Reload on its card | 1. App locked, a login with a 2FA code: Get in the popup, Share on the other device: the code is filled or shown in the popup, and the other device shows it until Done. 2. The same at once on a page with nothing to fill: the button says Get while the code is missing, a new press brings a new ask, never "did not start" while the app runs. 3. Type a new login by hand, send the form: the offer to save; Save; it is in the app, Get fills it | **done (4435)**; zips built twice, the same bytes, red; its source is 4430's to the letter but for the number. That was walked on Linux with an app of 4430, from the same source under test names: vault open 174 of 174 sites in Chromium (one of them at the second try), Edge and Firefox; locked, Chromium: every login, 2FA, change and reset; two vaults 12 of 12; a code from another device 11 of 11. Not run: a Mac, Brave |
| Mac | built by the Mac agent (queue entry 176) | its script's last lines | "Mac" below, "Check first" | next: 4435, main 6a7a7c4a94bc6cf2e0b112514670d07d927f1d64, whichever is on it. What it runs now: last told to us 4427 |
| iPhone | built by the iOS agent (queue entry 65) | its script's last lines | "iPhone" below, "Check first" | as the Mac, one commit for both |
| Apple Watch | the unsigned build, no package (W5a) | | | needs a real watch and the owner's yes |

**Open points, of 4430 and 4435 where nothing else is said:**
- Sharing with another person: the page may stay at "Sending" (4430: "working") now and then, 2 in 25 runs, though the other side has it. A
  mend is planned for 4437. If seen: the time, and the app's log.
- The first-run page and the guides have been seen on no real Mac or phone yet. The first-run page shows on a first start only.
- Wear OS: the watch helps only while its app is open in front; with the released Vulti watch app there too, the one on the screen answers.
  The 32-bit file has been started nowhere.
- Password health, "Let an agent change them": the copied text names the helper as `vulti-mcp`, which is not found. On Linux (.deb, .rpm) put
  `/opt/vulti-blood/bin/vulti-mcp` in its place. By reading Windows has the bare name too. In 4430 and before; mended in 4435.
- Android: the first start shows the welcome alone, the rows for the fingerprint and AutoFill come later; with Android's text size above
  normal the list and the entries do not grow; a cold start may be black for a moment; a crash leaves no report; no watch link.
- Linux, 4435: on a PC with a graphics card the home goes on moving while the window is minimised; mended for a later landing. The AppImage
  cannot be used by an AI agent, and says so.
- Browser extension: on a sign-up or a checkout page the vault must be open. A device linked only with the one that asks keeps an ask
  that was answered elsewhere until it is closed. Whether a Mac's browsers give Command+Shift+L is not known: else the button. Firefox
  drops the add-on when it quits; the folder in Downloads has to stay.
- An AI agent asks for access and Allow stays grey after you ticked: untick and tick once more. Allow is grey for its first two seconds on
  purpose; who ticks within them finds it grey afterwards. Nothing is lost by it, and no access is given that was not allowed. In 4430
  and before; seen on Linux, by reading on the Mac and Windows too. Mended in 4435.
- Web app: some seconds after a new vault is made the window stands still for 2 to 3 seconds for each device in the page; no first-run page (a browser has no permissions to give), no AutoFill, extension, SSH, agents or real devices. Safari and phones never tried.
- Unreviewed by a cryptographer: made-up vaults only.

A build goes over an installed one only with a higher number; the four conditions of decision 89 are under "Per platform".

## The packages in detail

| Platform | Where the package is | SHA-256 | Built from | State |
|---|---|---|---|---|
| Linux, all six files | the table on top; SHA256SUMS beside them | the table on top | **main 6e5d7634** | **26.46 (4430).** x64 by scripts on virtual desktops, arm64 under emulation only. **No real computer, no person** |
| Windows EXE, MSI, x64 and arm64 | workflow run [52954707069](https://github.com/vultisig/vulti-blood/actions/runs/52954707069), artifacts `vulti-blood-TEST-windows-x64` and `vulti-blood-TEST-windows-arm64`; a GitHub sign-in is needed; kept 14 days. In each: the setup `.exe`, the `.msi`, `READ ME.txt`, `SHA256SUMS`, `Start without Windows Hello.cmd` | x64 setup.exe `ab7eb89f142655cb4bcce03f66a499c8808cac8cdc2c5e69b553b0da2b5baf4a`, x64 .msi `825ef8317d046378e419534fe40d626a5662bd75d51a8628356b4a77f4fa0ef2`, arm64 setup.exe `94e865441e56392e5745aa3bc52bbec4ade1d39b5b117f7b325349e3adc7de3e`, arm64 .msi `d80bc2e564f51db285d475c7b9fce956c6fe265e105c59e49f4c25836920b3ab` | **main 6e5d7634** with one commit more, 89f9b50af: the window test and READ ME alone | **26.46 (4430)**, red icon, its window in screenshots. The whole run is green on both processors: a script installed, used and removed each of the four files, 56 good, 0 bad (the Windows session's count). The extension's key is Alt+Shift+L. A newer one is there for who wants it, outside the round: **4431** (main 5e35b210, whose slow gate is green in every part), [run 52964939303](https://github.com/vultisig/vulti-blood/actions/runs/52964939303), 56 good, 0 bad each: x64 setup.exe `3821e923f36a62c6d7c1cc3c491dcff28830023351f6a3cf3196219fbc7e7ee2`, .msi `88b1493e90597c01ca51c79233f831ae55336d1fe36de874e4ccd4fe4321af3c`; arm64 setup.exe `a769c078c863e987278f00445324a2f51a191b77585faf967dde6947c92033fd`, .msi `853e7437e1424bfa617b12252f26eab7868f33c0ef116a450e083ae474b5b711`. Newest: **4433** (main 19a3da7d's app, f975cd80), [run 52976868597](https://github.com/vultisig/vulti-blood/actions/runs/52976868597), the whole run green on both processors, 58 good, 0 bad each, no slow gate on it told yet: x64 setup.exe `f89eefb7af0978ca8ecf2b940e2f559a7842d7ac15055dc5353726a3d6efa07d`, .msi `16c55c74903196536e63a21f70edc1492d6649710c78d52cf81635980b69b552`; arm64 setup.exe `f08401c6560da86331d17ed449865c93145c1c1295ad9e3ccb942bbe52c9bb0e`, .msi `f6726f63b12a57551f9e308a1df8ab9d02ccb625f8970da59dc86d98a2707dcb`. New in it: a row for the browsers' extension in the first run, the agent's helper by its whole path. **Known in 4433 and 4434: on a PC without a graphics card (a virtual PC) the first page's moving rings take nearly all of the processor while it is seen: take 4431 there.** With a graphics card nobody has measured: look at the Task Manager with the first page open. **No person has run them; Windows Hello and the `.cmd` starter have not been run** |
| Android APK, arm64 | two APKs attached for the owner in the Android session's chat (no workflow makes them): `vulti-blood-26.46-4430-arm64-test-6e5d76349.apk` (`org.vulti.blood`) and `vulti-blood-try-26.46-4430-arm64-test-6e5d76349.apk` (`org.vulti.blood.try`, "Vulti Blood Try"). The same throwaway key as the 4422 and 4424 files, so they go over those. Rebuild of the first: `VULTI_ANDROID_ID=org.vulti.blood VULTI_APP_NAME="Vulti Blood" VULTI_CHROME_ID=- VULTI_EDGE_ID=- sh release/build.sh android OUT`, then `zipalign -P 16 4` and `apksigner` with any key; the unsigned one is `63e8b1b5f969369ca769910e053d9838d02456cacca8e5c433df37bdb8f1d4d2` | `org.vulti.blood`: `a608913fac3482f2a8535db288ed92b567efb26195e8feaac8458888071620ae`; `org.vulti.blood.try`: `f151f1fd102fdc2989a70c7a1f5feea254ec55e2d1b4450e3c5f02a182c999e6`; 14,211,485 bytes each | **main 6e5d7634** | **26.46 (4430)**, Android 12 or later, a throwaway key. The check ends 0 on the first (0 of 55); on the try one it is red for that one's own name and id alone. Both manifests: screenshots allowed, links for setting up 2FA codes taken. The same commit built for x86-64 on the emulator (Android 14), over an earlier build: its vault opened, linked to a Linux app by a relay on that machine, 59 of 59 entries. The scripts on this commit are running. **Neither has been started on an arm64 phone** |
| The wasm app | <https://vultisig.github.io/vulti-blood/app.html> (the full app); <https://vultisig.github.io/vulti-blood/> (laptop, phones and a watch in one page, made-up data, keeps nothing). If a page looks like an old one, reload | a folder is served, no archive: `demo.wasm` `a5a412d28d50819ab348d2f3328d00f47c5e469b6f85bdff60bf617872bcfe4e` (read in the branch too) | **main 6e5d7634**; branch `gh-pages` 6a7c96c8 | **26.46 (4430)**, "Build b79b1934" on the page. Deployed 31 December. The wasm session's suites on this module: 0 bad, in Chromium and Firefox; a vault of before opens; a pasted password leaves no copy (0 found); every text at its size; the red shield as the icon; "An experiment, for test vaults only" on both addresses. **Not run: Safari, a phone, pairing on this module. Nobody here has opened the address** |
| Wear OS | two APKs attached for the owner in the Wear session's chat (no workflow makes them), red: `vulti-blood-wear-26.46-4430.apk` for a 64-bit watch, `vulti-blood-wear-26.46-4430-32bit-TEST.apk` for a 32-bit one. The same test key as before, so `adb install -r FILE.apk` goes over every earlier one. Rebuild of the first: `VULTI_ANDROID_ID=org.vulti.blood VULTI_APP_NAME="Vulti Blood" sh release/build.sh wear OUT`, then sign with any key (unsigned APK `311460a48437cea90496edaf2661b229e68bc13faf01d4a3a1f3637a921ac964`) | 64-bit `9a46c6f34eb3100da9132ad7f75343f48e218afb3f08d0257b29f2e5321ad6a1`; 32-bit `7108115fa4d8b7497bb6afc9c5c829e597be3ec09274b1ec0460e2bc87ed6e66` | **main 6e5d7634**. **The 32-bit one is a test-only build**: its core is from 071fb4fd0 by vulti/targets-armv7 fbe51aef, not the pin | **26.46 (4430).** For the watch it differs from 4424 in the number alone. `release/build.sh wear` ends 0 on the 64-bit one (0 of 53); no gold in either package. The 64-bit file itself, installed over 4424 on the emulator (Wear OS 4), starts, shows the red shield and 26.46 (4430), no crash. **The 32-bit one has been started nowhere.** Its core and app libraries are the very bytes of 4422's, which was seen red on the emulator, installed and started there, and walked from the released core to this one and back on two emulators over Bluetooth, 16 of 16 (the Wear session). **Nobody has run either on a real watch** |
| Browser extensions | not downloadable: built by the commands in "Extensions" below, on any machine with git and python3; **with the red icon** | on the release session's Linux (the sums follow the commit's time): chrome = edge `d1a7104d3243bf29d26fca2d96fc34fdc972b28d43a55d378769c0e06aa7ba96`, firefox `89c90937d5cff81f7c6483dc9f384f275e33970805fb7e868f92377a63a4619f`, try `296aa0f22ad9e310d2af78707d03b0750f092cedc6c83001c18e3e16798de6b2` (a Mac's zlib may pack to other bytes; the files inside are the same) | **main 6a7a7c4a** | **26.46.4435**, 97,942 bytes for Chrome (4430: the same). Its key to fill is Alt+Shift+L on Linux and Windows, where Chrome and Edge keep Ctrl+Shift+L for themselves; on a Mac Command+Shift+L, asked of no Mac's browser yet. `release/build.sh extensions` twice and the commands below once: the same sums (the try file by the commands alone); check 0 of 52; the icons taken back out of all four files: red. The mend's own tests and 174 of 174 in Chromium on Linux were the extensions session's, on its branch. On a Mac: nothing run yet |
| Mac | built by the Mac agent: `sh scripts/test-now/mac.sh`, "Mac" below; it ends with the path of the .app and of a `-local.dmg` and their SHA-256 | printed by the script. **Runs now:** `libvulti_blood.dylib` `860edc47b5f3c1276a0a2b2693ce91ee07918d040f12849338f8fee0af80429a` | `vulti-wip/devices-4427` 895344604b046d6858b5ed51157af9c93286d04e with logging of the link (32624b7b0, a26aef27d; the Mac's own 26317b8b2) | **26.46 (4427)**, `org.vulti.blood`, over 4422; by the coordinating session's word from the Mac agent, not seen by us. Next: main 6a7a7c4a, 4435 (the table on top). The "Check first" list: not told yet |
| iPhone | built by the iOS agent: `sh scripts/test-now/iphone.sh DEVICE`, "iPhone" below; it ends with the path of `VultiBlood.app`, its SHA-256 and the two lines that install and start it | printed by the script. **Runs now:** program `7803d4c5853f40454c6506c26e786a97a9f847094e5e177e35cc528e7ebb5661` | the same 895344604 with logging of the link (32624b7b0) | **26.46 (4427)**, `org.vulti.blood`, on the owner's iPhone Air, over 4422; the phone itself says 4427; by the same word. Next: main 6a7a7c4a, 4435 (the table on top). **Known in it: the prompt for a code closes by itself after "Show code"; the code does reach the device that asked. Mended in 4429 (e596a5394).** The rest of "Check first": not told yet. There is no trial build for a phone |
| Apple Watch | built by the iOS agent: steps W0 to W6 in "Apple Watch" below | | main 140106db0, with a compiler of its own for the watch (vulti/targets-watch 826127a6; the one the Mac has, 58cbbf01 with one line changed, does for this test) | W1 to W4 run on the Mac: no real watch is seen by it (W1 lists simulators: do not take one for `WATCH`); W2's second part stopped (`sys/random.h` not in the watchOS 27.2 SDK), its sizes asked by hand; W3 and W4 made the compiler, the std and the arm64_32 library. **Next: the red icon lines and W5a. W5 and W6 not begun**: they wait for a real watch and the owner's yes (W5 writes to the account). Useful only with the iPhone app of this tree under `org.vulti.blood` ("iPhone" below, built with the watch app inside) |

## Which std library a package was built with (31 December 07:40 UTC)

Ruled by the coordinating session: THE std is the pinned compiler's own, built from the compiler's tree (565f42c7), on
every platform and in every gate. A store built from the toolkit's tree (7877893d) has an OLDER std in 14 files: a
library's waiting thread wakes every 20 ms for ever (a phone's or a watch's battery), and Apple's targets lack the newer
call that reads a folder. A store on Linux says which std it is by the one folder under `STORE/k2-std`: the compiler's is
`afceeaef8cd7…`, the older `bfb68fb0cdff…`. A release build by `release/build.sh` refuses another: on main since
31 December 07:22 UTC (the same name in five sessions' stores, the same digest on three machines).

| Package | Std |
|---|---|
| The wasm page | **std: the compiler's** (a clean checkout of 565f42c7; its store shows `afceeaef…`) |
| Windows | **std: the compiler's** (`get.sh` builds the store at the compiler's pin; its store shows `afceeaef…`) |
| Wear OS, both APKs | **std: the compiler's** (the 64-bit one's store shows `afceeaef…`; the 32-bit one's was built in its own compiler's tree, whose std is the same; the files looked at: no 20 ms slice in them). Nothing to rebuild |
| Mac, iPhone (`scripts/test-now`) | **std: the compiler's** (`tools.sh` builds the store in a checkout of the compiler's pin: read in every commit named above). Its store on the Mac is named `c7cfb9f5…`, not Linux's `afceeaef…`, and that is no fault: the name follows the compiler's binary too, which is another one on a Mac. Its source on that Mac: not reported yet |
| Apple Watch | **std: the compiler's** (W3 builds the store in the watch compiler's own tree, whose whole `std/` is the same as 565f42c7's; read from git) |
| Android | **std: the compiler's** (one store for all its packages, by the Android session: `afceeaef…`, digest `77a32e76…`, the pinned one). Nothing to rebuild |
| Linux | **std: the compiler's** (the pinned store, `77a32e76…`, for 4424) |
| Browser extension zips | none: no Blood code in them |
| GitHub's gate (`checks/ci/tools.sh`) | **OLDER**: it builds the store in the toolkit's tree; the speed-of-work session mends it |

## The icon: red for Vulti Blood everywhere (the owner, 31 December)

The check is `sh checks/brand.sh` (in the fast gate since bb23007d: 24 files, 0 faults, measured here on it). The
source of truth is `mac/ui-shell/AppIcon.icon`: a gradient srgb 0.95,0.19,0.28 → 0.70,0.07,0.16 with the shield
`#fff7f7`. Audited 31 December 07:00 UTC, on main 7498c475 and on the released app's sources that two builds take:

| Platform | Icon | What was measured |
|---|---|---|
| Mac (app, Dock, dmg) | **red, checked** | `mac/ui-shell/AppIcon.icon` and `LabRed.icns` |
| iPhone (the app; Share and AutoFill take the app's) | **red, checked** | `ios/ui_shell/Assets.xcassets/AppIcon.appiconset/icon-1024.png`; the project takes `AppIcon.icon` |
| Android (launcher, adaptive and themed) | **red, checked** | the three `ic_launcher_*.xml`: gradient #F23047 → #B31229, shield #FFF7F7. Its reminder shows Android's own lock sign, no logo |
| Apple Watch | **red in the source, on main (cb56c259e)**; was the released app's gold in any build before | `watch/brand-watch.py`, run by `watch/drop-in.sh`, puts this repository's red shield in place of the released app's icon and makes the key, the ticks, the "Ready" shield, the spinner and the yes button red; the steps below run the check on the icon after W4. **Not built or seen on a watch** |
| Wear OS | **red, checked, in the packages above** (fea2766be; on main as f13dc5606) | the launcher icon is `android/ui_shell`'s three red vectors, laid over in the build; the first screen's shield, buttons and tick, which the released app's Kotlin drew gold, have the Blood app's dark colours. No splash, tile, complication or ongoing-activity icon. `wear/release.sh` looks into the finished APK and stops at gold. By the files, and by eye on the emulator (4422, the same libraries) |
| Windows (program, taskbar, tray, installer, MSI) | **red in the package above** (201f8f08c; on main since bb23007d) | `windows/pkg/vulti.ico` at the package's commit: its 7 pictures are red (measured here, in the source; the packages themselves were not opened here). No other picture: the setup and the MSI have no banner. **Earlier Windows packages, those of run 52914640361 too, have the gold icon: do not use them** |
| Linux (.deb, .rpm, AppImage: the applications menu) | **red, checked, in the packages above** (a640703bf; on main since bb23007d) | the red shield at 16, 24, 32, 48, 64, 128, 256 and 512, drawn from `AppIcon.icon` by `linux/pkg/icon.py`; the AppImage's own icons are the same file; the extension inside the packages is red too. All 80 pictures taken back out of the six files: 0 faults (the Linux session). Not seen in a real desktop's menu |
| The wasm app (the page's icon, its manifest, the tab) | **red, checked, on the page above** (on main; published as gh-pages 6a7c96c8, whose own icon was measured here) | `web-demo/host/icon.svg` with the gradient and the shield of `AppIcon.icon`, `icon-192.png` and `icon-512.png` drawn from it, a favicon on both pages: the three on main measured here, 0 faults. The app's own first page shows the red shield on a white disc over a pale ground: that is the shared app's picture on every platform |
| Browser extension (toolbar, extensions page; Safari's and AutoFill's too) | **red, checked, in the zips above** (on main, 18a6f2a03) | the shield drawn from the Mac's icon; the popup, the badge and AutoFill's panel in the app's own colours; the store zips refuse an icon that is not red. The four icons inside each rebuilt file measured here: 0 faults. **The `.appex` icons were not run** (their tool needs a Mac) |
| The shield on the locked home, the medallions, the primary buttons | **red, checked** | the app's own constant, not the system's accent: `primary` in `blood/ui_app/screens/look.blood`, dark 0xFF4A55 and light 0xB3122A (session A); held by the check from d432b48b |
| About | the Mac's is macOS' own panel with the app's icon; on the other systems no picture of ours is in one (session A) | |
| A second vault's colour | decided (the coordinating session, under decision 55; told to the owner, who may overrule): the other vaults keep the colour a person picks (the first is this red; then teal, blue, violet, magenta, gold, green, grey), and while such a vault is in front the shield and the buttons take it. The owner's word is about the LOGO (app, extension, installers, launchers, page), which is red everywhere | not looked at by the check |

A row is changed to "red, checked" with the commit when its mend is on main and the package above has been rebuilt.

## Per platform: install, try, known not to work

**A share taken by scanning its code ended in "Connection lost"** in the builds before the landing: main 75a4fb6ef has
the mend (Linux on these very files: 20 of 20). Every package on this page is of a tree that has it (on
Windows the mend itself was not run).

**An AI agent that asked for access and got Cancel heard nothing** (waited 100 s): mended on main since bb23007d
(eb2eaeef1), so in the Windows files above and in every package of 4423 or later (the Linux files above: an AI agent 29 of 29). The Mac's app installed now (2c94b1300)
has the mend as well. Seen on Linux alone: on the Mac and Windows it is by reading.

**The installed `org.vulti.blood` (26.45, build 4420) may be installed over or removed** on the Mac, the iPhone, the
Apple Watch and the Pixel: the owner, asked whether its vaults are test vaults that may be replaced or lost, said
"yes they are trial vaults" (decision 89; Mac queue 145, iOS queue 43). **The released app, `org.vulti.app`, is never
touched.** Four conditions hold for every such install (decision 82's):
1. test vaults only;
2. the build is above the one replaced: 4422 or above over 26.45 (4420); **4428 or above on the Mac and the iPhone, which have
   4427 now**;
3. BEFORE removing or replacing, the agent writes into its RESULTS what was installed: version, build, what data it
   held, and the names it was found by (folder, key service, key group, app group);
4. nothing uploaded, notarized or published.

### Linux
(the Linux session)

"Vulti Blood", 26.46 (4435). It stands beside the released app. Needs glibc 2.38 (Ubuntu 24.04, Debian 13, Fedora 39 or
later) and a Vulkan driver (Mesa's software one will do). `uname -m` says which files: x86_64 or aarch64.

Install:
1. Debian/Ubuntu: `sudo apt install ./vulti-blood_26.46-4435_amd64.deb` (arm: `_arm64.deb`); out:
   `sudo apt remove vulti-blood`.
2. Fedora: `sudo dnf install ./vulti-blood-26.46-4435.x86_64.rpm` (arm: `.aarch64.rpm`); out:
   `sudo dnf remove vulti-blood`.
3. AppImage: `chmod +x vulti-blood_26.46-4435_x86_64.AppImage && ./vulti-blood_26.46-4435_x86_64.AppImage`; if it
   says fusermount is missing, add `--appimage-extract-and-run`.

Over the files of before: the same commands, the number is higher (by apt over 4430: tried). The vault stays. A menu that
still shows the gold icon keeps an old picture until the next login.

Start "Vulti Blood" from the applications menu. The data is in `~/.local/share/vulti-blood` and in the keyring;
removing the package leaves it. **The .deb and the AppImage use the SAME data: do not run both at once.**

Try first, made-up data:
1. Create a vault with a picture key; save the key picture; save a backup.
2. Add a login; lock; unlock with the picture and the vault's name.
3. The same picture, another name: a decoy opens.
4. While locked: Get, type part of a site, Copy password, paste it elsewhere.
5. While locked: add a login; unlock; it is there.
6. Add a card, an ID, a Wi-Fi network, a note with a checklist.
7. Add a photo and a PDF; open both; export one.
8. Close the window, start again, unlock: everything is there.
9. Restore the backup with the picture.
10. Two computers: link a second device by its code, change a login on each, see both; or share one login with another
    person by scanning the code.

Not tried: any real computer, graphics driver, camera, unlock by fingerprint or password through real polkit, a GNOME
or KDE session; these .rpm files on a Fedora (an earlier build was installed there by dnf, 19 of 19); the AppImage as
an ordinary user or on Wayland; Firefox and Flatpak browsers; the breach check and Help against the real servers. The
first X11 run had 2 scenes stopped while the arm64 build was using the processors; the runs after it were whole: taken
for load, not proved.

Known not to work:
- A photo of a code (not the app's own PNG) is not read; dragging the key picture out of the window is not built.
- The key is kept by the keyring in software: the "software key" mark always shows. Without a keyring service
  (gnome-keyring or KWallet's) expect trouble.
- AppImage only: no unlock by the computer's own password, no folder shared between accounts, no daily reminder, no
  menu entry; the browser extension's link to the app is good only while the app is open. Use the .deb or .rpm for
  those. The released app has no AppImage: this one is for testing only.
- No updater, no tray, no start at login (nor has the released Linux app).

Rebuild of the x64 .deb and .rpm: `VULTI_APP_NAME="Vulti Blood" VULTI_BUNDLE_ID=org.vulti.blood
VULTI_HOST_NAME=com.vulti.blood.host VULTI_CHROME_ID=- VULTI_EDGE_ID=- sh release/build.sh linux-amd64 OUT`.

### Windows
(the Windows session)

It installs as **"Vulti Blood Screens"**, for the account alone, no administrator; beside the released Vulti and
beside "Vulti Blood", touching neither. The EXE and the MSI refuse each other: choose one.

Install:
1. Download the artifact for the processor, unzip everything, run the setup `.exe` or the `.msi` (one of them).
2. It is not signed, so SmartScreen may say "Windows protected your PC": "More info", then "Run anyway".
3. On a PC WITH Windows Hello: start "Vulti Blood Screens" from the Start menu. On a PC WITHOUT: double-click
   `Start without Windows Hello.cmd`, every time (stand-in keys in a plain file: made-up vaults only; the `.cmd` itself
   has not been run by anyone yet: if it fails, in a Command Prompt
   `set "VULTI_TEST_KEYS=1" & "%LOCALAPPDATA%\Programs\Vulti Blood Screens\vulti.exe"`, with the quotes as written).
   Stay with one way: a vault made one way does not open the other.

Try first (made-up data only):
1. Add vault > "This computer and a picture key" > Continue; a made-up name > Create vault.
2. Choose a picture, save it twice in two places, Next, choose one of the two again.
3. Save a backup, Not now.
4. Add a login; lock; unlock with the picture and the vault's name; the login is there.
5. Unlock with the same picture and another name: a decoy opens.
6. Close, start again, unlock.
7. A file, a PDF, a photo, a note; copy a password and look at what Win+V shows.

Known: Windows Hello itself has never been tried by a person with this app: with it, this is the first time. Never
tried by a person: the camera, Wi-Fi, a real graphics card, Narrator, two devices of the app talking by relay on
Windows. Unsigned, unreviewed. It reaches public relays when used. Its window can be seen in
screenshots and screen sharing (the owner's order).

### Android
(the Android session)

**Which touches what.** The try file touches nothing that is installed (it goes over an earlier "Vulti Blood Try" and
keeps that one's test vault). `org.vulti.blood` signed with another key is refused as an update: the app on the Pixel
must be removed first, and **its vaults and keys are gone for good**: allowed (decision 89), under the four conditions
above.
Neither touches the released `org.vulti.app`.

Before removing, into RESULTS (condition 3), and if any vault it shows is not a test vault: stop.

```sh
adb shell dumpsys package org.vulti.blood | grep -E "versionName|versionCode|firstInstallTime|lastUpdateTime"
adb shell pm path org.vulti.blood        # then: adb pull THAT_PATH old.apk
apksigner verify --print-certs old.apk
```

Install:
1. `adb shell getprop ro.product.cpu.abi` (it must say `arm64-v8a`).
2. For `org.vulti.blood` only, after the lines above: `adb uninstall org.vulti.blood`.
3. `adb install -r FILE.apk`

Try first, made-up data:
1. Open it: the rings round the shield turn about 2.5 s, then rest. Settings must not say "software key".
2. Add vault, "This device, a picture key and a QR code"; note how long the key takes to be hidden.
3. Save the picture twice, then a backup.
4. Add a login. Lock. Unlock with the picture: note the seconds.
5. End the app from the recent apps, open it, Get the login with the fingerprint.
6. Three large photos in one item.
7. A second device: scan its code, lock, unlock with it.
8. Android's settings, Passwords and accounts: choose it for AutoFill; fill a login on a test site.
9. Android 14 or later: the same place, passkeys; webauthn.io in Chrome: make one, sign in.
10. Passkeys cold: end the app, wait, sign in again; does Chrome offer it at the first try?
11. Setting up a 2FA code from a link: a site's own setup link in Chrome, or, with a test vault on the phone,
    `adb shell "am start -a android.intent.action.VIEW -d 'otpauth://totp/Shop:ann@shop.example?secret=JBSWY3DPEHPK3PXP&issuer=Shop'"`.
    Wanted: with the released Vulti or another app for codes beside it, Android asks "Open with"; choose Vulti Blood, "Just
    once". Locked, it says "Unlock to finish adding the code."; after the unlock "Add code to" opens with Shop and
    ann@shop.example. If another app opens without asking, it was set as "Always" before: Android's settings, that app, "Open
    by default", clear.

Known: leaving the app locks the vault, by design. Screenshots and recordings work; a crash still leaves no report. No watch link. It reaches public relays when used. Never tried by us: a real
phone, a fingerprint, a real browser, the camera on a phone, TalkBack, pairing with the released 26.9. A picture-key
vault was not made to its end on the slow emulator. Tried on the emulator with an earlier tree of the same day: a
vault on three devices, AutoFill, a 26.9 backup restored, passkeys.

### The wasm app
(the wasm session)

Open it:
1. Chrome, Edge or another Chromium on a computer (walked: Chromium 159, headless, on Linux). Firefox 162: only the
   tests of a host of our own were run on this build. Safari and phones: never tried.
2. `app.html`, one tab only; about 10 MB the first time.
3. Test vaults only, no real passwords. The vault stays in that browser; clearing its data deletes it.

Try first:
1. Add vault, "This computer and a picture key", a name twice, Create vault.
2. Choose a picture; half a minute or more; save it twice; Next; give one copy back.
3. Save a backup… (it cannot be skipped), then Not now.
4. + Login: site, username, password. A 2FA setup key to try: `JBSWY3DPEHPK3PXP`.
5. + a note, a card, a file. Search.
6. Lock; Unlock with the picture and the vault's name.
7. Reload the page: the vault is there, locked; open it again.
8. Settings, Backup and export: save one more. Then "Delete everything" below the app, Scan, the picture, the backup:
   all is back.
9. "Show a phone" gives a phone in the page; a vault "This computer, a phone": hold the phone up to the laptop's code.

Known not to work: linking with real devices (greyed out); installing, and opening without a network; AutoFill, the
browser extension, the ssh agent, AI agents, the menu bar, Quick Look, the camera (a picture of a code instead). The
fingerprint check always says yes. The app cannot see where a download went, so it counts two saves, not two places.
Files over 64 MB. Dropping files: tried in Chromium only. Other project pages under vultisig.github.io share its
storage.

### Wear OS
(the Wear session)

`org.vulti.blood`, "Vulti Blood" 26.46 (4430), Android 13 / Wear OS 4 or later, signed with a throwaway test key. It
installs beside the released Vulti (`org.vulti.app`) and touches nothing of it. Only an older `org.vulti.blood` signed
with another key must be removed first (allowed, decision 89; write down what it was).

Install:
1. `adb connect WATCH_IP:PORT` (on the watch: Developer options, Wireless debugging; `adb pair` first).
2. `adb shell getprop ro.product.cpu.abilist`: `arm64-v8a` in it, the 64-bit file; only `armeabi`, the 32-bit one.
3. `adb install FILE.apk`

The phone side: only the RELEASED Vulti app 26.9 for Android, on the phone this watch is paired with. The Blood
Android app has no watch link yet. Bluetooth on; no iPhone.

Try first, with a new TEST vault, never a real one:
1. Set a screen lock on the watch and wear it. Open Vulti Blood there and allow Nearby devices.
2. On the phone, unlock the test vault: Add device, then Watch.
3. The watch asks "Be a co-signer": accept. Both sides should say it was added.
4. Lock the phone's vault and open it again with Vulti Blood open on the watch: it should open without a scan.
5. Take the watch off: it must say "Put it on your wrist" and not help.
6. Close and reopen the watch app, and do step 4 again.
7. Watch menu: stop being a co-signer. The phone must no longer open with it.

If it fails, note the words on both screens.

Known: the watch app answers only while it is open in front. If the released Vulti watch app is there too, the one on
the screen answers. Not known from any real watch: whether every model is paired in the way this link needs, battery,
time.

### Extensions (Chrome, Edge, Brave, Firefox)
Build, from a clean checkout of the commit above (no compiler needed):

```sh
git clone https://github.com/vultisig/vulti-blood && cd vulti-blood && git checkout 6a7a7c4a
mkdir -p /tmp/ext/src && git archive HEAD:blood/ext browser | tar -xf - -C /tmp/ext/src
VB_NAME="Vulti Blood" VB_HOST=com.vulti.blood.host VULTI_CHROME_ID=- VULTI_EDGE_ID=- \
  VB_GECKO=$(sed -n 's/^pub const FIREFOX_ID: str = "\(.*\)"$/\1/p' blood/ui_app/core/extension.blood) \
  VB_EXT_VERSION=26.46.4435 SOURCE_DATE_EPOCH=$(git log -1 --format=%ct) \
  python3 -I release/extensions.py /tmp/ext/src/browser /tmp/ext
ls /tmp/ext    # vulti-blood-try-26.46.4435.zip is the one to load unpacked
```

On Linux the whole of it is `VULTI_CHROME_ID=- VULTI_EDGE_ID=- sh release/build.sh extensions OUT`, which also
searches the result. **These zips have the RELEASE names** (native host `com.vulti.blood.host`): they are for an app built with the release
names, and the `chrome` and `edge` ones are refused by the app until a store has given them an id. **The trial app
"Vulti Blood Try" does not answer them** (its host is `com.vulti.blood.try.host`): with the trial app use the folders
the app lays itself, as follows.

**The trial app with its own extension** (the extensions session; no profile needed; the installed app is not
touched). From the checkout of main 666d275e; blood 0.0.27 as `release/pins` has it, node, Xcode; `C` is the certificate
of 243DQ8379V, `V` a clone of vultisig/vulti at v26.9:

```sh
export VB_TRIAL=try BLOOD_SRC=<vultisig/blood> BLOOD_STD_STORE=<its std>
N=$(sh mac/ui-shell/own-name.sh NAME)          # must say: Vulti Blood Try
mac/ui-shell/app.sh APP
mac/ui-shell/helpers.sh --folder "$N" HELP
mac/ui-shell/bundle.sh --screens --exe APP/vulti-ui --helper HELP/vulti-mcp --helper HELP/vulti-native-host --words $V/i18n/words --extension blood/ext/browser --sign "$C" --out OUT
```

At its start the app writes, by itself, under `~/Library/Application Support/`: the folders
`Vulti Blood Try/Vulti Extension` and `Vulti Blood Try/Vulti Extension (Firefox)`, and `com.vulti.blood.try.host.json`
in `Google/Chrome/NativeMessagingHosts` (always) and in Brave's, Edge's and Mozilla's when that browser is there.
**Mac agent, before the person: look that the two folders and the files are there** (on a first start without a vault
this was mended and has not been seen on a Mac). An older Vulti Blood extension loaded for an earlier test has the
same id: remove it first. The released app's extension has another id and may stay.

The app puts the folder a browser loads into Downloads; the paths above are its own copies.

**After every new version of the app the extension has to be renewed in the browser as well:**
1. Start the new app, Settings, AutoFill, Brave (or the browser it is): the folder is copied to Downloads again. Leave it there,
   the browser runs the extension from it.
2. In `brave://extensions` press the round arrow (Reload) on Vulti Blood's card. If the card is gone or red: Load unpacked,
   the folder in Downloads.
3. Reload the page with the login, then try. Without step 2 Brave goes on running the old one, and its faults look like the new
   app's.

**The links to try on a Mac** (the
extensions session; a test vault; an app whose build says "with Safari's extension and AutoFill"; `<app>` is "Vulti Blood"
or "Vulti Blood Try"). **None of it has been seen on a Mac.** Settings, AutoFill:
1. Chrome (then Brave, Edge, Arc, Vivaldi, Firefox if there). Wanted: macOS may ask once for Downloads, allow; Finder comes
   with "`<app>` Extension" selected in Downloads (Firefox: "`<app>` Extension (Firefox)", `manifest.json` selected); the first step names the page's address.
2. "Copy Address, Open Chrome". Wanted: Chrome comes to the front; Command-V in the address bar gives `chrome://extensions`,
   Return opens it. Firefox: `about:debugging#/runtime/this-firefox` should open by itself; say whether it does, else paste.
3. Developer mode on, Load unpacked, the folder in Downloads (Firefox: Load Temporary Add-on, that `manifest.json`; it is
   gone when Firefox quits). Wanted: id `giombcnemgpojlaibciioemelcgpcjmm`; pin it with the puzzle piece; a login is filled.
4. The folder to the Trash, close and open Settings. Wanted: the row says it is no longer in Downloads; the browser's steps
   offer "Put Back"; after it, reload in the browser works again. Restarting the app alone does not put it back.
5. Downloads refused (Privacy & Security, Files & Folders). Wanted: the app's own folder is shown, no hang.
6. Safari extension, Add, "Open Safari Settings". Wanted: Safari's settings at Extensions. In an app without the extension:
   within about 4 seconds Safari comes alone and the app says where to look.
7. "Safari and apps". Wanted: System Settings at AutoFill & Passwords, in an app with AutoFill and in one without (there by
   its address: say which page opens).

Elsewhere:
8. Settings, Source; a link in Docs; Privacy, info@vultisig.com (a new mail, not a web page); a login's Open site.
9. A scanner with the camera refused: Open Camera Settings.
10. Sharing, Show share code, Send code…: the share menu at the button.

iPhone and Android: 7 to 10. Windows: 1 to 4 in a package that has the extension, 8, 9. Linux: 1 to 4, 8; its button is
"Copy Address" for Chromium's browsers and starts none.

Try first, a test vault and made-up logins; say the browser and its version and what was on the page:
1. Vault open: one login for a site, Get: both boxes filled.
2. The same with the vault locked: the app asks for you, then it fills.
3. Two logins for one site: the list, pick one, Back, pick the other.
4. A login with a 2FA code, vault open: the code is filled, or shown with Copy.
5. Type a new login by hand and send the form: a "+" on the button; Save; look for it in the app.
6. Generate on a sign-up page: both password boxes filled.
7. A card on a checkout page, vault open.
8. Save a 2FA code on a page that shows a QR code.
9. Quit the app, press the button: what does it say?

**Safari and AutoFill on the Mac: in the "Vulti Blood" build of `sh scripts/test-now/mac.sh`** ("Mac" below), **when the Mac has the profiles already.**
The script looks in the installed app and where Xcode keeps them, writes what it found into `installed.txt`, and
registers nothing. A macOS development profile for `org.vulti.blood` puts Safari's extension in; one for
`org.vulti.blood.autofill` as well puts AutoFill in. Its last lines say "with" (what is in the app) and "missing"
(which profile is not there): copy both into the RESULTS. Profiles by hand: `PROFILE=<file> AUTOFILL_PROFILE=<file>`.
If an extension cannot be built the app is made without it and the log's path is said: send that log.

**It opens the installed app's vault and keys**: allowed (decision 89), under the four conditions at the top of the
per-platform part. The install lines that the script prints also make macOS forget the two
other copies of the app, or it may start an old copy's extension.

Then, a person:
1. Start the app, unlock the TEST vault. Safari, Settings, Extensions: switch "Vulti Blood" on, allow it for the test
   page. A login page, its button in the toolbar: Get, Save, Generate; then the same with the app quit: it should start
   by itself in the background.
2. System Settings, General, AutoFill & Passwords: switch "Vulti Blood" on. Safari, a login field, the key icon, Vulti
   Blood: one Touch ID, both fields filled; a code field; a passkey made and used on a test page.
3. Not listed: `pluginkit -m -v -i org.vulti.blood.safari` and `pluginkit -m -v -i org.vulti.blood.autofill`: each
   once, in /Applications.

Send: the macOS and Safari versions, "with" and "missing", one line for each step with what was SEEN, the exact words
of an error, and `log show --last 10m --predicate 'process == "VultiSafari" OR process == "VultiAutoFill"'` with no
secret in it.

Brave, Chrome, Edge and Firefox beside THIS app: the same three lines as with the trial app, but the folders are in
`~/Library/Application Support/Vulti Blood/`. The `try` zip works with this app too (the same host, the same id). Since
the names are the installed app's, an extension loaded from it earlier is the same one: reload it.

(With the TRIAL app, Safari and AutoFill would need two profiles that do not exist: `org.vulti.blood.try` and
`org.vulti.blood.try.autofill`. Not needed for the above.)

Known not to work, or never seen: Safari's extension has never run in Safari; AutoFill of this tree has never filled
on a Mac. With the vault locked a 2FA code is filled only for a login with "Code on one device" on. Many fills in a
short time with a locked vault give "Too many tries. Wait a minute.": the limit on locked lookups, not a fault. On the
iPhone a code that needs another device is not fetched by the panel, and there are no suggestions above the keyboard.
The shortcut Command-Shift-L is the released extension's too: with both on, press the button. Checked, all on Linux by
scripts with the pinned compiler: the extension with an app of this tree in Chromium, 174 of 174; **none of the Mac
commands above has been run**.

### Mac
(the shell session; mended by the extensions session after the first run on the Mac)

**For the Mac's and the iPhone's parts the checkout is main 6a7a7c4a94bc6cf2e0b112514670d07d927f1d64, build 4435**, one
commit for both (queue entries 176 and 65). It has the mend for the hanging disk that their 4427 lacks. New: one Share button,
which fills the field that waits on the other device and shows the code here; a code that is shown stays; the popup asks for
as long as the code is missing; the link dialled again within 2 to 3 s; and a guide of drawings for AutoFill; press its button "Open AutoFill
Settings" once on each and write down what opens. Nothing before main bb23007d builds on a Mac: macOS' own shell stops at a
message in `workspace.sh` there. It has the red icon in the browsers' extension too, and screenshots and
shared screens work ("capture is allowed" in the script's last lines). **Both have 4427 now: what goes over it is
4428 or higher.** What the Mac has built already stays (the
compiler is not built again). The script's last lines must say "with Safari's extension and AutoFill" and "missing
nothing"; if they say anything else, send `autofill.log` and `safari.log`.

Before the first run on the Mac its parts were run on Linux as far as Linux goes (type check, compiled to arm64
IR, an unsigned bundle by the real names). Needs: Apple silicon, Xcode, python3, 10 GB, the "Apple Development"
certificate of team 243DQ8379V. It builds the pinned compiler from source once (about 10 minutes) and clones
vultisig/blood and vultisig/vulti into `~/vulti-test-now` unless `BLOOD_SRC` and `VULTI` name clones.

```sh
git clone https://github.com/vultisig/vulti-blood vulti-blood-test && cd vulti-blood-test
git fetch origin && git checkout 6a7a7c4a
# the profile inside the installed app is used if there is one; else PROFILE=<a macOS development profile for org.vulti.blood>
sh scripts/test-now/mac.sh
```

After the script has run, two lines into the RESULTS (`W` is `~/vulti-test-now` where it was not set):
`git -C $W/blood/src rev-parse HEAD:std`, which must say `6535b33f4d0a…`, and `ls $W/blood/fork/std/k2-std`. The second
is NOT Linux's `afceeaef8cd7…`: a store's name follows the compiler's binary too. A Mac's was `c7cfb9f597e1…` once; whether a
second build from nothing says the same is worth knowing.

It installs nothing. It writes what is installed now into `installed.txt` FIRST (version, groups, entitlements, names
of files: copy it into the RESULTS, condition 3 above), and ends with the path of the .app and of a `-local.dmg`,
their SHA-256, and the lines that put the app in place: the old one is moved aside, not deleted.

Name and id: "Vulti Blood", `org.vulti.blood`, 26.46 with the build number of `release/version`. It TOUCHES the installed app's vault and keys (the same
folder, key service and groups). **If its last lines say "profile NONE", it does not find them, starts as new and has
no AutoFill: do not install that one over a vault anybody wants back.** A build beside the installed app, touching
nothing: `mac.sh` does not make it; the block in "Extensions" above does ("Vulti Blood Try", its own folder and keys),
and it is right for a plain app test too.

Check first:
1. It starts and shows the vault that was there, or Add vault; note which.
   A screenshot of the open vault shows it. System Settings, AutoFill & Passwords, Set Up Codes In has Vulti Blood;
   and the app that had the 2FA links before still has them (`mac.sh` prints how to ask; if not, choose that one
   again and write it down).
2. Add vault with a picture, save it twice, Next, choose it again, Save a backup.
3. A login, a note, a photo; quit; start; Unlock with picture and name: all there.
4. The same picture and another name: the decoy.
5. Close the lid for a minute: locked after.
6. Copy a password; the menu bar's Get.
7. An iPhone of this tree beside it: Add device, both ways.
8. Anything that ends it: the crash log whole, and `log show --last 5m --predicate 'process == "vulti-blood"'`.

Known: Safari's extension and AutoFill are in this build when the Mac has their profiles ("Extensions" above says how
to see which, and what to try). The browsers' extension files are inside, with the experiment's own id. Unreviewed; it reaches public relays when used.

### iPhone
(the shell session)

From the same checkout as the Mac's: main 6a7a7c4a, build 4435, with the same new guide to look at.

**The script has not run to its end on a Mac**: the iOS agent took its steps from f90621f26, let Xcode build unsigned and signed by
hand. On Linux: both libraries compiled (not linked by Xcode), the type check green,
a vault made and opened again by script without a screen. Needs what the Mac's does, and XcodeGen, Xcode with the
iOS 26.2 SDK or later signed in to the team, the iPhone by cable with Developer Mode on.

```sh
# with the watch app inside: after step W4 of "Apple Watch", in that shell:
#   export VULTI_WATCH=$V VB_WATCH_ARCHS=arm64_32 VB_WATCH_FLOOR=10.4
# W3 to W5 leave their own compiler in no PATH of this shell; the script takes its own
xcrun devicectl list devices
sh scripts/test-now/iphone.sh DEVICE        # DEVICE: the udid
```

It writes `installed.txt` first (condition 3 above), builds and signs with Xcode's managed profiles
(`-allowProvisioningUpdates`), installs nothing, and ends with the path of `VultiBlood.app`, its SHA-256, what is
inside (AutoFill, Share, the watch app) and the two `devicectl` lines that install and start it.

It is `org.vulti.blood` 26.46 with the build number of `release/version` (the script stops if the app says otherwise), and goes
OVER the installed app, its vault and its keys, as an update of it: allowed (decision 89),
under the four conditions at the top of this part. There is no trial build
for a phone: `org.vulti.blood.screens` has no profile and the scripts refuse it.

Check first:
1. It starts and shows the vault that was there, or the first page; note which. **"Device key changed" is a fault:
   stop and write it down.**
2. Add vault with a picture, backup, a login; kill the app; Unlock again.
3. The decoy by another name.
4. Send it to the background: locked at once, and nothing of it in the app switcher.
5. Scan a code with the camera; add a photo from the library; save a file.
6. Settings, Passwords, AutoFill: "Vulti Blood" on; fill a login in Safari.
7. Share a photo into it.
8. Add device with the Mac of this tree, on one Wi-Fi and then over a phone network alone (iOS judges the relay's
   certificate: its first time on a phone).
9. The watch, if it is inside: the watch part's list below.
10. A crash: Xcode, Devices, the log whole.

Known: the watch pages have never run on a phone; whether iroh and the relay's certificate check have is not told (the first unlock with the Mac: which road, not said). Unreviewed.

### Apple Watch
(the Apple Watch session; its file is `reports/watch/test-now.md` on `vulti-wip/watch-phone`, aa2ea808c.)

**Next: W4's red icon lines (the three at its end), then W5a, the unsigned build; neither needs a watch, the owner or Apple's
account.** Into the RESULTS: `build-unsigned.txt` whole if it fails; else its last 20 lines, the size of `VultiWatch` in
`$W/dd-unsigned/…/VultiWatch.app` and `nm` of it `| grep -c vb_mac_`. W2 may be run once more, a minute: its script is
mended. The compiler already built in W3 stays for this test.

2026-12-31. For the iOS agent, from a clean checkout of the train's tree (071fb4fd0). `arm64_32`: every watch from Series 4 on runs it. `armv7k` is not
built: those watches (to Series 3) stop at watchOS 8, below the released app's own floor. Development signing only; nothing is uploaded. Test vaults only.
**On the Mac so far (31 December, the iOS agent; `reports/handoff/ios/QUEUE.md`, 43):** no physical watch is seen; W2's facts are as wanted; W3 and W4 ran to their end, and
Apple's linker took the core: `libvulti_blood.a` is `arm64_32`. **Next, with no watch and nothing asked of Apple's account: W4's red icon lines, then W5a.** W5 and W6 wait for
the watch and the owner's yes. On Linux: the core's `arm64_32` code under emulation (`arm64-32.md`), the text steps of `drop-in.sh` on this tree, and
the Swift wrapper compiled for a 32-bit target.

Must be there: Xcode 27.2, Python 3.11, the team 243DQ8379V signed in to Xcode, a clone of vultisig/blood and one of vultisig/vulti; the iPhone by cable, the
watch paired with it, on the wrist and unlocked, watchOS 10.4 or later, Developer Mode on (watch: Settings, Privacy & Security, Developer Mode; it restarts).

```sh
# W0. Set the first three; run all of W0 to W6 in this one shell, from the checkout's root
export T=$PWD BLOOD=/path/to/vultisig/blood VULTI=/path/to/vultisig/vulti
export W=$HOME/vulti-watch-now V=$HOME/vulti-watch-now/vulti; mkdir -p $W/seed

# W1. Which watch: physical ones alone, never a simulator. Expect one line with watchOS 10.4 or later and developer mode enabled
xcrun devicectl list devices --json-output $W/devices.json >/dev/null; xcrun simctl list devices --json > $W/simulators.json
python3 - $W/devices.json $W/simulators.json > $W/watch.txt <<'P'
import json, sys
sims = {d["udid"] for all in json.load(open(sys.argv[2]))["devices"].values() for d in all}
for d in json.load(open(sys.argv[1]))["result"]["devices"]:
    h, p = d.get("hardwareProperties", {}), d.get("deviceProperties", {})
    if h.get("platform") != "watchOS" or h.get("reality", "physical") != "physical" or {h.get("udid"), d.get("identifier")} & sims: continue
    print(h.get("udid"), h.get("productType"), (h.get("cpuType") or {}).get("name"), "watchOS", p.get("osVersionNumber"), "developer mode", p.get("developerModeStatus"))
P
cat $W/watch.txt; export WATCH=$(head -1 $W/watch.txt | cut -d' ' -f1)
[ -n "$WATCH" ] && echo "watch: $WATCH" || echo "NO APPLE WATCH IS SEEN BY THIS MAC (simulators do not count). W2 to W4 and W5a go on without one; W5 and W6 do not."
# Not seen? Watch on the wrist, unlocked, near the iPhone; iPhone unlocked, by cable, trusted; Bluetooth and one Wi-Fi for all three; Xcode, Window, Devices and
# Simulators open on the iPhone: the watch comes under it, and asks to trust the Mac. Only then has the watch its Developer Mode switch. Then W1 again

# W2. The SDK's facts, a minute. Keep the output. Stop only if "floor 10.4" is refused, timespec is not 8 with tv_nsec at 4, or getentropy does not link
git fetch origin vulti-wip/watch-phone; mkdir -p $W/look/watch; git show FETCH_HEAD:watch/arm64-32-mac.sh > $W/look/watch/arm64-32-mac.sh
sh $W/look/watch/arm64-32-mac.sh $W/look/out sdk 2>&1 | tee $W/sdk.txt

# W3. The compiler for this target (once; not the app's compiler). One already built from 58cbbf01 (with the perl line) or 7db3d811
#     does as well for this test: go on with W4. For the next build: git -C $BLOOD worktree remove --force ${W:?W0 first}/src; rm -rf ${W:?}/bin ${W:?}/std ${W:?}/cache ${W:?}/cache-seed ${V:?}, then W3 and W4
curl -fL -o $W/seed.tgz https://github.com/anomalyco/blood/releases/download/v0.0.27/blood-0.0.27-macos-arm64.tar.gz
echo "cc95dee3f8a31e936fe7514a99278d6b0498cbb72079a117b37cb08515e1ce2a  $W/seed.tgz" | shasum -a 256 -c && tar xzf $W/seed.tgz -C $W/seed
git -C $BLOOD fetch origin vulti/targets-watch && git -C $BLOOD worktree add --detach $W/src 826127a618393ef7feab27199bdf5f9004081d37
unset BLOOD_STD_STORE BLOOD_DB BLOOD_CPU BLOOD_LTO BLOOD_CC BLOOD_RELEASE_CC BLOOD_LIBLLVM; export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
mkdir -p $W/bin; (cd $W/src && BLOOD_CACHE_DIR=$W/cache-seed $W/seed/blood build --release blood.drive.main -o $W/bin/blood)
(cd $W/src && BLOOD_CACHE_DIR=$W/cache $W/bin/blood build --std-store $W/std)

# W4. The watch app's sources with the Blood core in them (a fresh copy each time)
git clone $VULTI $V && git -C $V checkout --detach fd40ba83ed9e228facafff53b1f6b2c90b1c0f21
(cd $T && PATH=$W/bin:$PATH BLOOD_STD_STORE=$W/std BLOOD_CACHE_DIR=$W/cache VB_BLOOD=0.0.27 FLOOR=10.4 watch/drop-in.sh $V watchos-arm64_32)
lipo -info $T/target/watch/device/libvulti_blood.a        # arm64_32
# The red icon and signs, not the released app's gold: a tree from before has it not in its drop-in.sh; done twice it does no harm
git fetch origin vulti-wip/watch-phone; git show FETCH_HEAD:watch/brand-watch.py > $W/look/brand-watch.py; python3 $W/look/brand-watch.py $V $T
git fetch origin main; mkdir -p $W/look/checks; for f in brand.py brand.sh; do git show FETCH_HEAD:checks/$f > $W/look/checks/$f; done
sh $W/look/checks/brand.sh $V/apple/Watch/Assets.xcassets/AppIcon.appiconset/icon-1024.png        # "0 faults". A fault: STOP, the icon is gold

# W5a. With no watch: does it compile and link? Unsigned, for no device. (With a watch, skip it)
(cd $V/apple && xcodebuild -project Vulti.xcodeproj -scheme VultiWatch -configuration Release -destination generic/platform=watchOS -derivedDataPath $W/dd-unsigned \
   ARCHS=arm64_32 ONLY_ACTIVE_ARCH=NO CODE_SIGNING_ALLOWED=NO build) 2>&1 | tee $W/build-unsigned.txt | tail -20
lipo -info $W/dd-unsigned/Build/Products/Release-watchos/VultiWatch.app/VultiWatch        # arm64_32

# W5. Build and sign for development: org.vulti.blood.watch, companion org.vulti.blood
# ONLY the scheme VultiWatch: VultiPhone in the same project makes an iPhone app under org.vulti.blood, which would replace the installed one
. $T/release/version
(cd $V/apple && xcodebuild -project Vulti.xcodeproj -scheme VultiWatch -configuration Release -destination "platform=watchOS,id=${WATCH:?no watch: W1}" -derivedDataPath $W/dd \
   ARCHS=arm64_32 ONLY_ACTIVE_ARCH=NO DEVELOPMENT_TEAM=243DQ8379V MARKETING_VERSION=$VERSION CURRENT_PROJECT_VERSION=$BUILD \
   -allowProvisioningUpdates -allowProvisioningDeviceRegistration build) 2>&1 | tee $W/build.txt | tail -20
export APP=$W/dd/Build/Products/Release-watchos/VultiWatch.app
lipo -info $APP/VultiWatch; codesign -dv $APP 2>&1 | grep -E "Identifier|Team"; nm $APP/VultiWatch | grep -c vb_mac_; nm $APP/VultiWatch | grep -c uniffi_vulti      # arm64_32; org.vulti.blood.watch; more than 0; 0
python3 $T/watch/words-watch-local.py $V --check $APP

# W6. Onto the watch, and start it
xcrun devicectl device info apps --device ${WATCH:?no watch: W1} --bundle-id org.vulti.blood.watch | tee $W/installed.txt        # what was there, into the RESULTS
xcrun devicectl device install app --device $WATCH $APP
xcrun devicectl device process launch --device $WATCH org.vulti.blood.watch
```

The iPhone app with the watch app inside, as the released one: after W5 (it registers the watch, whose profile this build needs too), in the same shell, from a
checkout that has `scripts/test-now/iphone.sh`. `W` and `BLOOD_SRC` are said for that script alone: it uses the name `W` for its own folder.
While no physical watch is seen, leave this out and build the iPhone app without `VULTI_WATCH`: signing the watch app inside may want a registered watch.

```sh
export VULTI_WATCH=$V VB_WATCH_ARCHS=arm64_32 VB_WATCH_FLOOR=10.4
W=$HOME/vulti-test-now BLOOD_SRC=$BLOOD sh scripts/test-now/iphone.sh DEVICE        # "inside" has to name Watch/VultiWatch.app
# after the iPhone's two devicectl lines, the watch gets the app from inside the one just installed (in place of W6; PHONE_APP: the "app" line's path)
xcrun devicectl device install app --device $WATCH $PHONE_APP/Watch/VultiWatch.app
xcrun devicectl device process launch --device $WATCH org.vulti.blood.watch
```

Check first:

1. The icon on the watch is the red shield, and the key on the first screen is red: nothing is gold. The watch app starts and says "Add on your iPhone", not "Set a passcode" (then the watch has none), and is still there after 10 s.
2. iPhone app `org.vulti.blood` of the same tree, a test vault open: Add device shows "Apple Watch".
3. Choose it: the watch asks "Help … unlock?"; yes: "Added", then "Ready"; the iPhone says "… added".
4. Lock, Unlock, the name, both apps in front: "Unlocked with … (UWB)" or "(Bluetooth)". Seconds from the tap to the list, three times.
5. The same more than 3 m away: the code to scan comes after about 3 s, and the vault does not open.
6. A login with a 2FA code, vault locked: Get on the iPhone shows the code, "from …"; the same as another authenticator's at that moment? The watch itself shows no code, only "Code sent":
   it gives its piece, and the iPhone makes the code by its own clock.
7. Watch off the wrist, or its app closed: no answer.
8. Quit the watch app, start it again: "Ready", and it still helps.
9. On the watch, stop helping: it goes from the iPhone's list.
10. Anything that ends the watch app: its crash log whole, from Xcode, Devices.

Known not to work, or not known:

- Without the iPhone app of this tree, under `org.vulti.blood`, the watch app shows its first screen and nothing more. The iPhone app now on the owner's phone has no watch part.
  It may be replaced (decision 89, under decision 82's conditions). Until it is, W6 shows checks 1 and 10 alone. W0 to W6 install nothing on the phone.
- The core is a library for `arm64_32` on the Mac, but no app has been linked with it yet (W5a says), and it has never run on a watch.
- Blood's own time of day is off by 179 years in what the Mac's present watch compiler makes (58cbbf01, 7db3d811); 826127a6 has it right. The watch app does
  not use it: all its dates come from the Swift.
- A processor fault in the core ends the app with no message of ours.
- After new keys the watch is left out and has to be added again. "This device, a watch and a QR code" at setup is not there.
- The speed on a watch is not known. The released Vulti app and its watch app are other apps, and are not touched.
