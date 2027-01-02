# Test now: every platform's package, where it is and what to do with it

The owner, 31 December: "get all platforms ready to test as fast as possible". One page, kept by the release
session. **Test builds, for made-up vaults only**: no cryptographer has reviewed this; nothing here is signed with
the owner's identities, uploaded to a store or published beyond workflow artifacts in this repository.

**27.8 and 27.9 were not handed out from here.** 27.10, 27.11, 27.12, 27.14, 27.15 and 27.17 went to the owner's own devices alone, by the owner's word, before their long checks had ended (decision 128). Everybody else stays on 27.6.

## 27.17, `53a1837c1e8b8167919ada2e11b4ee2c8824cdb8`, for the owner's own Mac, Pixel, Galaxy Watch, Linux computers and servers alone

Made-up vaults only. Not for an iPhone or an Apple Watch, and for nobody else. On the Pixel: a fresh backup first, install over, never uninstall. In the release session's chat, with a page of steps:

| | SHA-256 | Not tried |
|---|---|---|
| Android (arm64), unsigned | `6b292c5809067c2017deb25e3f22588c26f01f57cb6e5e8a3c6ea756c7965f05` | this package has never been started on an arm64 device |
| vulti-agent, linux-x64, linux-arm64 | `05aae2ec28ea34401cadac6401fc8d6633951487cc769277801f050bc241d425`, `f188cf68a284e87a0d6faa9b8ecf4a442feb24b3035b7e0eb3e27e234169e35b` | a real arm64 machine |
| Linux x64 `.deb`, `.rpm` | `8aee88c5bddd753abd483e020aa596605e6ae9f13f05f7de3dd118800edcd23f`, `c2b3e560428864188677549d31d5f779fab6343f2f145dd382ec4103c96b6b72` | green, whole: every walk, updates from 27.15, 27.10 and 27.6 48 of 48, the files' times 17 of 17. Not tried: a real computer, its graphics card and camera, a window on Fedora |
| Linux arm64 `.deb`, `.rpm`, in the Linux session's chat | `ec827720d6753156f3053005b9eff9ffb330c7e5c54659198228145ffa228050`, `1b916ce8c9cf22f3aa6f6b93a06fd46888fa3af95cbf6ed8a9f7c9294c8b029c` | the `.deb` was built, installed, unlocked and saved on a real arm64 machine ([run 53318807863](https://github.com/vultisig/vulti-blood/actions/runs/53318807863)). Not tried: the `.rpm`'s install, an update, the other walks, a person's computer |
| Wear OS (arm64, 32-bit), signed with the test key, in the Wear session's chat | `d732e417ce18133dc00deeafed22a553c524dc929b6521a459402a52cd59a701` (unsigned `4c862935ff3bdb953f25a7bd25f3c1f3549ed224bf7747aab7152739b5fc2b08`) | this package has not been started, nor put over an older one; a real pair |

27.16 had no package from here.

## 27.15, `c7461c6aa35e66006bce6aceed2e045db2d4abe6`, for the owner's own devices

Made-up vaults only. In the release session's chat, with a page of steps; the watch's in the Wear session's. **Phone and watch: both to 27.15.**

| | SHA-256 | Not tried |
|---|---|---|
| Android (arm64), unsigned | `18bae5b88b10d320a893ad58e45cc7ee03c702de2c22474fe0d17287993389c6` | this package has never been started on an arm64 device |
| Linux x64 `.deb`, `.rpm` | `262138041c49f9673b6e36c7cfd99c5956278bee04d188c91cd2027f207665d4`, `ebad80dcfc923bfb317406e566d0ba3b83c54c2ec1e6a3ae05bcb68b1e4a7e2a` | its own walk is through, whole and green: updates from 27.6, 27.10 and 27.12 48 of 48, 100 of 100 unlocks. Not tried: a real computer, its graphics card and camera, a window on Fedora |
| vulti-agent, linux-x64, linux-arm64 | `ef2d490514aef8921465361b65f7d61d92b86aede62468298d6d286ea5123d15`, `a6db06e79c9be86fa40112b702a225528fe465224a287c814d5c9294e398b34c` | as 27.14's |
| Wear OS (arm64, 32-bit), signed with the test key, in the Wear session's chat | `2567973e677d6db4a0dddf85ec8990bd6dc8f6f71d57ebcf4d33f19b39482e8c` (unsigned `01912fe852410b5741c959b00bef9c81b29b3c497b52aa12c738efe7859edac6`) | this package has not been started, nor put over 27.11 or older; a real pair |
| Windows x64, arm64, TEST packages: [run 53298279500](https://github.com/vultisig/vulti-blood/actions/runs/53298279500), signed in to GitHub, to 16 January 2027 | x64 setup.exe `75b26164154e3742f71ee677939160276e7272d43437bb186699b9aef3407ac3`, .msi `662f4e6e5b8607930e54f7c1470e4ddd5185cca971dc744626c9a23230a3156d`; arm64 setup.exe `56d8ea5d7f647f279d0ccace40056892eef9e741d3b4123d2263fd503cad090f`, .msi `90d0bd95389bf608d4c523c4371dc2b08f4884717e258db40c2090387a6b8663` | all four runs green on both processors, updates over 27.10 and older too. Not tried: a person's own PC, its graphics card and camera, two PCs; a release build's vault (Windows Hello). Several accounts on one PC: still being tested |

After adding the watch, close its app and open it once, or no notice comes (mended in 27.16).

## 27.14, `15e70a4920d684834f45e959cfd831b170bb3212`, for the owner's own devices

Made-up vaults only. In the release session's chat, with a page of steps:

| | SHA-256 | Not tried |
|---|---|---|
| Android (arm64), unsigned | `3746db3f5b237e90f408072936b55c7599f6730bb70fc035eb3bce0777faf12b` | this package has never been started on an arm64 device; 27.6 to 27.14 |
| Linux x64 `.deb`, `.rpm` | `9ffbee80247a1fd100164e51e150bc301176185b250669bd1101d5a62874afae`, `f151ab5e7705deaef0b12275780f5526ea1eb9c596c31458856a94b47a6c6e0b` | 27.14's own walk; the last that is through is 27.10's |
| vulti-agent, linux-x64, linux-arm64 | `3d4e1d796ff8dbb6c458b43fc4ee1fd4ec6ab6ce87569b3c52117b0ab84f780d`, `2b1363da6fd2c6aa003bd272c4e12fa3e82ec53bdf56d08add604ad97c8f530e` | a real arm64 machine; 27.10's packages, the same program but for the number, were run with an owner |
| Windows | none before 27.15: the cause of 27.10's red is found, and is mended there | |

The extension is laid in Downloads by the app. Linux arm64 is held back: only started and unlocked under qemu. The web page stays at 27.6.

## 27.6, main 1270bec49 (built from 60619c3ce8b52313bd718efb79ba6917565a41a5, the same program)

**27.6 is the build for everybody, for made-up vaults. Not for an iPhone: that gets 27.7, and not before the list in the simulator is done.** Put it over what you have; never remove an app to update it: its vaults go with it. Devices of one vault: all of them to 27.6. After an import or a change of many logins, keep both devices open until the other one shows them all.

| Platform | File, SHA-256 | Install | Stands, and what nobody tried |
|---|---|---|---|
| Linux x64 | in the Linux session's chat: `vulti-blood_27.6_amd64.deb` `799454bde37045c6bc21a5e84bd13040019d236f983d53f99ecbf0f7f821de36`; `vulti-blood-27.6.x86_64.rpm` `d31645153e7fc67e32908cfde792c2e28bbb44e9951de8a2be02952a1a7e1a02`; `.AppImage` `bb71b691e0a2a35f30cb6bcdce64be9ff51c04698458f581a3dbda5cbfdbfafa` | `sudo apt install ./FILE.deb`; `sudo dnf install ./FILE.rpm` | every walk green at its first run; 100 of 100 unlocks with the other device; real updates from 27.4, 27.3, 4463 and 4448, 64 of 64. Not tried: a real computer, its graphics card and camera, a window on Fedora |
| Linux arm64 | the same place: `.deb` `c97c5051f14617a3009851ed642a1cfabd02749b596d793cb555e411c32b8579`; `.rpm` `35772801524ca2fe7d96a88166821ef7d329205d8dbfb127def9708368ee65a2`; `.AppImage` `63cdcd172eed430e4d1ebb7fe4aac6b431aea26118cfe23dde4d00040777a21c` | the same | starts; no more than that was run |
| Windows x64, arm64 | [run 53245735348](https://github.com/vultisig/vulti-blood/actions/runs/53245735348), signed in to GitHub, to 16 January 2027: x64 setup.exe `5d5884ed0ab19e24709f8ead1ecc5e94947b8a402658e5434cfe50a633a33484`, .msi `0741890cd570067d250e2d42a92cd2ae3dd0016adc2aba840c196fab8e55f8c8`; arm64 setup.exe `5a45b370f41106c8c418cf555bce8d64b715f4368f2a586f8b48471907aa082e`, .msi `c043372de4824c4a7f828fa6f69376aac76860e6a5cedbf38b1d80a29a193280` | the .exe or the .msi, whichever you have already | all runs green on both; updates over 27.5, 27.4, 27.3, 4463, 4448 and 0.0.1 keep the vault, by EXE and MSI, the real 4448's vault among them. Not tried: a release build's vault (Windows Hello), a person's own PC, Ctrl+N, Ctrl+comma, Ctrl+F and Ctrl+L on ARM. Several accounts on one PC: still being tested |
| Android (arm64) | in the Android session's chat: the test APK `fe5ed5ea046ccd738afee3226a1b43d566686fe3ad39001650375b88dde3177d` | `adb install -r FILE.apk`, over this table's earlier ones. An app that was built on another machine refuses it: then stop, and remove nothing | updates over 4448 (Android 14), 4463 and 27.3 (Android 16) keep the vault and its logins, on emulators, with vaults that test libraries of those builds made; twenty saves, all there; a second device added, and one unlock by it, its code pasted. Not tried: this very package, a real phone |
| Wear OS | an app of its own, beside the Android one; in the Wear session's chat: `vulti-blood-wear-27.6.apk` `90f784b1db1fc24a74717e3ec9306c602b666081e1b12043a26aa9210af1d5f3`; a 32-bit watch, by a compiler that is not the pinned one: `vulti-blood-wear-27.6-32bit-TEST.apk` `5084085338dbf9bcf834541f6d4c959d9bf2861fa4278ea3d25f438f810cef7b` | `adb install -r FILE.apk` | updates over 27.4, 27.3 and 4455 keep the vault, 9 of 9 each, on an emulator. Not tried: a real watch, and a watch added from the Android app there |
| Browser extension | the app lays it in Downloads by itself; the zips in the release session's chat: chrome = edge `7f8d2a6cf1cb51e96b571401c48f13e14fbf52f0156a4c78241d5285500fde09`, firefox `8f25750199c3d7af2722dbcca3c6babf35c516a3b34076bb2b2e51e42134c8d7`, try `37cdf52b7a0c19f0a06066bc23368b8812756ac8f91fe5179fbeffe48e4cbfb9` | over the old one, then Reload on the extensions page | updates over 27.4 and 4448 good in Chromium, Edge and Firefox; 174 of 174 sites in each; codes from another device 37 of 37 in Chromium and Edge, 35 of 35 in Firefox; the several-logins case 13 of 13 in each. One red, in Firefox with a locked vault (s091): the test looks too seldom to see the fill before the page leaves; the login was made, and 27.5 does the same. Known, not new: with the popup left open, or a typed login waiting for Save, an app that was quit is started again. Not tried: a person's own browser |
| Web app | <https://vultisig.github.io/vulti-blood/app.html>, "27.6" in the app, "Build afe53bbf" at the foot (`demo.wasm` `909350c47d01cad785355a3312cf047a7398d2787d5501d4c37c0ce793ddaad7`) | nothing; reload if it looks old | its suites whole, a vault of 27.5's page opens in it. Not tried: Safari, a phone, a screen reader, the address from outside |
| Mac, iPhone, the owner's Pixel | by their own agents (their queues) | | |

**New since 27.4:** a watch added from the Android app; not tried with these packages, and on no real phone or watch. On emulators, with earlier builds of the same code, it was added, unlocked with the watch, gave a one-time code, was stopped and added again. Known: while the watch waits for the tap, the phone's own code is sometimes not shown beside it; with a second phone of the same vault near, an ask can take 7 to 11 seconds longer. Mended: on Android a screen lock that was set after the app's first start (on the iPhone the same, by reading alone); small mends in how devices keep in step.

**Sharing with other people is not released: share no vault that matters.** Known: 1,000 logins arriving at once hold the receiving device for some 2 s; a deleted login that came back is not seen any more, not proven on whole apps; a large change from an earlier app over a slow line may stand still: lock and open the device that made it; the question for a code takes no
Close in its first three seconds; that a key's or a backup's file is never written over has not been seen on a real iPhone.

## 27.4, main d739f3969 (built from 94b68af13423635584f9269f21a3e6fc0827e8ca, the same program)

**Before 27.6, which takes its place. 27.5 was not handed out, but for its web page.** Never remove an app to update it: its vaults go with it.
It says "27.4" in the app. Updated here from 26.46 (4448), 26.46 (4463) and 27.3, each with a test vault that opened afterwards.

| Platform | File, SHA-256 | Install | Stands, and what nobody tried |
|---|---|---|---|
| Linux x64 | `vulti-blood_27.4_amd64.deb` `2065de4515048b87738e808465d261f98cdd1114eb46c2223e34cee477231f03`; `vulti-blood-27.4.x86_64.rpm` `978868838b4bf0ba0c04ac6c60a4ebd2a885fff6a50cd3ffe4da5a232df6f5fc`; in the Linux session's chat ; `vulti-blood_27.4_x86_64.AppImage` `77cc2515f9285682249c832fb6f21babda3291e0f7767d579f052517d444e3e0` | `sudo apt install ./FILE.deb`; `sudo dnf install ./FILE.rpm` | every walk green; 100 of 100 unlocks with the other device; two that dial at once keep one link, 20 of 20; real updates from 4448, 4463 and 27.3 by apt and rpm, 48 of 48. Not tried: a real computer, its graphics card and camera, a window on Fedora |
| Linux arm64 | `vulti-blood_27.4_arm64.deb` `cac6f484c8838ea5384eaea07e1f71168dd91ab095205ed57efbe567012d1dd4`; `.aarch64.rpm` `c0c1268d8f9ebf10d48ee291cb9d8abefb96f7f492713b5424296c30fe399bde`; `.AppImage` `5ada418ca30173436e78ff7676f81608539c155003753638cf95fe01d549a459`; the same place | the same | starts; no more than that was run |
| Windows x64, arm64 | [run 53202809058](https://github.com/vultisig/vulti-blood/actions/runs/53202809058), signed in to GitHub, to 15 January 2027: x64 setup.exe `2633521f27ea8e5ec7298b8b73a32cb481c6e47e120f166930489cd45ce9a133`, .msi `572a5a4042c00f1ee125f614f7e35dc0cfc3c9d3ff96c4e2bb2b9824e5243dac`; arm64 setup.exe `af999ac1f1ebcaeba022cc1559b635cb9853a088b2fb59deaabe0d142e5eaffb`, .msi `585edf37c533e0cd49819191ea17697517f7317f0edbf8c75ac67578347df411` | the .exe or the .msi, whichever you have already | all runs green on both; the real 4448's vault, picture key and login open in it, by EXE and MSI. Not tried: a release build's vault (Windows Hello), a person's own PC, Ctrl+N, Ctrl+comma, Ctrl+F and Ctrl+L on ARM. Several accounts on one PC: still being tested |
| Wear OS | in the Wear session's chat: `vulti-blood-wear-27.4.apk` `f574e171b4d93f83c55aaa3c9923c8f07b47bdd058429ebcce541ca14ad040d8`; a 32-bit watch, by a compiler that is not the pinned one: `vulti-blood-wear-27.4-32bit-TEST.apk` `3d54321b1a291fff2c25344685ad9b9e661d6964e22a1621ac25eb26d1fb4002` | `adb install -r FILE.apk` | starts, updates over 4455, 4463 and 27.3 keep the vault, 9 of 9 each, on an emulator. Not tried: a real watch |
| Browser extension | the app lays it in Downloads by itself; the zips in the release session's chat: chrome = edge `c719e778bd804c7561cb08c23b7d3c5197e402f1619c2b0ad4320aab48e29cc6`, firefox `c2e77d577a82e57bc240e69017fb1c91128b08f44ccb19e0924322efd8b81396`, try `af8174402a9ec0c0ff41f967878cd19dff6c4bbbb1934edbd625a2962867dd26` | over the old one, then Reload on the extensions page | updates over 4448 and 4463 and 174 of 174 sites in Chromium, Edge and Firefox, good; codes from another device 37 of 37 in Chromium and Edge, 35 of 35 in Firefox; the several-logins case 13 of 13 in each. a code right after the update, in a page left open: good in all three. Not tried: a person's own browser |
| Mac, iPhone | by their own agents (their queues) | | |

**New since 4448, the most wanted first, with test vaults:** two devices opened at the same moment: one link, and both in step. A code for a site with several logins, one picked late or after a
lock: it is asked for and comes. Save and at once away, twenty times, on a phone above all: nothing is lost. Two keys or backups saved on one day: two files. A phone that is left locks after 15 minutes, not at once.

**Sharing with other people is not released: share no vault that matters.**

**Known in 27.4:** the question for a code takes no Close in its first three seconds, so that nobody declines by accident. 1,000 logins arriving at once hold the receiving device for some
2 s. Android: a screen lock that is set after the app's first start: making a vault says "device key" until the app is ended and started again (mended in 27.5). iPhone: that a key's or a
backup's file is never written over has not been run on an iPhone. The Windows TEST packages have two parts on that no cryptographer has read (below).

## 26.46 (4463), main 6714d332f4c3498a94b899d9a16e721f0994e317

**Before 27.4. 4463, and 26.64 to 27.3, were never handed out to everybody.**

**How a build is called:** from 26.64 on by one number, YY.BUILD, which rises with every build (decision 103): 26.64, 26.65 and so on, and from 27.1 again in 2027, in the app, in the files' names and here.
Every build before it said 26.46, and is told apart by the number behind it: 4448, 4463. 26.64 is the one after 4463.

Begun 1 January 2027, 12:30 UTC, every platform, in place of 4459, 4461 and 4462. Toolkit cffac068, the compiler as before. Packages for everybody come with the candidate. The web page alone is out already. Use devices of one build together. **The Mac and the iPhone alone are the exception**: their agents build and try the
build that their queues name, the pair alike, with the extension that the Mac app lays in Downloads itself.

**Mended in it; builds up to 4462 have these two faults:** an unlock with the other device that hung when a code was read from a picture as the Scan page opened by
itself (the web app, 5 of 78 runs at 4459; the installed Linux app never, 100 of 100); and on an iPhone, the app that used a whole processor core after the system had taken its
network connections back. **Files of 4455, 4459, 4461 and 4462 that somebody has already: leave them uninstalled.** Somebody who has one installed stays on it until the candidate is there; never
remove an app to go back: its vaults go with it.

**Known in 4463:** after you have shared a code press Done, or the next ask waits unseen. A login picked from the browser's list after the computer has locked, or a minute after
Get, may ask nobody for its code: Back, Get again, pick. Android: a keyboard hidden with Back does not come back at the same field (tap another first); the camera is not
full-screen. And "Known faults and open points" below, where no build is named that mends them.

To try with 4463 and later, the most wanted first, with test vaults: 1. Both phones: a large vault, a login saved and at once the home screen, twenty times; the same with the app
swiped away right after Save; start again: every login is there. 2. In RELEASE builds: make a vault on two devices on different networks: some 5 s, in TEST builds
(Windows TEST, `mac.sh`, `iphone.sh`) too since 4462. 3. Lock the laptop, wait a minute, ask for
a code with the phone open; then with both locked.

4455 (a02a426e) was the candidate for an hour and is dropped: a vault on two networks took 142 s in it, against 4 s in 26.9. Rows that say 4455 have that fault.
All its checks have since been green, so it is the newest build that has passed everything (`release/green`); the candidate has to do the same.

**Two parts of the link between devices wait for a cryptographer** (iroh's direct way, `reports/net/iroh/path-nonce.md`; one link over every way,
`reports/net/ways.md`; decisions 95 and 96). They are **off in release builds**, and a release build with one of them on is refused. They are **on in test
builds**: the Windows TEST packages, and what `mac.sh` and `iphone.sh` make. So from 4455 on those three have code in them that no cryptographer has read
and that people would not get, and their link can behave differently from the candidate's. Made-up vaults only, there above all.

## The round: 26.46 (4448), main 9f0e2cdb81b63dcdef94c84a945e1481b256c9d7

Every platform is there since 1 January 2027, 06:45 UTC, but the Mac and the iPhone, which their agents build. Test packages, not the candidate: fast
gate 1060 of 1060 on Linux; the slow parts were not run on 4448 itself, but were green on 4447 before it and on 4450 after it, which holds all of it
(the coordinating session). The faults below name the build that mends them, for who still has an older one. The next round is the one above.
`release/green` stands at 4455 (a02a426e) since 1 January, 11:00 UTC: the slow parts, arm64, Windows on both processors and twenty onlooker runs are green there. Compiler 565f42c7, toolkit 7877893d. The Mac and the iPhone get 4462 (888a43ce), by their queues and both alike; 4448 if Xcode does not build that.

| Platform | File | Install | Try first | Stands |
|---|---|---|---|---|
| Linux x64 | in the Linux session's chat: `vulti-blood_26.46-4448_amd64.deb` `4a93201a2936e5a8f314f080cb84ed8ace48276c8350c60a1db0e337e5aebbec`, 8,242,748 bytes (4443: 8,224,688); `vulti-blood-26.46-4448.x86_64.rpm` `f4c7a1e3d68fbcf83ac742dce1ff48b75c0d165d648aa592ae49f276a903263e`, 8,681,169 (8,658,185); `vulti-blood_26.46-4448_x86_64.AppImage` `7001a4166819ac11affe96844207c2b4844d12ec6a9f240392be12c5b47defba`, 11,950,584 (11,909,624) | `sudo apt install ./FILE.deb`, or `sudo dnf install ./FILE.rpm`; over 4443 too | 1. A login edited, Save, and at once quit, or close the window, or log out: start again: the change is there. 2. On a slow network, right after the start, choose the key's picture: the picker opens at once. 3. Share with a second person. 4. Lock the laptop, wait a minute, ask for a code: the card is on the open phone at once | **done (4448)**, main 9f0e2cdb; check 0, red, notices in each; .deb 15 of 15, .rpm 13 of 13, over 4443 by apt; .deb and .rpm the same bytes on two machines. In windows, by scripts: the vault with Save and at once quit, close, end of the session 39 of 39 on X11, Wayland and in the AppImage; Chromium 33 of 33, also with the try zip in the installed app; first run, AI agent, sharing 36 of 36 (with 30 % of the network lost too), two and three devices, lists and codes, decoy, a full disk: every one whole. Three of them failed once and were whole when run alone: two test desktops had pressed into each other's app, no fault of the app. No real computer, no window on Fedora |
| Linux arm64 | the same place: `vulti-blood_26.46-4448_arm64.deb` `f47aed073f501e13615cbe226ed286f7e092c1bcd1459b85c63f3c07cdddc083`, 7,895,800 bytes (4443: 7,872,620); `vulti-blood-26.46-4448.aarch64.rpm` `91c49ea0b75b697c741b68ca04a8f09e2b7248fc9c4f45f9fc360ad10ff3bfda`, 7,893,893 (7,873,809); `vulti-blood_26.46-4448_aarch64.AppImage` `37469a26f6ad81d4b41229977df6797103e6f70a5b2777f96d4c2c59c8889da0`, 11,606,536 (11,586,056) | as x64 | as x64 | **done (4448)**; check 0, red, notices in each. Started under emulation at 4443; 4448 not said. **No window and no install by anybody: the first person to open it is the test** |
| Windows x64, arm64 | [run 53086379557](https://github.com/vultisig/vulti-blood/actions/runs/53086379557), signed in to GitHub, to 15 January: `vulti-blood-TEST-windows-x64` (20,865,510 bytes, 4443: 20,782,328): setup.exe `3081766d08ae03410067c94eeb3bc4aeadf98266d4f84e98da9c6b37702186ef`, .msi `b1a2e90334b22ee5c35b31f00455d4e83f9965f3ae62136f378a8c7d2fbef585`; `vulti-blood-TEST-windows-arm64` (19,637,550; 19,570,821): setup.exe `fd52c3d0a3550328da8bc0e161beca38176a97175aec38b6a4fd7cc127d02bd1`, .msi `01f77b01688e2326c28df75b439c5bed4802f9e2849a485c09334e241100117b` | unzip, run the .exe or the .msi, one of them; SmartScreen: "More info", "Run anyway". Without Windows Hello: the `.cmd` beside it | 1. A login with a picture of its own. 2. Lock the PC's vault, ask for a code on another device: the card is there at once. 3. Two devices linked: put the PC to sleep and wake it, then change its Wi-Fi: the seconds until they are linked again. 4. On a PC with a graphics card (no machine of ours has one): the home's rings turn and a small sky grows: is it smooth, does the fan start? 5. By nobody yet: Windows Hello; the PC restarted, the login is there | **done (4448)**, exactly main 9f0e2cdb; on real Windows, both processors alike: .exe and .msi each installed, used by the script and taken off, 68 of 68; the release build 13 of 13 each; keys, bell, rings, the text for an AI agent. Check of the release build 0 (the TEST packages have a test's door on purpose), red, notices there. In a run beside it: Save and the window closed at once, and Save and the session ended: the login is there, with 10,000 logins too. Not run: a login picture, a code asked of a locked device, two PCs. No person yet |
| Android (arm64) | in the Android session's chat: `vulti-blood-try-26.46-4448-arm64-test-9f0e2cdb8.apk` ("Vulti Blood Try", beside everything) `a0365ad4a07d12cb41e6253be9f748bf3280a805a60da11f03df6c9b2ca7a231`; `vulti-blood-26.46-4448-arm64-test-9f0e2cdb8.apk` (`org.vulti.blood`) `13a17ee0f6d6cf88948a52e97f96bd16fa991eb9ead6222dd28bdebeba11018f`; 14,428,633 bytes each (4445: 14,424,537) | `adb install -r FILE.apk`. **The second one over an app signed with another key (the Pixel's 4420) is refused; removing that app ends its vaults for good: "Android" below first** | 1. A login edited, Save, and at once Home; the same with the lock button, and with the app swiped away: start again: the change is there. 2. The phone locked, a code asked of it from another device: the card is there at once. 3. Open the vault with its key picture: how long does it take? 4. Show a share code, go to another app; back after 2 minutes it is there, after 16 minutes the vault is locked. 5. AutoFill in an app and in Chrome | **done (4448)**, main 9f0e2cdb; check 0, red, notices in both; scripts 61, none red. The same tree for x86-64 on the emulator (Android 14): the old vault opened, linked and synced; a login saved and at once Home, the app swiped away, Lock: the login was there each time (whether the first press on Lock took was not seen). At 4445: locked after 16 minutes, presses while the keyboard goes 6 of 6. Not run: a locked phone asked for a code, the time of the key's picture. **These arm64 files have been started by nobody** |
| Wear OS | in the Wear session's chat: `vulti-blood-wear-26.46-4455.apk` (64-bit) `25352b37be4e1404e82f85d8176febe3cc02f2c4b5946a6eab46d58d93c9fcac`, 4,150,920 bytes (4448: the same) ; 4448's, with the same core: `vulti-blood-wear-26.46-4448.apk` `598a0eb2c5e6dbc013c5fb84fe5be1be3349d47b93578722ece8cfc6df9606c9` | `adb install -r FILE.apk`, over any earlier one | A phone with the released Vulti 26.9 and a TEST vault (the Blood phone app has no watch link yet). 1. Join: a screen lock on the watch, worn, Vulti Blood open, Nearby devices allowed; phone: Add device, Watch; accept "Be a co-signer". 2. Lock the vault on the phone, open it with the app open on the watch: no scan. 3. Take the watch off: "Put it on your wrist", no help; back on, step 2 again | **done (4455), NOT the candidate (142 s to make a vault on two networks)**, main a02a426e; check 0, red, notices there. The watch's libraries are 4448's to the byte, which were counted whole, 0 wrong (504,564 cases, 1,190 recorded calls, memory, wipes, constant time), and which joined, gave a code and unlocked on two emulators. This very file goes over the earlier one on the emulator and starts, no crash, the share of before still there. Secrets looked for in 127 places in files, logs and crash reports: 0 found, three planted ones seen. Not run: a join with 4455, a real watch |
| Web app | see 27.4's table above | | | |
| Browser extension | the app lays it in Downloads by itself; the zips by the commands in "Extensions" (26.46.4461, attached in the release session's chat too: chrome = edge `1bd80d31c91e33a03fc3a32faadbba2806a98df6d25b94446c3e3038bd8e4b68`, 99,204 bytes, 4448: 99,094; firefox `a242d32f…`, try `73b2228a…`) ; **with an app of 4448 take 4448's**, in the same chat: try `47d2bffe3322575c2659f85cda34fcee64f55c9f5273a147df6e5fb624ae0d17`, firefox `91b3f1f25a84795ccc368139511f9a4437dd3f7264421f13a8ae6f22570c8829`, by the same commands from 9f0e2cdb | "Extensions" below: Settings, AutoFill, the browser; after a new app also Reload on its card | 1. A login whose code is on the other device: Get, close the popup, wait a minute, Share there: the code is in the page about at once. 2. The same with the popup open, but unlock the vault here instead: the code comes by itself, in popup and page. 3. Get on a sign-in page with the vault locked; then, with it open, change a password with Generate | **4461, the candidate, ON HOLD: take 4448's until the two questions above are answered**, main 60070f3f; zips built twice, the same bytes, check 0, red, the notices in each; a decline is told by the next popup too. Walked at 4461 on Linux by scripts, the same at 4459 and 4455: 174 of 174 sites in Chromium, Edge and Firefox, locked every site that does not need an open vault, two vaults 12 of 12 each, a code from another device 18 of 18, 18 of 18, 17 of 17; the try zip's own files 174 of 174 in Chromium. At 4448: walked on Linux by scripts, app and extension of that commit, the same source under test names: vault open 174 of 174 sites at once in Chromium, Edge and Firefox; locked, every site that does not need an open vault but one in Firefox (the fault below); two vaults 12 of 12 each; a code from another device with the popup closed 16 of 16, 16 of 16, 15 of 15. Nothing lost data. The try zip's own files in Chromium, with the app's code in a test program: a code from another device 16 of 16, 13 of 13 sites of every kind; the .xpi itself in Firefox fills 2 of 2 login pages, from a made-up app of the test's. The same sums on a second machine. The installed Linux package lets the try zip in, 6 of 6, and fills through it, 33 of 33. Not run: Safari, a Mac, Windows, Brave, a real network, a person |
| Mac | built by the Mac agent (its queue) | its script's last lines | "Mac" below, "Check first"; and in Safari and in Brave, the extension newly loaded, a login whose code lives on the phone: ask for the code, close the popup, wait 60 s, press Share on the phone, open the popup: the code is there within about 1 s, no "app did not answer" | next: 4462, main 888a43cea3a095dd16f2c95dad69f38d4ca85b64, on both or on neither. What it runs now: last told to us 4427 |
| iPhone | built by the iOS agent (its queue) | its script's last lines | "iPhone" below, "Check first"; and new in 4439, on no iPhone yet: save something, leave the app at once: the other device has it within 20 s though the phone is locked | as the Mac, one commit for both |
| Apple Watch | the unsigned build, no package (W5a), asked of the iOS agent on 4444 (its queue, 71: `reports/production/watch-apple.md`) | | | needs a real watch and the owner's yes |

**New since 4443, to try where the row has it, with a test vault:**
- Save and leave at once (4447): a login edited, Save, and at once: Linux, Windows: close the window, end the session; iPhone: swipe to the home
  screen, swipe the app away; Android: Home, the lock button, the app swiped away; Mac: Cmd-Q, the lid closed, sign out. Start again: the change is
  there each time. And press Save while another device's change is just coming in: the press is not ignored.
- A code from another device (4448): lock the laptop, wait a minute, ask for a code with Get or in the extension: the card is on the open phone at once.
- Opening with a key picture is sooner (4448), and "Choose your key" right after the start opens the picker on a slow network too.
- A login picture, on Windows and Linux (4446). Add device with a large vault (4446).
- A phone that is left (4445): show a share code, go to another app; back after 2 minutes it is there, after 16 minutes the vault is locked.
- Two devices, one open, unlock the other (4444): the list is in step within half a second. The list's foot says "Show QR".
- An iPhone with a paired watch and no vault offers "This device, a watch and a QR code" (4444), without a watch the row says "Soon". **Test vaults
  only**: a look for secrets left in memory is still owed on it.
- A share whose other side is silent ends after 10 s as "Sent. Not confirmed yet" (4441); a large file on its way does not hold up a code.

**New in 4442 and 4443, for the Mac and the iPhone:**
open a login, Edit, tap in a field; while the keyboard still comes up tap Done at the top, and in a page whose button stands on
the keyboard tap that one, ten times each: every tap is taken once, none twice. Finger on Done, move it well away, let go: nothing is pressed. Scroll
the list with the keyboard up, starting on a row: no row opens. Its bundles carry their notices and the iPhone its privacy manifest
(`reports/production/notices.md`); no Mac has built that.
Both opened: the seconds until they are linked; the same after five minutes asleep, and after Wi-Fi off and on at one side.
iPhone, with a test vault: lock it, go to a site with a one-time code and to one with a passkey: both are offered above the keyboard; delete the
vault: neither is any more. It starts on iOS 17. With the Files sheet of an export open, the file in tmp/vulti-save has the protection class Complete
(the agent reads it: a wrong one fails without a word).

**Known faults and open points:**
- Sharing with another person: the page may stay at "Sending" now and then, about 1 in 60 to a released app, though the logins have arrived. If
  seen: the time, and the app's log.
- Two devices opened together that stay without a link for a minute: seen in a test alone, and traced by two sessions to the test's script and not
  the app; the proof is running (run 53024651776). Should a person see it all the same: lock one, open it again, note the time, keep both logs.
- The first-run page and the guides have been seen on no real Mac or phone yet. The first-run page shows on a first start only.
- Wear OS: the watch helps only while its app is open in front; with the released Vulti watch app there too, the one on the screen answers.
  The 32-bit file has been started nowhere.
- **Every package up to 4446: after Save, a delete or a move, wait a few seconds before you quit the app, lock it, or log out.** A Save that still
  waited behind another one could be lost when the app was ended or the vault closed at once. By reading the mend (cd72e88f). Mended in 4447.
- Up to 4447: a locked device's ask for a code can come about 20 s late, or not at all. Mended in 4448; no need to report it of an older one.
- **Android and iPhone, 4444 or older: lock the vault yourself when you put the phone down.** While something was under way (a share code shown, for
  example) a phone that was left could stay open. Mended in 4445.
- Android, in these test builds, which allow screenshots: the system's app switcher keeps a picture of the last page, after the lock too (site and
  user name, no password). A reason more for test vaults alone. A mend for Android 13 and later is being made.
- Android: hide the keyboard with Back, tap the same field again, and no keyboard comes: **tap another field first, then this one**. In every build up to
  4455; being mended.
- Android: a copied password can stay on the clipboard longer than its minute when Android has frozen or ended the app: **copy something else after
  it**; the mend is not in 4448; it is in the new candidate (shown at 4455 on the emulator, app frozen and app ended). The first run's AutoFill row can stay grey though AutoFill is on (seen on the emulator); a cold start may be black
  for a moment; a crash leaves no report; no watch link. **A press is lost when the keyboard slides
  away while the finger is down** (on the unlock page's eye 0 of 6 were taken): press again; mended in 4445. Mended since 4439: the copy signs in the AutoFill and share sheet take a finger.
- **A PICTURE of another device's code** (a screenshot, Choose image) from an ordinary, not high-resolution, screen is not read at some lengths of the
  code, and says "This picture doesn't open a vault". Use Copy code there. Being mended.
- On a screen at 100 % (Windows at 100 %, a Mac on an ordinary monitor) the line between two rows of the list can be missing. Looks alone. Mended on
  main in 4450 (e073d616), which is in no package of this round.
- The list's Sort button and the one beside it have the same sign. Open.
- Windows: a login saved while the disk does not answer is not there afterwards, if the session ends then (Windows gives five seconds); the vault
  itself opens.
- Windows: a link after a sleep or a change of Wi-Fi: mended in 4443, please try. Shown on real Windows: the app is told of both. Not shown: two
  devices that find each other again after it.
- Linux: the AppImage cannot be used by an AI agent, and says so.
- Browser extension, three small faults up to 4446, mended in 4447, no data lost: in the light popup the line between two logins cannot be
  seen; the popup can stand still on a malformed answer of the app (seen with made-up answers alone); in Firefox it opens 11 to 18 ms later than
  the released one.
- Browser extension, 4438 to 4448: ask for a code that another device has, close the popup, press Decline there, open the popup: it says nothing of
  the decline. By reading the same when nobody answers. Nothing is lost or filled wrongly; press Get again. The mend is being tried. With the popup
  open it says "Declined on your other device."
- Browser extension, every build up to 4461 (found by the Mac's agent): on a site with SEVERAL logins whose codes another device has, a login picked more than a
  minute after the Get, when another was picked in between, is filled, but its code is asked of nobody, while the popup says "Code ready on your other device".
  The same if the app is not there at the pick. Nothing is lost or filled wrongly. **Back, Get again, pick.** The mend is being walked.
- Browser extension: on a sign-up or a checkout page the vault must be open. After Share the other device shows that code for a moment, and a second
  ask appears only after Done. An app that does not answer is said in the popup after up to 25 s. The extension and the app both have to be of this
  build for the quick code. Whether a Mac's browsers give Command+Shift+L is not known: else the button. Firefox drops the add-on when it quits;
  the folder in Downloads has to stay.
- An AI agent asks for access and Allow stays grey after you ticked: untick and tick once more. Allow is grey for its first two seconds on
  purpose; who ticks within them finds it grey afterwards. Nothing is lost by it, and no access is given that was not allowed. In 4430
  and before; seen on Linux, by reading on the Mac and Windows too. Mended in 4435.
- Web app: **closed while the computer's disk is full, the vault can be lost**: the page warns and has "Save a backup": use it. Stand-stills of half a
  second after an unlock. Its fingerprint always says yes. No first-run page (a browser has no permissions to give), no AutoFill, extension, SSH,
  agents or real devices. Safari and phones never tried. Mended since 4438: a vault lost when the disk was only nearly full; the long stand-stills with
  many logins.
- Unreviewed by a cryptographer: made-up vaults only.

A build goes over an installed one only with a higher number; the four conditions of decision 89 are under "Per platform".

## The packages in detail

| Platform | Where the package is | SHA-256 | Built from | State |
|---|---|---|---|---|
| Linux, all six files | the table on top; SHA256SUMS beside them | the table on top | **main 9f0e2cdb** | **26.46 (4448).** x64 by scripts on virtual desktops, arm64 under emulation only. **No real computer, no person** |
| Windows EXE, MSI, x64 and arm64 | the table on top. In each download: the setup `.exe`, the `.msi`, `READ ME.txt`, `SHA256SUMS`, `Start without Windows Hello.cmd` | the table on top | **main 9f0e2cdb** | **26.46 (4448).** Packages, installers and their use by the script are green on both processors; the whole workflow was last green on 4441, but for one script line since mended. **No person has run them; Windows Hello and the `.cmd` starter have not been run** |
| Android APK, arm64 | two APKs attached for the owner in the Android session's chat (no workflow makes them): `vulti-blood-26.46-4448-arm64-test-9f0e2cdb8.apk` (`org.vulti.blood`) and `vulti-blood-try-26.46-4448-arm64-test-9f0e2cdb8.apk` (`org.vulti.blood.try`, "Vulti Blood Try"). The same throwaway key as the 4422 and 4424 files, so they go over those. Rebuild of the first: `VULTI_ANDROID_ID=org.vulti.blood VULTI_APP_NAME="Vulti Blood" VULTI_CHROME_ID=- VULTI_EDGE_ID=- sh release/build.sh android OUT`, then `zipalign -P 16 4` and `apksigner` with any key. **That line is for Linux alone**: it asks for the Linux NDK's own bytes. On a Mac (written by the Android session, not run there): a TEST build, `android/ui_shell/workspace.sh W`, in W `blood build app --emit cdylib --target android-arm64 -o libapp.so`, then `VULTI_ANDROID_ID=org.vulti.blood VULTI_APP_NAME="Vulti Blood" GIVEN_OUT=1 WORDS=<vulti>/i18n/words android/ui_shell/apk.sh libapp.so OUT.apk`, which signs with a key it makes; such a build has the test switches in it, and what nobody has read of the network. The unsigned one is `906c959277cb5427aa97216f816eba0d3cf5cad2d512fdf9557fcecf4f9b84a4` | `org.vulti.blood`: `13a17ee0f6d6cf88948a52e97f96bd16fa991eb9ead6222dd28bdebeba11018f`; `org.vulti.blood.try`: `a0365ad4a07d12cb41e6253be9f748bf3280a805a60da11f03df6c9b2ca7a231`; 14,428,633 bytes each | **main 9f0e2cdb** | **26.46 (4448)**, Android 12 or later, a throwaway key. The check finds nothing in the first; on the try one it is red for that one's own name and id alone. Both manifests: screenshots allowed, links for setting up 2FA codes taken. The same commit built for x86-64 on the emulator (Android 14), over an earlier build: its vault opened, linked to a Linux app by a relay on that machine, 61 entries. The scripts on this commit: 61, none red. **Neither has been started on an arm64 phone** |
| The wasm app | <https://vultisig.github.io/vulti-blood/app.html> (the full app); <https://vultisig.github.io/vulti-blood/> (laptop, phones and a watch in one page, made-up data, keeps nothing). If a page looks like an old one, reload | a folder is served, no archive: `demo.wasm` `c38e241938af5ed9d8e9667c5f4eded4f3b8cb1176afdaab1ed23280a4041685` (read in the branch too) | **main 2614c988's app**, 4463's but for the network's libraries, published from 52a7ea80; branch `gh-pages` 10ba7dc8 | **26.46 (4463)**, "Build 272e8cf5" on the page. Deployed 1 January. The wasm session's suites on this module: 0 bad, in Chromium and Firefox; a vault of before opens; a pasted password leaves no copy (0 found); every text at its size; the red shield as the icon; "An experiment, for test vaults only" on both addresses. **Not run: Safari, a phone, pairing on this module. Nobody here has opened the address** |
| Wear OS | two APKs attached for the owner in the Wear session's chat (no workflow makes them), red: `vulti-blood-wear-26.46-4455.apk` for a 64-bit watch, `vulti-blood-wear-26.46-4455-32bit-TEST.apk` for a 32-bit one. The same test key as before, so `adb install -r FILE.apk` goes over every earlier one. Rebuild of the first: `VULTI_ANDROID_ID=org.vulti.blood VULTI_APP_NAME="Vulti Blood" sh release/build.sh wear OUT`, then sign with any key (unsigned APK `cd54ffcbce2c9300832a86c566c7a89a189ee1be8da22e6e8efae7d955fb20bf`) | 64-bit `25352b37be4e1404e82f85d8176febe3cc02f2c4b5946a6eab46d58d93c9fcac`; 32-bit `1b706aa0b185b48589950558aa581ec6088501bc1aaa643658bb0f5e79dd3a68` | **main a02a426e**. **The 32-bit one is a test-only build**: its core is of the same commit by vulti/targets-armv7 756b3179, not the pin | **26.46 (4455).** `release/build.sh wear` ends 0 (0 of 55 in both); no gold in either package. For a person on the watch nothing has changed since 4430. The 64-bit file itself starts on the emulator over the earlier one, red shield, no crash; the count of its core is on top. **The 32-bit one has been started nowhere**, its core: 504,564 cases 0 wrong, the memory of the watch's programs clean. **Nobody has run either on a real watch** |
| Browser extensions | attached in the release session's chat, or built by the commands in "Extensions" below, on any machine with git and python3; **with the red icon** | on the release session's Linux (the sums follow the commit's time): chrome = edge `1bd80d31c91e33a03fc3a32faadbba2806a98df6d25b94446c3e3038bd8e4b68`, firefox `a242d32fafc0de02bb2f65fba87f8ebab9e52b34c37c6cbe81ad5054a6ba9ab2`, try `73b2228a47c15a6ba36e4001b0199611893d920ff4220d3788ecff9f4673d450` (a Mac's zlib may pack to other bytes; the files inside are the same) | **main 60070f3f** | **26.46.4461**, 99,204 bytes for Chrome (4448: 99,094). Its key to fill is Alt+Shift+L on Linux and Windows, where Chrome and Edge keep Ctrl+Shift+L for themselves; on a Mac Command+Shift+L, asked of no Mac's browser yet. `release/build.sh extensions` twice and the commands below once: the same sums (the try file by the commands alone); check 0 of 52; the icons taken back out of all four files: red. The mend's own tests and 174 of 174 in Chromium on Linux were the extensions session's, on its branch. On a Mac: nothing run yet |
| Mac | built by the Mac agent: `sh scripts/test-now/mac.sh`, "Mac" below; it ends with the path of the .app and of a `-local.dmg` and their SHA-256 | printed by the script. **Runs now:** `libvulti_blood.dylib` `860edc47b5f3c1276a0a2b2693ce91ee07918d040f12849338f8fee0af80429a` | `vulti-wip/devices-4427` 895344604b046d6858b5ed51157af9c93286d04e with logging of the link (32624b7b0, a26aef27d; the Mac's own 26317b8b2) | **26.46 (4427)**, `org.vulti.blood`, over 4422; by the coordinating session's word from the Mac agent, not seen by us. Next: main 888a43ce, 4462 (the table on top). The "Check first" list: not told yet |
| iPhone | built by the iOS agent: `sh scripts/test-now/iphone.sh DEVICE`, "iPhone" below; it ends with the path of `VultiBlood.app`, its SHA-256 and the two lines that install and start it | printed by the script. **Runs now:** program `7803d4c5853f40454c6506c26e786a97a9f847094e5e177e35cc528e7ebb5661` | the same 895344604 with logging of the link (32624b7b0) | **26.46 (4427)**, `org.vulti.blood`, on the owner's iPhone Air, over 4422; the phone itself says 4427; by the same word. Next: main 888a43ce, 4462 (the table on top). **Known in it: the prompt for a code closes by itself after "Show code"; the code does reach the device that asked. Mended in 4429 (e596a5394).** The rest of "Check first": not told yet. There is no trial build for a phone |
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
| The wasm app (the page's icon, its manifest, the tab) | **red, checked, on the page above** (on main; published as gh-pages 14bba6a1, whose own icon was measured here) | `web-demo/host/icon.svg` with the gradient and the shield of `AppIcon.icon`, `icon-192.png` and `icon-512.png` drawn from it, a favicon on both pages: the three on main measured here, 0 faults. The app's own first page shows the red shield on a white disc over a pale ground: that is the shared app's picture on every platform |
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

"Vulti Blood", 26.46 (4448). It stands beside the released app. Needs glibc 2.38 (Ubuntu 24.04, Debian 13, Fedora 39 or
later) and a Vulkan driver (Mesa's software one will do). `uname -m` says which files: x86_64 or aarch64.

Install:
1. Debian/Ubuntu: `sudo apt install ./vulti-blood_26.46-4448_amd64.deb` (arm: `_arm64.deb`); out:
   `sudo apt remove vulti-blood`.
2. Fedora: `sudo dnf install ./vulti-blood-26.46-4448.x86_64.rpm` (arm: `.aarch64.rpm`); out:
   `sudo dnf remove vulti-blood`.
3. AppImage: `chmod +x vulti-blood_26.46-4448_x86_64.AppImage && ./vulti-blood_26.46-4448_x86_64.AppImage`; if it
   says fusermount is missing, add `--appimage-extract-and-run`.

Over the files of before: the same commands, the number is higher (by apt over 4435: tried). The vault stays. A menu that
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

`org.vulti.blood`, "Vulti Blood" 26.46 (4455), Android 13 / Wear OS 4 or later, signed with a throwaway test key. It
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
git clone https://github.com/vultisig/vulti-blood && cd vulti-blood && git checkout 60070f3f
mkdir -p /tmp/ext/src && git archive HEAD:blood/ext browser | tar -xf - -C /tmp/ext/src
VB_NAME="Vulti Blood" VB_HOST=com.vulti.blood.host VULTI_CHROME_ID=- VULTI_EDGE_ID=- \
  VB_GECKO=$(sed -n 's/^pub const FIREFOX_ID: str = "\(.*\)"$/\1/p' blood/ui_app/core/extension.blood) \
  VB_EXT_VERSION=26.46.4461 SOURCE_DATE_EPOCH=$(git log -1 --format=%ct) \
  python3 -I release/extensions.py /tmp/ext/src/browser /tmp/ext
ls /tmp/ext    # vulti-blood-try-26.46.4461.zip is the one to load unpacked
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

**For the Mac's and the iPhone's parts the checkout is main 888a43cea3a095dd16f2c95dad69f38d4ca85b64, build 4462**, one
commit for both (the two queues; the phone's log is read before anything is installed there). It has the mend for the hanging disk that their 4427 lacks. New: one Share button,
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
git fetch origin && git checkout 888a43ce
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

From the same checkout as the Mac's: main 888a43ce, build 4462, with the same new guide to look at.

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
# What a release may not hold, and what a watch app must say. "0 found, 0 other faults"; else the whole output. The word is for the one slice
VB_REHEARSAL=yes python3 $T/release/check.py watch $W/dd-unsigned/Build/Products/Release-watchos/VultiWatch.app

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
- After new keys the watch is left out and has to be added again. "This device, a watch and a QR code" at setup is in the
  iPhone app since 4444; tested on Linux with a stand-in for the watch, never on an iPhone.
- The speed on a watch is not known. The released Vulti app and its watch app are other apps, and are not touched.
