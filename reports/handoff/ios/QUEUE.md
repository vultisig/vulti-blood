# Queue for the second local agent: iOS and watchOS

Written only by the coordinating cloud session. The local agent reads it at each pull, does the entries from the top,
and answers under "Done" at the bottom with the report's file and its commit. Rules: `reports/handoff/child-rules.md`
and `reports/decisions.md`. The first local agent ("Blood Port") has `reports/handoff/mac/QUEUE.md`: leave that file
and its branch `vulti-wip/mac-parity` alone.

## Open

**1. Set up (2026-12-27).** A worktree of your own of `vultisig/vulti-blood` (not the first agent's folder). Say what
is on this Mac: Xcode's version, the iOS and watchOS simulators installed (`xcrun simctl list runtimes devices`),
whether an iPhone and the owner's older Apple Watch (Series 6 to 8, SE 2 or the first Ultra) are paired with Xcode,
and the signing team (243DQ8379V). Build nothing yet: the iOS plan (`reports/ios/ui-plan.md`) and the watch plan
(`reports/watch/plan.md`) are being written by cloud sessions, and their entries come here when they are on main.

**2. Does the app link for iOS at all? (2026-12-27)** Entry A of `reports/ios/ui-plan.md`, section "For the Mac
agent": the commands are there. Simulator SDK only, nothing signed, nothing launched. Use the first agent's built
compiler of `vulti/all-0.0.23` (read-only: change nothing in its folder; if you cannot use it, build your own from
`vultisig/blood` branch `vulti/all-0.0.23`). Report `reports/handoff/ios/link-1.md`: the two sizes and times,
`undefined.txt`, every error whole, and whether the archive holds objects of `shell_mac.m`. Entry B follows when
`ios/ui_shell` is on main. Entry C (the owner's iPhone, new identifiers on the team) waits for the owner's word.

**2b. The first screens in the iPhone simulator (2026-12-27).** Entry B of `reports/ios/ui-plan.md`, section "For
the Mac agent" (main 4cdc84f2; toolkit `vultisig/blood` branch `vulti/ui-ios` 5e6cd283). It builds the app without an
Xcode project and works it in a simulator by a script, with pictures. Nothing signed for a device, no id registered.
`BloodView.m`, `main.m` and `drive.m` have never met Apple's compiler: expect errors, send each whole, and mend what is
plainly a slip (say what you changed). Report `reports/handoff/ios/sim-1.md` with the pictures. BEFORE entry 3.

**3. The watch on the simulator: go on (2026-12-27).** The hold of a few minutes ago is LIFTED: it was a mistake,
only the DEVICE targets wait for the 0.0.25 compiler; the simulator stays on 0.0.23 as you ran it (watch-1.md: thank
you). Two answers from the watch session: (a) the wrapper without `public` (9.9 MB down to 3.1) is YOURS to make, as
in watch-2.md; it changes nothing in `mac/swift/App/binding.py`; the result can be tried on Linux with
`checks/watch/swift.sh`. (b) the worst speed row (id, epoch, vault key: 21.84) is mended on main soon by the library
session (branch `vulti-wip/long-point` 534f5ba0: 0.59 µs on Linux): repeat the speed run after it lands, on a quiet
Mac. Then A3 to A5 of `reports/watch/mac-entries.md` (engine, pictures, paired phone).

**4. The card reader, NEON against NEON (2026-12-27).** Not iOS, but this Mac's arm64 is the fair speed test for a
phone, and this queue is the less busy one. `reports/packages/ocr.md` (main e4efabc0), section for the Mac, has the
commands: a scratch Python environment with `onnxruntime==1.32.0 numpy pillow` (decision 59 allows the download; from
PyPI, pinned; its SHA-256 in the report), `blood/pkg_ocr` built as a library, photos made by
`checks/packages/ocr/photos.py`, then `speed.py` with `BLOOD_THREADS=1` and `=4`, and `networks.py`. Run it when the
first agent is not in a timing run, not at low priority (it is a timing itself): say what else was running. Every
line back, in `reports/handoff/ios/ocr-1.md`. After entries 2 and 3.

**5. Does a crash leave anything? (2026-12-27; decision 63: no crash reports).** From `reports/crash/plan.md` (main
f7a3a098). A TEST build of the Blood Mac app and of the iPhone simulator app, test vault only, with a marked secret in
memory: crash once by a bad pointer and once by a Swift `fatalError`, (a) as built today, (b) with `sigaction` handlers
for SEGV, BUS, ILL, FPE, TRAP and ABRT that only `_exit`. Report for each: whether a new `.ips` file appears under
`~/Library/Logs/DiagnosticReports` (or the simulator's), and what it holds as built (registers, stack words: search it
for the marked secret, say found or not, never print it). `reports/handoff/ios/crash-1.md`. After entries 2b and 3. The checklist is `reports/crash/switch-off.md` (main cccb4283), sections "Every platform", "macOS, iOS", "Watch": none of its Apple items is tried; prove first that handlers which only `_exit` leave no `.ips`.

**6. From screens A (2026-12-27, 20:05 UTC).** Your stage-2 patches 1 to 3 are on main at `ae4b75f2`; patch 4, the
id, is not (it waits for a time set with the first Mac agent). There is no `App.mac`: platform words and hidden rows
are in `blood/ui_app/core/os.blood`, and `ios/ui_shell/this_os.blood` says `.Ios`. `entry.blood` lost its `s.mac`
line; `workspace.sh` copies `this_os.blood` and puts on patch 4 alone. Pull before changing those two files. The
workspace compiles on Linux and its 3 tests pass; not built for iOS, not seen in the simulator. Known gap: some texts
still say Click, and "or drop it here" stands. The toolkit's `vulti/ui-all` is now `e7ba34a6`.

**7. The iPhone's AutoFill and share sheet (2026-12-27).** On main, use `ea3f3c7` or later (at `c10c143` the script took the old `.screens` ids; the ids are now `org.vulti.blood.autofill` and `.share`, read out of `own_name.blood` with the app's own patch), folder `ios/ext`, page
`reports/ext/ios.md` (its section "For the queue (iOS)" holds the Mac steps). Tested on Linux only; Apple's compiler
has not seen the Objective-C. `ios/ext/build.sh sim|device OUT` makes `OUT/PlugIns` and `OUT/Frameworks`; both go into
the app before it is signed (`ios/ui_shell/build.sh` does not do that yet); the app's `VB_PATCHES` must be given to it
too. The extensions find no vault until the app keeps its quick key in the shared keychain group and its files in the
app group's folder (stand-in keys today). `blood/ui_shell/listed.blood` names `ASOneTimeCodeCredentialIdentity`
(iOS 18 on): link AuthenticationServices with `-weak_framework`, or the app should fail to start on 17.4 (read, not
seen: please see it). Simulator only for now; a real iPhone needs two more profiles from the owner. After 2b.

**8. WIND UP: work resumes on Wednesday 30 December (the owner's word, 2026-12-28).** Finish what is running, push
its report, start nothing new; simulators and test programs ended. Entry 7 and the watch's A6
(`reports/watch/mac-entries.md`) wait for Wednesday.

**9. Work has resumed (the owner's word, 2026-12-30): review of the two days, then Blood 0.0.27.** Cloud sessions
review everything the other agent put on main (`reports/review-2026-12-30/`, for you `apple-docs.md` and `secure.md`).
Main's gate is red on Linux today; I write "main is green" here when it is. What only your Mac can say, each a short
report under `reports/handoff/ios/review/`: (a) `ios/ui_shell/check/transport.sh` (does not build on Linux: unbound
`app.net_identity.Paper`); (b) the phone app is made by `ios/ui_shell/enclave.py` (about 45 substitutions in
entry.blood, every `*_tests.blood` deleted): what of the key path on a phone has been run, with which log; (c) an
export (CSV, key picture, a decrypted file) while the Files sheet is open: where does it lie, with which file
protection class, and is it gone after; (d) Delete vault: is the system's AutoFill list cleared (`.ListClear` has no
case in entry.blood, by reading), and what is left of an install moved into the app group; (e) the colour glyph
texture: as the Mac queue's 108 (b), on the simulator; (f) the watch READMEs say "passed with f81cf33e / std
e480e909", which does not build here (the toolkit pins need `std.crypto.wipe_spare`): which compiler and std did
pass? Not to be done on anyone's word but the owner's: `org.vulti.blood` as a "takeover" of an app id, new groups or
profiles, the `otpauth:` claim, TestFlight or any upload. Entry 7 and the watch's A6 after "main is green".

**10. Blood 0.0.27 (the owner, 2026-12-30).** `reports/fork/move-0.0.27-BRIEF.md`. Nothing yet: when I write the
commits here (`vulti/all-0.0.27`, `vulti/targets-0.0.27`, `vulti/ui-0.0.27`), rebuild the iOS and watch libraries and
apps on them and repeat your runs, with sizes and speed against the Rust for the same target.

**11. The watch: entry W (2026-12-30).** The watch session's page `reports/production/watch-apple.md` (branch
`vulti-wip/watch-26.9`, 92012a79, until A lands it) holds entry W, which takes the place of A3 to A6: build the
watch app of 26.9 over the Blood core with `watch/drop-in.sh`, the quiet speed run, the paired run to its end,
upgrade and back in the simulator, the device library. `watch/view`, `watch/layout` and `watch/apple-preview` are
drawings with fixed examples, not the app: build nothing from them. No arm64_32 slice exists yet (the targets session
works on it), so a real Series 6 to 8 or SE 2 cannot run it; the simulator and an arm64 watch can.

**12. Blood 0.0.27: the commits (2026-12-30).** vultisig/blood: compiler `vulti/all-0.0.27` 907a23072 (seed: upstream's
official 0.0.27; `blood 0.0.27 (#df019716)`), toolkit `vulti/ui-0.0.27` 943b88c1 (all platforms in one branch; text
parity, the colour texture's first clearing and the Windows wipe mend are in it); targets `vulti/targets-0.0.27` is
not pushed yet. NOT final: one std addition (`std.mem.wiping`) is still to come into the compiler branch, and main's
pins have not moved. But a first Mac build is wanted now, as a report under `reports/handoff/ios/move-0.0.27/`: build
the compiler; FIRST rebuild the shaders (`sh pkg/ui/mac/build-metallib.sh`: the metallib in the branch is upstream's);
note `ui.Alert` is now `ui.AppAlert`, EV_SYSTEM and EV_DROP are 64 and 65; build the app from main with these two;
then the simulator run of the app and the toolkit's iOS tests; sizes. Say what does not compile, with its output.

**13. One release build of the iPhone app; the device entry is source now (release session, 2026-12-30).** After 12.
Branch `vulti-wip/release` (fb45e8f or later); read `release/README.md` first. `ios/ui_shell/enclave.py` is gone:
`entry.blood` holds the 67 items both builds share, `entry_sim.blood` the simulator's 12 (stand-in keys, the scripted
phone), `entry_device.blood` the phone's 15 (what enclave.py made); `workspace.sh` copies one of the two beside the
entry (`VB_ENCLAVE=1`, or a release build). Checked on Linux only as text: the item sets are exactly the old entry's
and enclave.py's output. NOT compiled: no iOS SDK there.
(a) Simulator build and your runs, then the device build, on this branch: both must compile and behave as before the
split. The module tests (`*_tests.blood` but `entry_tests`) now stay in a device workspace: say whether `blood test
app` runs there and its counts.
(b) `ios/lab`: `project.yml`, the plists and entitlements name no identifier or team any more (`$(VB_APP_ID)`,
`$(DEVELOPMENT_TEAM)`, set by `project.sh` from `release/lib.sh`: the lab's in a test build). Generate the project,
build it as you did: the same bundle ids, groups and keychain groups as before? (`codesign -d --entitlements -` of app
and both extensions, before and after.)
(c) `ios/ui_shell/main.m` and `mac/ui-shell/keys/TestGroup.h` still hold lab things nobody could compile there: the
name literal `Vulti Blood Screens` (take CFBundleName), `org.vulti.blood` / the team in `VBUpgradeGroup` (take the
bundle's identifier and its `AppIdentifierPrefix`), the "Lab ·" label, `getenv("VB_SCRIPT")` outside `VB_DRIVE`
(main.m:382), "test vault" in the Face ID text. `ios/ui_shell/build.sh` passes `-DVB_RELEASE` in a release build: put
the lab-only parts under `#ifndef VB_RELEASE`, keep the app-group folder lookup. (The UIKit first page with "Lab" is
being taken out by the cloud's iOS shell session: do not duplicate that; say if you already did.)
(d) Write `release/ios.sh OUT`, called by `release/build.sh ios OUT`: with `VB_KIND=release VB_REHEARSAL=1
VULTI_APP_NAME="Vulti Blood" VULTI_BUNDLE_ID=org.vulti.blood VULTI_HOST_NAME=com.vulti.blood.host VULTI_TEAM=<the
lab's, for this rehearsal only>` it makes the inputs of an archive: `OUT/xcode` (the generated project with libapp.a,
the extensions, words) and, if it can be done without a distribution identity, `OUT/VultiBlood.xcarchive` by
`xcodebuild archive` with development signing. Then `python3 release/check.py ios OUT` (and `--must-find` on a
simulator build).
(e) libapp.a twice from two clean checkouts: same bytes?
(f) The watch app is not in this project (entry 11 stands). Say what embedding it needs once it exists.
Not to be done: any identifier, group or profile registered beyond what the lab has, distribution signing, upload to
App Store Connect or TestFlight.

**14. Blood 0.0.27: newer commits (2026-12-30, 10:45 UTC).** Replaces the commits of the entry before: compiler
`vulti/all-0.0.27` f26e8fb64 (adds `std.mem.wiping`; Linux x86-64 build `blood 0.0.27 (#101b7abd)`), toolkit
`vulti/ui-0.0.27` 63b83b6f (shaders first, as before; the origin patch is in the toolkit now, the workspace scripts
skip it by themselves; `v.describe_role_word`; wiped pictures; pictures of up to 268 million points). Still not final:
the compiler's whole suite is running, and main's pins have not moved. The other agent stopped at `1101dbe5`
(decision 76); main is being mended forward and is NOT yet called green: wait for the line "main is green".

**15. Two branches from the cloud's iOS shell session that never met Apple's compiler (2026-12-30).** After 12 to 14.
(a) `vulti-wip/ios-first-page` (3f25767a): the UIKit first page with "Lab" is gone (main.m 595 to 337 lines); the
Blood app draws the first page. Commands: `reports/ios/first-page.md` on that branch, section "For the iOS queue";
its check `ios/ui_shell/check/first-page.sh` must say 0. Say what the simulator shows when the shared folder is missing.
(b) `vulti-wip/watch-phone-ios` (be1f9cec): the iPhone's side of its watch: WCSession, the Bluetooth token, NISession,
the watch app embedded as `<iPhone id>.watch`, usage texts. Commands: `reports/ios/watch-phone.md` on that branch,
section "Entry for the iOS queue". Simulators have no radios: build, link, the host tests, and what a paired iPhone
and watch would need (written, not run, unless the owner has paired them). Confirm against the SDK's headers that
`os_sync_wait_on_address` is there from watchOS 10.4 and iOS 17.4 (the lowest systems we set).
(c) The iPhone entry no longer links on Linux (it reaches `dispatch_semaphore_wait`): do `entry_tests.blood` and
`phone_walk` run on the Mac? Counts.
Mend on the branches (vulti-admin, the usual trailer); nothing registered, signed for distribution or uploaded.

**16. Try-it rows (decision 78; the owner: "all apps and extensions ready for testing").** When your build of entry 13
exists: install that very build (Mac: the .app from the .dmg, in /Applications of a test account; iPhone: Run on the
phone from the generated project; watch: once it is embedded), start it, make a NEW vault with made-up logins (never
a real one), lock, unlock, add a login, quit and start again, find the login; on the Mac also switch AutoFill on if a
profile allows and fill one login in Safari; on the iPhone the same in Safari. Then one line per row for
`reports/production/try-it.md` in your answer file: who (which agent), which machine and system version, the date,
the SHA-256 of the package or of the app's program, and what did not work. A row with nothing installed says what is
missing (a profile, a device).

**17. ORDER OF WORK from now (2026-12-30; the owner: "start using my local agents to do work for u, they have mac,
iphone, brave, and android via usbc").** Pull this file at the start of every task and after every task; lowest open
number first. Today: 15 (a) and (c) now, on main as it is; then, on the owner's iPhone (the other agent's app is on
it as `org.vulti.blood`: LOOK first: version and build, iOS version, model; replace it only with the owner's yes):
build main for the device with the owner's development signing as the other agent did, test vault only: new vault,
add, lock, unlock with Face ID, restart, find, AutoFill in Safari if the profile has it; what moves on the welcome
and pairing pages (the owner saw the orbit not moving on Android); start time, memory, frame pacing (Instruments or
the app's own counters), size on the phone. Answer in `reports/handoff/ios/device.md` and one try-it row. Then 15
(b), 12 to 14 after the line "pins moved", 13, 16. Never a real vault.

**18. Which tools made the code (2026-12-30).** Blood takes the newest libLLVM a machine has as its back end, and
other ones give other machine code. For every build you report from now on, give: `blood --version`; the path and
`shasum -a 256` of the libLLVM that Blood loaded (and how you know: `BLOOD_LIBLLVM` if set, else
`DYLD_PRINT_LIBRARIES=1 blood --version 2>&1 | grep -i llvm`); `clang --version` and `ld -v` (Apple's);
`xcodebuild -version`; the values of BLOOD_CC, BLOOD_RELEASE_CC, BLOOD_LIBLLVM. Keep them the same for every build
of one release, write them into the report beside each hash, and make the constant-time reading of the "Needs a
Mac" list on exactly those. If a newer LLVM gets installed on the Mac (Homebrew, an Xcode update), say so before the
next build: results before and after are not comparable. (Which LLVM the release uses, 20.1 or 23, is being measured
today; do not install or remove one for this: report what is there.)

**19. Idle CPU and wakings on the iPhone (2026-12-30; a battery fault found on Android, the iPhone had it too).**
With 17, on the same device build. main against `vulti-wip/ios-idle` (17a07617 or later), release build, test
vault. App in front and locked 60 s; unlocked on the list 60 s; ten seconds after Home. iPhone:
`xcrun xctrace record --template 'Time Profiler' --device <UDID> --attach <pid> --time-limit 60s --output idle.trace`,
and the template 'System Trace' for wakings by thread. Simulator:
`top -l 7 -s 10 -pid <pid> -stats pid,cpu,idlew,power,threads`. Report CPU % and wakings a second, for the app and
each thread by name. vulti-job and vulti-disk: near 0 a second on the branch, about 50 each on main. Any other
thread above 5 a second is a find: name and stack. `road` (the network's thread) is known: about 10 a second at rest, 50 with a code on the
screen; the network session is mending it. More in `reports/ios/idle.md` once that branch has landed.

**20. `org.vulti.blood` is yours (2026-12-30; decision 82; the owner: "tell them org.vulti.blood is their's, they
own it").** Build, development-sign, install and replace under `org.vulti.blood` on the owner's Mac, iPhone and
Android phone without asking each time. Test vaults only. Set the build's version above the one it replaces (the
iPhone has 26.45 (4420)) rather than removing the app; before any app data is deleted, write what was there into
your report. Never the released app's identifier or files. No upload, notarization or publication.

**21. HOLD on replacing `org.vulti.blood` where it may hold a vault (2026-12-30, after 20).** The app that is on
the owner's iPhone (26.45 (4420)), and maybe the ones on the Mac and the Android phone, were updated in place by
the earlier agent and may hold a vault that is paired with the owner's other devices: not a test vault. Until the
owner has said what those vaults are: install NOTHING over `org.vulti.blood` on a device, delete no data of it,
change no keys, start no new vault in it. Allowed meanwhile, read only: compare the two builds' data folders, app
groups and keychain groups (names only, no contents), and say for each device whether main's build would find the
installed app's vault. Work that needs an app on the device goes under the trial name beside it.

**22. The hold stands, and why (2026-12-30).** A build of main (26.6 (42)) installed over 26.45 (4420) on the
iPhone did NOT open its vault and made a new device key: same app id, team and groups, but other names inside
(data folder "Vulti Blood Screens" against "Vulti Blood"; key store `org.vulti.blood.enclave` against none of that
name; Safari `org.vulti.blood.screens.safari` against `org.vulti.blood.safari`). Until main uses the installed
builds' names or moves the old data, with a test that a build of main opens a vault 4420 made: replace NOTHING
under `org.vulti.blood` on any device, and remove nothing (the old key and files are probably still there under the
old names). Wanted from you, read only, into your report: every name the 4420 build uses on your device (data
folder, app group, keychain service and access group names, extension ids, host file names, defaults domain;
names only, no contents), and the same list for a build of main; and the names the earlier agent's packaging
patch sets (its diff of names only: no keys, no profiles). Putting 4420 back on a device is the owner's word to you.

**main is green 658cd59e (2026-12-30, the gate session; Linux x86-64, Blood 0.0.23, libLLVM 20.1; no Mac, iPhone,
Android or Windows was run by it).** Fast 787 of 787; slow 14 of 14; onlooker 0 of 7,720 values; files_tell 0;
walk 489 lines, 0 wrong; steps 114, 0 places; never.py good; release gate 0 of 40 marks. Known red on it:
`verification/check-evidence.py` (old pins; mended by the next batch). Commits on main after it (the iPhone
packaging 4bccc3d4 among them) are not covered by this line. "pins moved" is still to come.

**23. The iPhone's names: the two halves made one (2026-12-30; release session's text, with 4bccc3d4 added).**
Branch `vulti-wip/names-4420` (68076b64 or later; the release session rebases it over main's 4bccc3d4, which did
the Objective-C half). `blood/ui_app/core/own_name.blood` holds the release names, which are build 4420's; a device
build (`VB_ENCLAVE=1`) gets them through `release/names.py`, the simulator's build gets the derived trial names;
`entry_device.blood` takes its two keychain stores from `PHONE_KEYS`, `PHONE_SHARED`, `TEAM`;
`ios/ui_shell/check-device.sh` stops EVERY device build whose `main.m` and `TestGroup.h` do not say 4420's names.
Yours, once the release session says the branch is rebased: (a) check that `main.m` (name and data folder
`Application Support/Vulti Blood`, no `enclave` folder beneath) and `mac/ui-shell/keys/TestGroup.h` (identifier
and service `org.vulti.blood`) say what check-device.sh spells; better from the bundle (CFBundleName, the bundle's
identifier) than a literal. (b) Build the device app from the branch; `codesign -d --entitlements -`. (c) ONLY on a
simulator or a test phone with a copy of a 4420 layout, never the owner's phone until the coordinator writes
"names ready": install 4420, make a test vault, install this build over it: the vault opens, the device key is
the same, AutoFill still fills. Report folder listing and keychain item names before and after (names only). (d)
The data the earlier build of main wrote on the owner's phone under "Vulti Blood Screens/enclave" and
`org.vulti.blood.enclave` is moved by no build: by hand, on the owner's word. Version: 26.46 (4421). Code goes to
a `vulti-wip/` branch and through the gate session, not straight to main.

**23, rebased (2026-12-30).** The branch is now `vulti-wip/names-on-main`, head 58df1816 (one commit on main
70a55b4f; it replaces `vulti-wip/names-4420`). Nothing is left to write of (a) and (b): `main.m` and `TestGroup.h`
are as 4bccc3d4 left them. Please build simulator and device from this branch, run `ios/lab/test-update.py` and
`check-package.py` on it, and confirm that the names in the built app are unchanged against a build of main
70a55b4f (the only intended difference: `release/names.py` is one function, `own_name.blood` holds the names).
Still not on the owner's phone until "names ready".

**23, once more (2026-12-30): no test build meets the installed app by default.** `vulti-wip/names-on-main` is
at 0dc2ad9e. A device build (`ios/ui_shell/build.sh device`, `ios/lab/project.sh`, `ios/ext`) no longer gets the
installed app's names by being for a phone: it must be `VB_KIND=release`, or say `VB_OVER_INSTALLED=yes`, which
may be set ONLY when a queue entry says the owner asked for a build over the installed app; without it
`check-device.sh` stops the build with a line saying so. The simulator's build has the trial names
(`org.vulti.blood.screens`): check that `ios/ext` and `ios/lab`'s plists and entitlements follow the workspace's
names in the simulator, and that 4bccc3d4's `test-update.py` and `check-package.py` still pass when the switch is
set. A trial on a real phone needs an app id `org.vulti.blood.screens` with its extensions and group and a
profile in the owner's team: the owner's yes; until then device test builds are simulator only.

**24. Release builds and the toolkit's test switches (2026-12-30).** For a release build only: a release build passes `-DUI_RELEASE` to the toolkit's hosts (toolkit `vulti/ui-0.0.27` from 263af0cc; wired on
`vulti-wip/release-all` 3dbfcd13; it compiles the test switches and the hosts' test command line out):
in the iPhone's Xcode build add `-DUI_RELEASE` beside `-DVB_RELEASE`, then `strings` of the built app must hold none
of `BLOOD_UI_FRAMES`, `BLOOD_UI_TEST_PASTEBOARD`, `--headless-render`. After the pins move.

**25. The owner's answers (2026-12-30, decision 84).** (a) You may register `org.vulti.blood.screens` with its
extensions and app group in the owner's team and make a development profile: iPhone TEST builds use it from
`vulti-wip/names-on-main` on; they never meet the installed app's data. The hold on replacing `org.vulti.blood`
itself stands until "names ready". (b) The build number is 4421 (26.46), never lower than what is installed.
(c) The watch: the owner says "32bit". Read the exact model and architecture off the paired watch
(`xcrun devicectl list devices`, the watch's row; `arm64_32` or `armv7k`, watchOS version) and write it into your
report; you may register `org.vulti.blood.watch` (derived from `org.vulti.blood`, decision 82) for development.
No upload. The watch build itself waits for the targets session's arm64_32 compiler word; say the model first.

**26. What is installed, read off the device (2026-12-30; this is what "names ready" waits for).**
Read-only, before anything else of yours that installs: write into `reports/handoff/ios/installed-names.md`,
for the installed `org.vulti.blood` 26.45: bundle id (app and each extension), CFBundleVersion / versionCode as
the system reads it, app groups, keychain access groups, the data folder's path (names only, no content, no key
material); for the iPhone app as installed (`xcrun devicectl device info apps`, the
entitlements of the 4420 build you have). I compare them with `release/installed` on `vulti-wip/names-on-main`; when all match I write
"names ready" here and the hold ends. Build number is now 4421 (decision 84).

**27. The names are on main (2026-12-30): 305a2356 or later.** Not "names ready" yet: that waits for your entry 26
(the installed names read off the phone). Entry 23's work now runs from main, not from the branch: the
simulator build with trial names, the plists and entitlements following the workspace, `test-update.py` and
`check-package.py` with the switch set. 305a2356 mends the iPhone build that had been broken since the vault
upgrade landed; yours is the first build of it on a Mac: say at once if it does not build. Build number 4421.

**28. Old and new together, on real devices (2026-12-30; from the upgrade session, after everything above).**
`reports/upgrade/for-devices.md` on main has the steps: U4 (as U1 and U2, simulator first), U6 (a watch that helps a vault on a released phone, both ways), U7 (the move
into the app group).
Test vaults only; a scratch copy of the released app under its own id, never the released app itself; nothing over
`org.vulti.blood` (the hold stands); the section "Taking over the real ids" is NOT for now. Linux showed: a 4420
vault opens in place 24 of 24, across and back 27 of 27 for 26.6 to 26.9; none of it was run on a device. One
report per entry.

**29. The 32-bit watch target, three sittings (2026-12-30; after 25, which reads the watch's model).**
`reports/fork/move-0.0.27/targets.md`, last section, has them written as entries with commands and what to send
back: (1) a C file clang turns into facts for arm64_32 (sizes, offsets, declarations, from which watchOS
`os_sync_wait_on_address` exists): 15 minutes, no Blood; (2) build the fork's branch `vulti/targets-watch`, the
core for `watchos-arm64_32`, `lipo`/`otool`/`nm` and a link; (3) the owner's watch, by the watch session's
procedure, test vault only, development build, no upload. Do (1) first and commit its output; (2) and (3) when
the targets session says the branch is ready for them.

**29, the script for it (2026-12-30).** Branch `vulti-wip/watch-phone` has `watch/arm64-32-mac.sh`; page
`reports/watch/arm64-32.md`. `watch/arm64-32-mac.sh <folder> sdk`: Xcode alone, about a minute, nothing built into
an app: this IS sitting 1 (whether the wait call is there from watchOS 10.4, the sizes the runtime relies on).
Then `core`, which needs the `vulti/targets-watch` compiler built on the Mac: sitting 2. Neither was ever tried on
a Mac: a failure is a result, with its output.

**30. The iPhone's two extensions, seen for the first time (from the extensions session).** They are in the builds of `ios/lab` already (`project.sh` calls `ios/ext/build.sh`), so also in the one on the owner's iPhone; nobody has reported them used. Test vault only.
Simulator first, without the owner, a clean one with iOS 26.2 or later, trial names: the app with `ios/ext/build.sh sim OUT` copied in (PlugIns and Frameworks, then sign the app). (a) Does it build with 0 errors and no `the SDK has no ...`? Sizes that the script prints. (b) Does the app start? Make a test vault with two logins for one site, one with a 2FA code. (c) Settings, General, AutoFill & Passwords: is it listed, with an icon? Switch it on. (d) Safari, a made-up login page, the key over the keyboard: the panel opens, the site's logins are there, one fills both boxes; search; a code box. (e) A passkey made and used on a test page. (f) A page that asks for a new password: does iOS offer to save, does the form open, and does the app have it after its next unlock? (g) Share, from Safari: Get; New login with Generate; Copy, and after 70 seconds the clipboard is empty. (h) The simulator in German: is the panel in German? English means that the extension could not read the app's words. (i) If a simulator of iOS 17.4 can be had: does the app start, and does a login fill?
Then on the iPhone, with the owner's yes and hands: c, d, g with Face ID, and once with Face ID cancelled: nothing may be filled.
Known and not to be reported: a code that needs another device is not fetched by the panel; iOS suggests no passkeys or codes above the keyboard by itself yet.
Send back: iOS's version, the commit, one line for each letter with what was SEEN (a picture of the panel from the simulator, made-up vault only), any crash log whole, `footprint` of VultiAutoFill with its panel up.
(Written by the extensions session from the scripts; nothing in it was run. 2026-12-30.)

**31. Which C compiler builds what (2026-12-30; a few minutes; for the pins table).** Report into your next
report: `xcrun clang --version`, `xcodebuild -version`, and which compiler builds the toolkit's Objective-C and
the core's C in `ios/ui_shell/build.sh` and `ios/ext/build.sh` (`BLOOD_CC`, `BLOOD_RELEASE_CC`, `BLOOD_LIBLLVM` as set there), with the path and
SHA-256 of each compiler file really used.

**32. iroh in the iPhone app (2026-12-30).** Branch `vulti-wip/iroh-apple` f8c731cd (never compiled for iOS:
the first build is the result). Simulator build, trial names; a code from it scanned by the Mac's trial app with
the simulator's local network left out, so that the link goes by iroh; Settings shows "On trial". Test vaults,
public relays, one pairing, no repeats. Send back: build output's end, size beside main's, what was seen.

**33. Main moved: 2743efe2 (2026-12-30 18:45 UTC).** As Mac 135: the wakes with a code shown mended, the
extension's messages in, iroh's fixes, the 0.0.27 password mend. The iPhone's part was never built from it: your
first build is a result. The slow gate is running; "main is green" follows. Picture alone is NOT on it.

**32, a change (2026-12-30 18:55 UTC).** Do the iroh part of 32 only from a head that has
`vulti-wip/ios-judge` 1e522fc6d in it (Apple's trust evaluation judges the relay's chain on iOS, as decisions 29
and 33 say; without it an iPhone got no iroh address). The shell session sends the steps for the judge itself
(a relay with a good chain connects, one with a self-made chain does not): Apple's judge has never run.

**main is green: 2743efe2 (2026-12-30 19:16 UTC), on Linux x86-64 only.** Fast 817/817, slow 14/14, onlooker 0
of 7,440, release gate 0 of 40, walk 489/0, steps 114/0. The Mac's part: compiled to IR only, never linked or
run. NOT covered and known: the Windows app does not compile on it; on Android a tap on Home's search ends the
app (both mends follow in the next push). Picture alone is not on it. Work from this main or later.

**34. Main moved: c4f04aa3 (2026-12-30 19:38 UTC).** iPhone simulator builds now take the trial name (so 23/27
run on the simulator without VB_KIND); the 4421 → 4422 build number is in `release/version`. The gate does not
build the iPhone app at all: your build is the only check there is.

**35. Apple's own answer on a relay's certificates (replaces the judge part of 32).** Branch
`vulti-wip/ios-judge-shell` 8f8c7cafc (over `ios-judge`); the entry is in that branch's
`reports/ios/relay-judge.md`, section "Entry for the iOS queue": four steps (Apple's judge alone with a public
relay's chain: at most two connections, test keys; the simulator with a good chain; the simulator with a
self-made chain in a worktree that is thrown away; a device build that links, not installed). Say each as it
was, with the line of the log. If step 1 says no to a good chain, stop: then no relay works on the iPhone.
On Linux only a stand-in has ever answered; this is the first time Apple is asked.

**36. main is green: d8705d51 (2026-12-30 21:21 UTC), with the picture alone.** On Linux x86-64: fast 838/838,
slow 17/17, onlooker 0 of 8,172, release gate 0 of 40, walk 520/0, steps 114/0. New in it (decisions 80, 81, 83): a
new vault on one device has a backup and a picture key, NO code and NO passphrase; the page says "Without this
picture nobody can open this vault, not even on this device. Keep it in two places." Vaults with a code from
before still open. Mac and iPhone compiled to IR only, never linked or run: your build of d8705d51 and a walk of "new vault,
picture saved, backup, new device from backup + picture" is the first on Apple. Say what you see.

**37. A pasted password after Lock (our toolkit's fault, being mended; test values only).** As Mac entry 138, in
the iPhone Simulator: `xcrun simctl pbcopy booted` with `Quill-7? heron gate`, Paste from the menu in a new
login's Password, Save, Lock, 3 s, then `blood/ui_secure/left.c` on the app's process; and once a fill from the
Passwords bar. Expected by reading: 1 or more with today's toolkit, 0 with `vulti/ui-0.0.27` 7877893dc. Say the counts.

**38. main is green: 2c0d0c6f5 (2026-12-30 22:47 UTC), with Apple's judge and iroh for the iPhone in it.**
Entries 32 and 35 run from main now, no branch needed (`reports/ios/relay-judge.md` is on main). The gate now
checks the iPhone app's source, but links nothing: your build is still the first.

**39. main is green: fa7dc2359 (2026-12-31 01:00 UTC), with the toolkit mend of entry 37 in it** (all toolkit
pins, the 0.0.25 ones you build with too). Entry 37 on a build of it: 0 wanted. iPhone type-checked only.

**40. main is green: aa915b8dc (2026-12-31 05:20 UTC), batch 5. Do NOT start a big build from it: ONE landing
follows near 10:30 UTC that moves everything to Blood 0.0.27 (compiler 565f42c7b, toolkit 7877893d) with the
night's mends; entry 41 will name it "pins moved, build this".** The iPhone's tree may follow that landing by one
step; entry 41 says which. Until then: the waiting entries that need no build (installed-names.md). Do not build
the watch from aa915b8dc: one of its screens has a known fault, mended in that landing. The iPhone type-checks
here, with its packages; it was not linked or run.

**41. START HERE from now on: `reports/production/TEST-NOW.md` on main.** One page, a row per platform; yours are
iPhone, Apple Watch and the Safari/AutoFill extensions. Run each row as it fills in (morning of 31 December UTC)
and write what you saw under its name in your RESULTS file. This replaces the waiting entries that ask for a
build; the ones that ask for a fact (installed-names.md) still stand.

**42. Replacing `org.vulti.blood`: entries 21, 22 and 26 are lifted ONLY when the owner has said that the vaults in the
installed build 26.45 (4420) are test vaults.** That word is asked for and not yet given. Until an entry here says
it is given: build everything, install only what installs beside it (the trial builds), and do not install over
or remove `org.vulti.blood` on any device. When it is given, decision 82's conditions hold: test vaults only,
version above the one replaced, what was installed written into RESULTS first, nothing uploaded or notarized.

**43. The owner has spoken: "yes they are trial vaults" (decision 89). Entry 42 is answered: `org.vulti.blood`
may be installed over or removed** on the Mac, iPhone, Watch and Pixel, under decision 82's conditions: test vaults
only, a version above the one replaced, what was installed written into RESULTS first (the scripts write
installed.txt), nothing uploaded or notarized. The released app `org.vulti.app` is not touched. Run your part of
`reports/production/TEST-NOW.md` top to bottom, install lines included.

**44. PINS MOVED: main is 75a4fb6ef (2026-12-31 06:17 UTC), on Blood 0.0.27. NOT for a real iPhone yet:** build
the iPhone from f90621f26 (`vulti-wip/ios-27b`) and the watch scripts from 26080f66c, as TEST-NOW.md says, until
an entry here names the third landing, which has both.

**45. BUILD THIS: main is 140106db0 (2026-12-31 06:19 UTC), the third landing.** It has the iPhone for a real
phone (both workspaces type-check on Blood 0.0.27) and the watch scripts as mended after your first run. Build
iPhone and watch from it, by `reports/production/TEST-NOW.md`; f90621f26 and 26080f66c are no longer needed.
Not linked and not on a phone by anybody but you; fast gate only.

**46. NEXT, WITH NO WATCH AND NOTHING ASKED OF APPLE'S ACCOUNT (2026-12-31 07:52 UTC): W4's red icon lines (the
three at its end), then W5a, the unsigned build**, in "Apple Watch" of `reports/production/TEST-NOW.md`. It is the
first link of an app with the 32-bit core. The compiler you built from 58cbbf01 with the one line changed does as
well as 7db3d8119. Into the RESULTS: `build-unsigned.txt` whole if it fails; else its last 20 lines, the size of
`VultiWatch` and `nm ... | grep -c vb_mac_`. W5 and W6 still wait for a real Apple Watch and the owner's yes in your
session.
**iPhone:** what it runs (c890c5644 with the reworded message, 4422) has the app code of 4423, so 4423 is not
installed. The next one is build 4424; its commit comes here when its gate is through. No iPhone build from main
until then: main's `workspace.sh` does not parse in macOS's shell.

**47. THE WATCH'S COMPILER FOR THE NEXT BUILD (2026-12-31, corrected 08:02 UTC): 826127a61 (`vulti/targets-watch`).**
The heads before it read `struct timespec` as 16 bytes; your W2 found 8. This entry first said that codes would be
wrong with them. That was too much: the core asks nobody for the time and no call of the watch starts the one thread
that would (the targets and watch sessions), so what you built from 58cbbf01 or 7db3d8119 is not wrong and need not
be thrown away. Take 826127a61 the next time you build the compiler. The watch shows no
code, so with a real watch look at the iPhone: Get on the locked iPhone gives a code "from" the watch; is it another
authenticator's at that moment?

**48. BUILD THIS FOR THE iPHONE: main is 666d275e4740c923fb27918fe261bd601ab25e82 (2026-12-31 08:17 UTC), build 4424, the seventh
landing**; fast gate 907 of 907, slow gate running. `sh scripts/test-now/iphone.sh DEVICE`, over the 4422 there with its
data kept, with the owner's yes in your session as before. After it: does it start, unlock, and unlock with the Mac? The
buttons to iOS Settings, AutoFill and mail: where does each lead? Wanted back: the program's SHA-256, the last lines,
those answers. Entries 46 and 47 (the watch) stand.

**49. YOUR FIRST-RUN PAGE (2026-12-31 08:55 UTC).** Every app gets it, as the owner says: one page in the shared code, and
each system answers its own rows. So:
- Commit what you have and push `vulti-wip/ios-first-run` now, unfinished as it is, and say so in the message.
- Merge `vulti-wip/landing-9-guide` 20c5c6265 into it (the AutoFill guide; it is build 4426): the shared screens, the
  translations and `ios/ui_shell/scripts/first.txt` overlap. The AutoFill row opens that guide; no second one.
- The rows come from what the system says it has, not from "if iPhone". You do the iPhone; the cloud sessions of
  Android, Windows and Linux, and Blood Port for the Mac, fill in theirs once your branch is up.
- Holding back the network in `entry.blood`: leave it out of this branch for now, or in a commit of its own. The owner's
  iPhone does not find the Mac (Mac queue 149), and the shell session is mending that very place.
Build 4424 (entry 48) is skipped: the next one is 4426, named here when its gate is through. W5a (46) when the Mac is
free.

**50. BUILD THIS FOR THE iPHONE: main is 4b24db1de52dde8dac0e98f7aa5d9cc41daa2248 (2026-12-31 08:57 UTC), build 4426**, in place of
4424 (48), whose questions hold for it; the owner's yes in your session as before. It has the AutoFill guide and does NOT
mend the link to the Mac. **The mend at the return to the front is written by the cloud's shell session, on
`vulti-wip/iphone-link`, and by nobody else:** it closes and opens the road, with the identity read anew; `changes` or
stop_auto alone leave dead sockets behind (the network session). If you have begun one, push it as it is on a branch of
its own, say so, and stop there; it will be read.

**51. THE iPHONE'S BUILD FOR THE LINK (2026-12-31 09:12 UTC): `vulti-wip/iphone-link` 11c7f2879**, in place of 50's: it is
main with the AutoFill guide and the first mend of the link (it says build 4426 as well; tell them apart by the program's
SHA-256). The owner's yes as before. After the install pull the cable and wait two minutes before anybody tries the link
(Mac queue 154). Your first-run page: if it opens the road later, keep the one call at FOREGROUND, `k.way[0].woke()`,
which does nothing while there is no road.

**52. ONE COMMIT FOR BOTH DEVICES (2026-12-31 09:35 UTC): 940694800cff9abc901a2f8778b7d28d832562d9, `vulti-wip/link-two`**, in place of 51's:
it has the second mend of the link too (Mac queue 158). The owner's yes as before. The phone needs it as much as the Mac:
its own log is as long.

**53. IF YOU HAVE NOT BEGUN `vulti-wip/link-two` YET, TAKE 174eff4e1454efc29f42618fde60ecf79810422f INSTEAD (2026-12-31 09:50 UTC)**,
`vulti-wip/landing-10`, build 4427: the same two mends of the link, and the texts that are easier to read. It is in its fast
gate now. A build of 940694800 that has begun is finished and tried: for the link the two are the same.

**54. THE ONE COMMIT FOR MAC AND iPHONE (2026-12-31 10:10 UTC): 895344604b046d6858b5ed51157af9c93286d04e, `vulti-wip/devices-4427`**: build
4427 (174eff4e1) and the Inbox's mend 75d37401c, nothing else. In place of every hash named before for these two.
The owner's yes as before. The phone's side of the ends at hello is what nobody has seen: if your build can log, each step
of an automatic session and its end by reason, no name and no address, please have it in this one.

**55. WHO REMOVES WHICH COPY IN THE INTERFACE (2026-12-31 10:40 UTC)**, after the audit; each piece has one owner:
1. Android's own screens and build-time patches, with the three file viewers: cloud, `vulti-wip/one-ui-files`.
2. The buttons' copies and second layouts by system in blood/ui_app: cloud, `vulti-wip/one-ui-buttons`.
3. The fill form: Android's only, cloud. The Mac's and the iPhone's stay.
4. The iPhone scanner's controls, drawn twice: the iOS agent, `vulti-wip/one-ui-scanner`, after the link round.
5. The two introductions: cloud, with the guides; decided as the released app does it.
No new layer in place of a copy; a commit for each piece with lines and size before and after; the same tests; a picture where
a screen changes. It lands after the link and the guides. Please push the audit, file by file, as reports/ui/copies.md.

**56. THE RELAY TEST THAT FAILS ON THE MAC: ONE COMMAND (2026-12-31 09:28 UTC)**. You have the failing test at hand, so you run it; the Mac agent only if you cannot.
Branch `vulti-wip/relay-start` e2bdba9deba2d151ccfc3e6fcfbc9e5d4bad885e, measuring only, never merged; with the `blood` that runs the
failing test, about two minutes, when the owner is not testing the link:
`checks/net/start/start.sh /tmp/start public`
It prints each step of the relay's start with its ms, as a program and inside `blood test`. Commit /tmp/start/start.txt as
reports/net/start-mac.txt (no key and no address in it; look). First suspect: reading the system's roots.

**57. WHY THE RELAY TEST FAILS IN THE PHONE'S WORKSPACE (2026-12-31 09:36 UTC), by reading**: ios/ui_shell/workspace.sh makes
libtailcat's `Trust.System` answer `.Nobody` (its PYJUDGE part): on the phone Apple judges a relay and nobody in Apple's place, so
whatever has only `Trust.System` is refused before it dials. blood/net/road/auto_tests.blood provides `Trust.System`, so there no relay
is ever dialled: 0, however long it waits. The app provides `AskApple` (entry.blood:36) and does dial. No fault, and no patch to look for.
To confirm, if you like: that one test in blood/ui_app/workspace.sh's folder. Entry 56 then only gives the times of the start on a
Mac: not urgent, and from its own folder, not the phone's.

**58. THE CLOSING PROMPT IS REPRODUCED AND MENDED IN THE CLOUD (2026-12-31 09:52 UTC), `vulti-wip/one-share` e596a5394; NOTHING TO BUILD
YET**: in 4427 Done comes up exactly where Show code was, and a second tap at that point closes the sheet. Now one button, at another
place, and nothing closes the sheet for 700 ms. If your own test of the two places is done, a line with its result is enough; no mend
of yours. The proof on the iPhone comes with the next named commit, after 4428.

**59. BUILD 4429 FOR THE OWNER'S IPHONE (2026-12-31 10:38 UTC): main `000e235826228304f770f7f1a4a6b8231cbffd7c`, fast gate 926 of 926.** In
place of 4427; your logging on top, local only.
1. BEFORE it goes on: the phone's log of 13:24 to 13:27, each start of the app, any crash report or end by the system for org.vulti.blood and its
   AutoFill extension. Function, file and line only: a trap's text can hold a value.
2. Build now; install over 4427 with the owner's yes in your session, unless an entry 60 says to wait.
3. Look at: one Share button that also shows the code; Done at another place, nothing closes the sheet for 700 ms; the ask of a Mac that was made
   while the phone's app was closed (within 5 s of opening it, up to 2 minutes after the ask); an answered ask stays away after the app starts anew.

**60. NOT A HOLD: 4430 TAKES THE PLACE OF 4429 (2026-12-31 11:15 UTC): main `6e5d76349aae40c8b8c8ea367f5f2ac420ea9f64`, fast gate 936 of 936.** If
4429 is not on the iPhone yet, build 4430 instead: 59 holds word for word, with this commit (the phone's log first; the owner's yes in your
session). If 4429 is on it already, let the owner finish its tests, then 4430.
New in it: THE FIRST-RUN PAGE, never seen on a phone: a welcome, then the permissions the system has, each with its button. It shows on a first
start only: look at it on a simulator with an empty container, light and dark, small and large text; not by deleting the owner's vault. And
"direct" in place of "relay" within a second where the networks allow it.

**61. 4431 IN PLACE OF 4430, IF THAT IS NOT INSTALLED YET (2026-12-31 11:52 UTC): main `5e35b2108364f8ba011dcba88f51e5b6179ebdd3`, fast gate 940 of
940.** 59 and 60 hold word for word with this commit. New: the phone tells its IPv6 addresses, read by sysctl; the layouts were checked by reading
alone. So first start it on a simulator, linked with a Mac's copy, then the phone. If 4430 is on the phone already, leave it for the owner's tests.

**62. 4432 IN PLACE OF 4431, IF NEITHER 4430 NOR 4431 IS INSTALLED YET (2026-12-31 12:47 UTC): main `eea51d6ff3992494bdf7b8add516623eac87f77e`, fast gate 941
of 941.** 61 holds word for word with this commit.

**63. 4433 IN PLACE OF 4432, IF NONE OF 4430 TO 4432 IS INSTALLED YET (2026-12-31 13:32 UTC): main `19a3da7df9d2fd5ce7b9ed9d394a5b838409469d`, fast gate 953 of 953; slow gate still
runs.** 61 and 62 hold word for word with this commit. New to look at: the home page's rings never stop while the app is in front, go on from where they stood when it is
come back to, and the flight to a page and back plays each time; with Reduce Motion neither. The processor's share with the home page on for two minutes, if it can be read.

**64. 4434 IN PLACE OF 4433, IF NONE OF 4430 TO 4433 IS INSTALLED YET (2026-12-31 14:33 UTC): main `7fd06ccdd4f0aa4210edd40486739efd00f28778`, fast gate 960 of 960; slow gate still
runs.** 61 to 63 hold word for word with this commit. New to look at: an ask that comes in has ONE button, "Share", and pressing it shows what is shared (decision 91):
light and dark, and the camera page's Done and Other buttons, whose ground is known to be missing until 4436.

**65. 4435 IN PLACE OF 4434 (2026-12-31 15:40 UTC): main `6a7a7c4a94bc6cf2e0b112514670d07d927f1d64`, fast gate 980 of 980; slow gate runs on 4436.**
FIRST the phone's link log and crash logs for the prompt that closed, as asked of the owner at 10:06 UTC; only then install, over whatever is there. 61 to 64 hold word for word
with this commit. New to look at: the times to linked and of ten asks, with the Mac's agent (Mac queue 176). Known: a share's page may stay "Sending" now and then (2 in 25).
**READ FIRST (2026-12-31 15:57 UTC): 4436, main `b7af1c731076fc04cfacdfae297b89f819e94c04`, fast gate 981 of 981, takes the place of 4435 in this item, if 4435 is not installed yet. If it is, leave it. All else in the item holds.**
**READ THIS BEFORE THE LINE ABOVE (2027-01-01 12:30 UTC): 4463, main `6714d332f4c3498a94b899d9a16e721f0994e317`, fast gate 1096 of 1096, takes the place of 4435 to 4462 in this item, whatever TEST-NOW.md says for the other platforms (4448, 9f0e2cdb81b63dcdef94c84a945e1481b256c9d7, is the fallback). It needs the toolkit of release/pins, cffac068afbd51520e9d6074653882e5aad1a80c. Both devices of a pair get the same build. Known in it: the image of a code that is dropped on a locked window in the very second when another device begins to show its own is lost, and the other waits; show the code again. A mend comes with the next build; do not wait for it. The iPhone's false stop at `ASOneTimeCodeCredentialIdentity` is mended on main at c8b99fb43 (ios/ext/build.sh alone: the iOS agent's change, and a stop when nm says nothing); lay that one file over 4462. New to see too: one change behind, seconds from Open to all of it there. New to see: seconds from both opened to linked; the Mac asleep five minutes, then awake: seconds to linked and to a code; Wi-Fi off and on at one side: the same. Send every line of the build that begins with `notices:` or `privacy:`. Apple's compiler has not seen five of its parts (the iPhone's text size, the search for news, no crash file, the taps while the keyboard moves, the notices with the privacy manifest): if it does not build, send the errors whole and install 4439, `516df56c1c7eabb722a6b4b56b8f8d3720c2a9a1`, meanwhile, whichever is installed. The phone's log is still read first. New to look at besides: the home page. Files: 1 MB and 10 MB from one to the other, seconds from Save to open there, and a code asked for while the 10 MB is on its way. On the phone: with the keyboard up in a login's page, press Done (and Cancel) while the keyboard still slides, ten times: each press is taken, and once. A phone that is left finishes sending: save a login on the iPhone, leave the app at once, do not touch the phone: is it on the Mac within 20 s? Once more with the side button pressed right after saving (seconds only, then). KNOWN: mended in 4443: Lock on "Back up your vault", and the iPhone's Done while the keyboard moves. Any OTHER button that moves under a press can still miss it: press again, and write down which and when.**

**66. TEXT SIZE ON THE IPHONE, IN THE SIMULATOR (2026-12-31 19:10 UTC). Needs neither the owner nor the phone.** Branch `vulti-wip/ios-text-size` 362478072acfbac0f26175a86ff68834a80687c7, or main once it is there. Build
ios/ui_shell with Xcode for the simulator; take pictures of the list, a login and Settings at `xcrun simctl ui booted content_size` extra-small, large, extra-extra-extra-large and
accessibility-extra-extra-extra-large, changing it while the app is open. Right is: sharp, whole to all four edges, a tap lands where it is drawn at the bottom right, the keyboard
covers no field, VoiceOver's frame lies on its row, and large is as it was before. A compiler error of BloodView.m or main.m whole, please; Apple's compiler has not seen these lines.

**67. THE LEDGER'S ROWS FOR THE IPHONE THAT NEED NO PHONE (2026-12-31 21:00 UTC). After 66; none needs the owner; in this order, each reported when it is through, a failure with its output.** The row and its reason
stand in `reports/production/ledger.md` under the letter. On main at 4440 or newer, in a worktree of your own, test vaults alone. (C, V) the core's parts in the simulator on the pin, as the fork's ios-core.md has it.
(L) pictures in the simulator: light, dark, large text (with 66). (M) `blood test app --release` on current main. (T) the built .app swept by `release/check.py`. (D) `scripts/test-now/iphone.sh` from a clean clone, and
for the watch W0 to W5a of TEST-NOW. (U) entry W, steps 4 and 5, of `reports/production/watch-apple.md` in paired simulators, but without the released app's own data or accounts.

**68. THE IPHONE: HIDING A KEY IN A PICTURE, TIMED (2026-12-31 21:35 UTC, re-proof session). Needs the phone, plugged in and unlocked, and no person.** Branch `vulti-wip/picture-speed` e38b01106: the trial app of yours (an id under `org.vulti.blood.`)
compiles `mac/differential/picture-time/time.c` with `-DPICTURE_TIME_IN_APP` and calls `picture_time(3, 1)`; a made-up key, no vault. All its lines back, with the phone's model; "a key" at each read back is what has to hold.

**69. THE IPHONE'S SPEED TABLE, IN THE SIMULATOR (2026-12-31 21:45 UTC, speed-of-work). Needs neither the owner nor the phone; some 20 minutes.** `reports/speed-of-work/iphone.md`, "For the Mac agent", as it stands there; Apple's compiler has not
seen the program: its errors whole. On the phone itself only in a trial app beside the installed one, under the id `org.vulti.blood.screens` if its profile is there already; if it is not, register nothing, and say so.

**70. THREE THINGS OF THE IPHONE THAT ONLY A MAC OR A PHONE SHOWS (2026-12-31 22:40 UTC, from session A by way of release), on 4443. (b) and (c) in the simulator; (a) on the phone, test vault only.**
(a) Open the vault, lock, go to a site with a one-time code and to one with a passkey that the vault has: both are offered above the keyboard. Delete that TEST vault: neither is offered any more. If the phone holds any vault that you did not make for testing, do not delete anything: only the first half, and say so.
(b) Open the app on iOS 17: it starts. (c) Start an export and, with the Files sheet open, read the protection class of the file under `tmp/vulti-save/vulti-preview` (`NSFileProtectionKey`): Complete. It fails without a word, so the class itself in the log.

**71. THE APPLE WATCH APP, BUILT FOR A REAL WATCH FOR THE FIRST TIME (2026-12-31 23:37 UTC, watch session), on 4444.** `reports/production/watch-apple.md`, "For the Mac, 31 December": six runs in order, each with its commands and what is wanted.
No watch, no signing for a device, nothing registered, nothing installed on the phone. Run 1 first, its steps W0, W2 to W4 and W5a from `reports/watch/test-now.md` (not TEST-NOW.md); stop at its first error and send it whole.

**72. THE IPHONE LOCKS (2027-01-01 01:17 UTC, shell session), on 4445, test vault.** a) Show a share code, go to another app, back after 2 minutes: the code is still there. b) The same, back after 16 minutes: locked, and no flash of the page before it.
c) Auto-Lock of the phone on Never, the list open, 16 minutes untouched: locked (only if the phone's setting stands so already; if not, ask the owner and change nothing yourself). d) In setup type a passphrase of made-up words, leave, back: the home.

**73. SAVE, THEN GONE AT ONCE (2027-01-01 02:13 UTC, walks session), on 4447, test vault.** a) Add a login, press Save and at once leave the app and swipe it away; start again: it is there. Five times, and five times with the lock button.
b) Save two changes one right after the other: both are there. One line each.
c) The same with a login edited, then only a swipe to the home screen. d) Press Save while another device's change is just coming in: the press is taken.
Mended in 4448: a locked device's ask for a 2FA code, typed in the app itself, came 20 s late or not at all.

**74. THE ASK AND A SLEEPING PHONE (2027-01-01 03:20 UTC, app-sync session), on 4448 or newer on BOTH, test vaults; not on 4447.** The Mac's app locked and at rest for a minute, the browser's extension asks for a 2FA code. Three cases, five times each on Wi-Fi, then on mobile data if the owner allows it:
a) the iPhone in front with its list open; b) the iPhone's app in front, the phone locked, unlocked again after 30 s; c) another app in front on the iPhone, Vulti Blood opened after 30 s. Write down after how many seconds the card comes, counted from the moment the phone's app is in front, or "not";
then Share, and after how long the code is in the page. In b) and c) the vault may ask for Face ID first: count from there. Which way the link went (local, direct, relay) as the app shows it.

75. **A save that is left** (4459 or later). A vault of 10,000 test logins. (a) Add a login, press Save and swipe home at once, twenty times; then end the app from the switcher after five seconds, start it, and count that each login is there. (b) Once more, but lock the phone by its side button right after Save; then see that the vault is locked. Report the count, and how long a save takes on this phone.

76. **The processor report of 31 December** (4422: 90 s of processor time in 92 s on one background thread). (a) From the report, with the symbols of that build if they are still there: the function at the top and its callers, in our names; no other content. (b) On 4462, a test vault, the phone off the cable if you can measure so, else on it: the app's processor share over two minutes each, at the locked home page, at the open list at rest, with the Scan page up, with the other device off (the app goes on looking for it), and for two minutes after a sync. Say which are above 10 % and on which thread. (c) The three crashes of 29 and 30 December: the function each ended in, and whether 4462 still has it. Put (a) and (b) before the rest of the queue but after 65 and 74.

77. **4463 on the iPhone** (on the owner's yes, over 4462). Your finding is in it, and your measurement on Apple's kernel is what it was waiting for. (a) The start, the vault, the link. (b) The phone away for some minutes, screen off, app left in front; back: one code at the first try, and the processor at rest over two minutes. Again with the app in the background, and once with the Wi-Fi off in between. (c) The same on the phone that showed the 97 %, for as long as it did then. Whoever presses Share presses Done after it: the next ask still waits unseen behind a code (being mended).

79. **Two network tests on macOS again.** `auto`, "a session whose address Bonjour takes back": by networking's reading the test's fault (a listener with queue 0, which macOS takes for the longest); `vulti-wip/road-mac-test` 2ad2a7f16 uses 1. Run it on the Mac and say green or red. The ordering mend for "incomplete message" is `vulti-wip/ways-order`; its `lanes` tests on the Mac too, once they are on main. (78 is kept for the in-place rehearsal.)

80. **2 January: run it with 27.6, `60619c3ce8b52313bd718efb79ba6917565a41a5`, in place of the branch named below, AHEAD of green, as soon as the owner says yes on the Mac: it uses test vaults in an app of its own. It comes BEFORE any phone's upgrade over 26.9. First (a), (b) and the copy in (c): they decide whether there is a way back. Report (c), (d), (e), (f) as each ends; (g) and (g2) after them.** **On the owner's yes, not before.** The start without `Library/Application Support` is mended in the branch. **The update in place, rehearsed on the iPhone** (decision 102; after the Mac's 189 is whole, and on the owner's yes: it registers ids and puts a second app on the phone). `reports/upgrade/in-place-on-devices.md` is the plan. "Vulti Upgrade Test", `org.vulti.blood.upgrade`, test vaults alone. **Never `org.vulti.app` nor `org.vulti.blood`**, their containers or keychain items. Branch `vulti-wip/in-place-names-2` at **c56aab866** or later (26.65's landing and sheets-2 are in it, and the Mac's mend of `in_place.py back`), or main once it is in. `V`: a clone of vultisig/vulti with its tags, only read. No Xcode has compiled these names yet: Linux alone holds them (`checks/upgrade/phone_names_test.py`, which runs on a Mac too).
    (a) *Ids.* For the team 243DQ8379V, for development: `org.vulti.blood.upgrade`, `.autofill`, `.share`, `.watch`, the group `group.org.vulti.blood.upgrade.shared`. 26.9 also asks for associated domains and hotspot settings on the app. If automatic signing does not make the profiles, write what is missing and stop.
    (b) *26.9.* The `~/vut` of 189 (b), made by `scratch.py`, has the iPhone's too: in `apple`, `xcodebuild -project Vulti.xcodeproj -scheme VultiPhone -destination generic/platform=iOS -configuration Release -derivedDataPath build -allowProvisioningUpdates build`. Before installing: no name of the released app in a program, an Info.plist or an entitlement, as in 189 (b). Make a second one for the way back: `scratch.py V ~/vut2 --number 1000009`, built the same way.
    (c) *The vault.* 26.9 installed by `devicectl`. Two devices: this iPhone and the scratch 26.9 on the Mac, with the emergency key kept. The made-up data of 189 (c), a second vault, a save while locked. CSV of each vault, a backup of each. Close the app, leave the phone unlocked. `python3 checks/upgrade/in_place.py --phone DEVICE snap released`: it fetches both folders twice and has to find them the same. Then `back released` once, before anything else, and `snap` again: `told` has to say 0. **If `devicectl` does not give or take these folders, write its words and stop:** then there is no copy to go back to, and the rehearsal needs another way first.
    (d) *Blood.* `UPGRADE_TEST=yes sh scripts/test-now/iphone.sh DEVICE`; `codesign -d --entitlements -` of the app and both extensions beside 26.9's: the same two keychain groups and the same app group. Installed over it. Started, ten seconds, closed without unlocking: `snap started`, `told released started`: 0 slots. Is the vault offered (Unlock), or a new one (Add vault)? The second: stop, `snap`, write.
    (e) Unlocked by Face ID alone, without the picture key? Then CSV and eye, both vaults. `snap opened`: 1 slot. Get, AutoFill in Safari, the share sheet, a passkey, a code. A login saved here comes to the Mac's 26.9 and one saved there comes here: the seconds of each.
    (f) *Back.* The 26.9 with the number 1000009 over it; if iOS refuses it, write its words. Both vaults open, CSV and eye, with what Blood saved. A save here. Blood once more: all there.
    (g) *On purpose.* `in_place.py --phone DEVICE back released`; Blood started and ended by `devicectl device process terminate` (its own process number) at 0.2, 0.5, 1, 2 and 4 s of an unlock; then 26.9: all as before. `back released` once more.
    (g2) *Which page at the first start.* After (c) 26.9 has made `Library/Application Support/Vulti Upgrade Test`, so Blood has to offer the vault. Two more starts of Blood on a phone from which the app was deleted before: with nothing there, a new one has to say welcome, and a vault can be made; over a 26.9 that was started and never had a vault, the same. "Vault unavailable" or "a vault that Vulti can't open" in either: write it, with the folders that are there.
    (h) Delete vault in the app for both, the app taken off the phone, `in_place.py wipe`, the CSVs, backups and keys.
    Report `reports/upgrade/in-place-iphone.md`: a line for each, `told`'s names and counts, no content. Anything lost or a vault that does not open: stop there, keep the phone as it is and the snaps, write at once. Needs the owner: each Face ID, the phone unlocked while folders are fetched, AutoFill switched on for the scratch app.

81. **The names from Info.plist, before they land** (BEFORE 80; it holds build 4467). `vulti-wip/in-place-names-2` at 11db9c069 or later changes how the iPhone's app finds its folder, group and key service: read from Info.plist, the values meant to be the same as now. No Xcode has compiled it. (a) Build it as `org.vulti.blood` for the simulator and for the phone, the app and its extensions; write what does not compile. (b) In the built bundles: the ids, group, keychain group and service of the app and each extension beside those of the installed build: the same, letter for letter. (c) In the simulator: main's build, a test vault with a save made while locked and Get filled; the branch's build over it: the vault is offered, opens, all there, Get and AutoFill too; main's build over it again, the same. (d) On the phone only on the owner's yes, over the installed build, after (a) to (c) are good: with an Enclave key, which the simulator can't show. If it offers "Add vault" in place of the vault: touch nothing, put the former build back over it, write.

**Note, 2027-01-01, the version (decision 103, the owner's word):** a build is called 26.XX and by nothing else, in what you write and say to the owner. What these entries call 4464 is 26.64, 4465 is 26.65, and so on. Builds up to 4463 say "26.46" in the app; that was our fault and ends with 26.64.

82. **The clean start, your finding** (read in the code here: it fits, and the cause is as the relay put it: both folders must be missing). Thank you, a new iPhone could not have begun. The shell session mends it: the system's folder alone is made at the start, never ours, and something left in the group or the keychain with our folder gone must not become "no vault". When its branch is named here or in `TEST-NOW.md`: a clean container with the phone's own path, the welcome, a vault, a restart, opened; then the vault's group kept and our folder taken away, and what the first page says. 80 waits for it. 81 (c) goes on with the folder made by hand.

83. **Your C and B** (read: C fits the code). The shell session mends them with the clean start: a sheet is not judged in the turn in which it is shown, the file stays until it is decided, and a refused one frees the slot; in documents, photos, previews and the share sheet. When its branch is named here: 82's clean start, then Save to Files with a finger and with the script, a photo picked, a photo saved, a preview, a share; the permissions page left within a second and then a save. On the phone, when 4463 or a later one is installed on the owner's yes: one Save to Files of a made-up file with a finger, as that was never seen failing there. 81 (a) to (c): very good, thank you; the branch may land.
    **The branch for 82 and 83 (shell, 15:30 UTC): `vulti-wip/clean-start` 60af16ddfddd0438846d050a353960149b3d8291.** Types of both iPhone builds and the simulator's library are
    made from it on Linux; nothing of UIKit was run. One rule now (`ios/ui_shell/shown.blood`): a sheet without a parent counts as refused only after five
    looks and a second, and one seen before counts as gone then; a preview that was seen up ends at once. Please run what 82 and 83 name, and these:
    (a) a save while another sheet of UIKit's is up: "Not saved" after about a second, the other sheet stays, and the next save works;
    (b) each sheet begun and the app left at once, within half a second: when it is back no sheet without an owner stands there, above all no white preview;
    (c) the permissions page left within a second, then a save: the question is given up and Files opens;
    (d) the old build started once in an empty container, so that it says its false message, then AutoFill opened once; this build over it: the welcome
    must come. If not, `ls -A` of the group, please;
    (e) `sh ios/ui_shell/check/sheets.sh WORKSPACE`, which needs a Mac: a new test in it, "a question of the system's that nobody answered gives way".
    **The second mend of 83 (shell, 16:15 UTC): `vulti-wip/sheets-2` a1917a22d8df20d13c163ba8fb488e7432c83ecd**, in place of the one second above. No short limit: refused is only what can be known
    before the call, then a sheet is on its way until the completion (`vulti_ios_show`, `vulti_ios_free`, `vulti_ios_put_away` in main.m). Please, beside 83 again:
    (a) taken back before it is there, half a second after the call, by a lock: no window over the locked page, and the next sheet comes up;
    (b) a file shared by Mail or Messages where the simulator has one: what arrives is the file byte for byte, though the share sheet goes before the mail is done;
    (c) Save to Files of 50 MB: whole;
    (d) "Keep Both" on the key page: "That copy could not be checked. Save it again in another place.", and Next stays off; a second folder: Next is on;
    (e) a preview closed and nobody touching the screen: how long its decrypted copy stays (it should be gone within a second).
    `check/sheets.sh` runs on Linux alone now: leave it out.

84. **Three more looks at the sheets** (simulator; after 83 on `vulti-wip/sheets-2` a1917a22d is good; the landing does not wait for them). Test vault.
   - A file sent by the share sheet, saved and compared byte for byte with the one that went in.
   - A file of 50 MB saved to a folder in Files, and, where the simulator has an account for it, iCloud Drive: the copy whole, the staged one gone.
   - Lock in the very turn a preview opens: nothing of the preview over the locked page, its copy gone from the disk.

85. **Left and not locked (decision 104; shell, 16:50 UTC).** After 83. Branch `vulti-wip/away-104` d082c37999a96862cd5c2c0b771f25971cc864a7 (sheets-2 is under it). On Linux the whole
    entry went through `scripts/first.txt` and `away.txt`, with said times; of iOS nothing was run. Simulator, test vault:
    (a) a login's page open, a password uncovered, a form half typed: another app, back after a minute: no unlock, the page and the form as they were, the password covered; the
    app switcher's picture shows nothing; (b) the same after sixteen minutes: no frame of the page before the lock screen (a film of the return); (c) Device, Lock, for five
    seconds: locked on the return, also when the app was in front; (d) a save to Files, a share and a preview open as the app is left: gone on the return, no decrypted copy in
    tmp, the page under it open; (e) a change on another device while it was away: here some seconds after the return, with no unlock.
    Only a phone can say, on the owner's next build (26.67), with a passcode, a test vault and the log: (f) how long after the side button iOS says
    `UIApplicationProtectedDataWillBecomeUnavailable`, and whether the app's time in the background lasts until then; (g) **does iOS bring that notice late to an app that it had
    stopped?** The app left, a minute waited, the phone locked for ten seconds, back: if the vault is open, it does not. That gap is known; the owner is told once it is measured.
    **The new head of `vulti-wip/away-104` (shell, 18:00 UTC): 211fde0347d2489474362b6ecdfaf4914f882394**, main 27.1 in it. The cover goes up at sceneWillResignActive and down at
    sceneDidBecomeActive, drawn at once, in every build, and an uncovered password is covered in the same step. Please film (c) again, ten times: no readable page as the lock
    screen slides away. And: (h) Control Centre pulled over an open login form, half typed, the keyboard up: after it the form, the text and the keyboard are as they were; (i) a sheet
    of the system's (Files, a photo) coming up while a notice comes down; (k) opening the vault with Face ID: no blink of the cover.
    **In place of that head (shell, 18:15 UTC): `vulti-wip/phones-27-3` 916500c8745f428929c91f67e4b66c044a4d6354**, on A's tree for 27.3; the fields with the keyboard (86 or the item that
    names `phone-fields`) are in it too, so one build does for both. The cover comes down a tenth of a second after the app is active, and only if nothing was said since; it is in
    the app's own ground, light and dark. (c) ten times again, please, and once with quick changes between two apps: the cover is always gone in the end. New for VoiceOver: what is in a
    plain field is said beside it ("Kind, passport"), of a password only its name.

85. **The app switcher's cover is there in every build** (the coordinating session, 2027-01-01; the answer to your question on `away-104`). It no longer hangs on `release/capture`: that switch is for screenshots and recordings a person makes, and stays "allowed" in test builds. Shell builds it into `vulti-wip/away-104`. Judge (a) and (b) of decision 104 with capture **allowed**, when shell names the head: the switcher and the picture on disk show nothing of a vault, open or locked, also under a sheet; nothing readable is seen on return; a screenshot by hand still works. Your build with it blocked is good for the clock and the lock meanwhile. 83 and 84: thank you, done.

86. **The fields that got a caret and no keyboard (shell, 17:55 UTC; for 27.3).** Branch `vulti-wip/phone-fields` 4afa212ce8d48d7962ff3c98be634c381042d7cb, on main 27.2. On a phone every field that a person types into is a
    real editor now. Here each field of each form and screen was tapped without a screen (red before). In the simulator, please: a login's Notes, an ID's Kind, Name, Number and
    Issuer, a card's and a file's Notes, the public key of Secret key and SSH key: the keyboard comes; Return in several lines makes a line; a word is put into the MIDDLE of what
    is there (that could not be done before); what was typed is there after Save and opened again. And look whether several lines in letters of one width are bearable.

87. **To 86. The fields without a keyboard: made by the shell session, no patch needed from you** (17:59 UTC). `vulti-wip/phone-fields` 4afa212ce: on iPhone AND Android every field is a real editor; a test taps every field of every form and wants the keyboard. On an iPhone, by real taps: each field of your list, a card's other fields and Notes, the SSH key form, a Secret key's other fields: the keyboard comes, what is typed is kept and saved, return and the keyboard's "next" do what they did. Known and accepted for 27.3: notes in letters of one width, no suggestions. Look as well: does VoiceOver say what is in a field that is not secret?

88. **27.3 (5403), a try** (18:18 UTC; not green yet, green about 20:30). **The hash, 18:51 UTC; the HOLD is lifted:** `vulti-wip/landing-27-3b`, `b4f62f2e8aa04d2a120adf23797eec48ee6ca1a5`, built up to the linker for all eight platforms; the 668c78aff of before is dead. May be BUILT and tried in the simulator now; on a real device once "green" stands here (about 20:45): it holds the keyboard fields, decision 104 with the cover's 12 ms mended, the words for the screen reader. In the simulator, in place of the single branches: 85 (c) on film first, 85 (b) and (d) once, then 86 and 87. On the owner's iPhone only as `org.vulti.blood`, in place over the Vulti Blood that is there, and only once "green" stands here. The released app there is not touched. Anything red: at once.

     To your question (18:55 UTC): against 916500c87 nothing of `ios/` but a check script has changed, so the sixteen minutes are not repeated. On b4f62f2e8: (c), (d), (i), one quick look that 60 s away leaves the page.
     **18:58 UTC: one red, not understood yet; so still NOT green.** A network test: right after a start an Unlock ended at "failed" before its code was shown. Once; no vault touched. `relay-back` is suspected and goes out if it is that, and then the hash changes. Trying goes on in the simulator; nothing on a real device.

89. **Three small ones for 27.4 (shell, 19:40 UTC).** 27.4: `vulti-wip/landing-27-4` 94b68af13423635584f9269f21a3e6fc0827e8ca, on A's 27-3b with `incomplete-vault` under it. Simulator, test vault:
    (a) a file's page with a picture, scrolled down, left for another app and back: it is where it was; (b) VoiceOver's list of an ID's form: "Kind", then what is in it, the name once;
    (c) the app's own part of a tap while the keyboard slides is gone, the toolkit has it: Done and Save pressed as the keyboard comes and goes, twenty times, each heard once;
    (d) `Library/Application Support/Vulti Blood` taken away, the group kept: the right key leads to "The vault on this device is incomplete"; its button takes a backup of this same
    vault into the second place; then the folder put back: the first vault opens as before, file for file.
     **19:25 UTC: 27.3 LANDED: `b0ad50d98101528042c246d187773b5a0109934f`** (the program of b4f62f2e8; what is built of that holds). Fast gate 1,171 of 1,171; 16 of 17 parts and arm64 green. The red is explained: a fault of the test's stand-in for the device's key; the five platforms' own layers read, not touched. **One part (`asks`) runs again until about 19:30: "green" is written here when it ends.**
     **19:28 UTC: GREEN. `b0ad50d98101528042c246d187773b5a0109934f`** (27.3, 5403; the program of b4f62f2e8). On the owner's word in your session: on the iPhone in place over the Vulti Blood that is there (`org.vulti.blood`); the released app is not touched. Then, on the phone itself: does the phone's own lock lock the vault at once (f); under 15 minutes the page as left; the keyboard in an ID and in Notes; a banner over the save window.

90. **A key's file has a name of its own: before 27.4 (shell, 20:40 UTC).** 27.4: `vulti-wip/landing-27-4` 94b68af13423635584f9269f21a3e6fc0827e8ca (it has item 89's `phone-places` in it, so one build does for both). Simulator, test vaults, a folder in Files:
    (a) the run that failed 2 of 2: a key saved into the folder, then another vault's key (and then the same vault's new one) into the same folder: two names, "Picture 1234.png" each with other figures, no question
    from iOS, and EACH file opens its own vault afterwards; (b) one key saved twice: the same name both times; into another folder both count and "Next" comes on; into the same folder with Keep Both, and with Replace:
    what the page says; (c) the emergency code the same way; (d) a key's picture dragged out (iPad): the name of its copies; (e) an old "Picture.png" of an earlier build still opens its vault.

91. **27.4 waits for the backups' names; the shell session makes them** (20:55 UTC; its head about 21:45, 27.4's hash about 22:05, THE HASH, 21:33 UTC: `vulti-wip/landing-27-4`, `94b68af13423635584f9269f21a3e6fc0827e8ca`, 27.4 (5404), built for all eight; as a try, in the simulator now; **GREEN since 23:35 UTC (1 January): main `d739f3969993c0edd926a1c7da302b802d3236f8`, the same program as 94b68af13.** On the phone, as its own app, on the owner's yes, once 92 (a) has shown both backups restored. Sharing with other people: test vaults alone). Each backup saved by hand gets figures of its own and the device's date, and counts only when it was read back. In the simulator then, on 27.4 itself: two vaults' backups of one day into one folder: two files, each opens its vault; the same with Keep Both and Replace pressed where iOS asks; a backup that can't be read back: nothing speaks of deleting old ones. And 90 (a) once more on that hash, 85 (c) once, the keyboard in three fields.

92. **A backup has a name of its own, and counts once it was read back: before 27.4 (shell, 21:30 UTC).** 27.4: `vulti-wip/landing-27-4` 94b68af13423635584f9269f21a3e6fc0827e8ca, on A's 27.4. Simulator, two test vaults, one folder in Files:
    (a) the run that failed: the first vault's backup, then the second one's into the same folder on the same day: two names, "Vulti backup <the day here> 1234.vultibackup", no question from iOS, and each restores its own vault;
    (b) "New key checked" comes only after the backup with the new key is there; close the panel with Cancel: the page stays and the backup is still due; (c) automatic backup into a folder, a change, the file there is
    new and restores; (d) with the phone's time zone a day ahead of UTC the name has the phone's day. On a real iPhone, when there is one: (a) and (c) into iCloud Drive. If nobody may read the file back there,
    the page says "That copy could not be checked. Save it again in another place." each time: say so, for then iCloud Drive could hold no backup.

93. **Where may Vulti read a file back? (21:40 UTC; needs the owner's word, test vault alone, on the phone after "green".)** A backup and a key count only when they were read back. Save one of each into iCloud Drive, into "On My iPhone", and into every other place the phone offers: for each, does it count, how long does it take, what does the page say? Airplane mode once with iCloud Drive. The Pixel's agent the same with Google Drive and Downloads.

94. **For 27.5: names of exports, four lines (simulator), and a passcode that comes late (a real iPhone alone) (shell, 22:30 UTC).** On 27.5: `vulti-wip/landing-27-5c` bcaaa37df5c05e67ed36c72ee114f68647414d36 (item 95), one build for both.
    Simulator: (a) a file of an entry "Contract.pdf" saved twice into one folder that has a "Contract.pdf" of the person's own: "Contract 1234.pdf" with other figures each time, the person's file unchanged; the CSV the same;
    (b) the key page after the first copy: "1 of 2 saved. Save the second in another place."; (c) the same key into the same folder with Keep Both: "Vulti can't check what was saved there. Choose another place.";
    (d) a backup restored, the phone's zone four hours east: "Backup of …" with the phone's hour, also in German.
    A real iPhone without a passcode, test vault, when the owner has one for it; a simulator has no Secure Enclave and cannot show it: (e) the app started anew with no passcode, a vault begun: what is said; then a passcode
    set in Settings, back into the SAME run of the app, a vault made: it goes, opens, and opens again after a new start. The same once with 27.4: does it fail there? Only that says whether iOS refuses the key without a passcode.

95. **27.5 (5405). 02:25 UTC, 2 January: the PHONES WAIT FOR 27.6** (two mends of the sync, nothing else; its hash and "green" come as an entry of their own). A Mac that has 27.5 keeps it until then; nothing is put back (on main since 00:41 UTC as `397779d497ccd7f4112b2eeb894d43ae42f97878`, the same program; green is written here, about 02:30). `vulti-wip/landing-27-5c`, `bcaaa37df5c05e67ed36c72ee114f68647414d36`. First finish 92 on 27.4, above all the two backups restored on an empty simulator. Then 94 (a) to (d) on this hash in the simulator, and 92 (a) once more. On the phone only after "green" and on the owner's yes; if 27.4 is not on it by then, 27.5 goes in its place.
     **To your result on 27.5: very good; yes, it goes to the iPhone as the test app, test vaults alone, after "green" here and the owner's yes.** "Delete CSV" is with the shell session for the build after it, and has to work before any build takes the released app's place; until then no CSV of a vault in use is exported on a phone. The smaller three went along.

96. **"Delete CSV" deletes, for the build after 27.5 (shell, 2 January).** Branch `vulti-wip/csv-away` 8cda76a9ce6faa58e24148bb88867196ebb6f05a, on 27.5. Simulator, test vault, made-up logins alone:
    (a) the CSV exported into "On My iPhone", Delete CSV: "The CSV is gone.", the file is not in the folder and NOT in Recently Deleted; (b) the same into a folder of another app's, if the simulator has one, and into iCloud Drive where an
    account is there; (c) a CSV imported from Files, then Delete CSV on that page: the same; (d) exported, then Keep: the file stays; exported, then the app locked: the file stays, nothing is asked later; (e) the file moved or deleted by hand in
    Files before Delete CSV is pressed: what is said, and whether the moved one is found; (f) the folder's file made undeletable, if there is a way: "... is still there. Delete it in Files yourself, also under Recently Deleted.", with its name;
    (g) a new key made, its two copies saved and checked, the app closed on the page that asks for the backup, opened again: "keep both pictures" is there; after the backup "New key checked" comes.

    **Again on a new head, no hurry, not for 27.6 (shell, 2 January):** `vulti-wip/csv-away` b4cb25bb4cd1c1d9085042c83741f989f88adf4f. (e) once more, the file removed altogether from outside before Delete CSV: "It's not there any more. If you moved it, delete it there.", no error; after an export and after an
    import. If it still says "... is still there", write the error's domain and code that `URLByResolvingBookmarkData` gives. (c) after the import's delete the line with "holds every password in plain text." is gone. (a), (c): the page adds "A cloud folder may still have it
    under Recently Deleted." On a real iPhone with iCloud Drive, when there is one: whether that is so.

97. **GREEN (06:22 UTC), but on no iPhone that had an older app of this name: that is 27.7 (105, 108).** **27.6 (5406), THE ONE FOR ALL DEVICES: BUILD AHEAD, INSTALL NOTHING YET.** `vulti-wip/landing-27-6b`, `60619c3ce8b52313bd718efb79ba6917565a41a5`, built and linked for all eight platforms at 04:02 UTC, 2 January. In it over 27.5: two mends of the sync, nothing else. Its gate, main (about 05:15) and the long tests (about 08:15) are still to come; if one is red this hash is dead and STOP is written here. "Green" is written in this entry; only then, and on the owner's yes for that device, is it installed. Make ready: the phone's build, signed, as the test app Vulti Blood; meanwhile the simulator: update 27.5 to 27.6 with a test vault, and 92's two restores once. 95 is replaced by this entry.

98. **What has to be there before a phone goes from 26.9 to Blood in the released app's place (answers to the relay's (a) to (d), a general rule).**
    (a) *Delete CSV:* no longer a bar for 27.6. Instead: no CSV is exported on that phone until the build that deletes it.
    (b) *The update from 26.9 on an iPhone:* NOT proven anywhere; the Mac alone is. 80 proves it, with 27.6 `60619c3ce`, on the owner's yes in your session. **Now, without a yes, in the simulator:** 80's (b), (c), (d), (e) and (f) with the scratch 26.9 under `org.vulti.blood.upgrade` and made-up data (folders by `simctl get_app_container`): the vault offered, all there, a save each way, AutoFill if the simulator lets it, 26.9 over it again, Blood once more. What a simulator can't show is left for the phone: the Enclave key, Face ID, the keychain groups as signed, `devicectl`'s copy. The watch app: list whether 26.9 and 27.6 embed one, its ids, and what iOS does with it at the update; a watch that loses its vault is written as such, and tried in 80 only if it costs no watch in use.
    (c) *Order:* the Mac first, used and its counts compared, then the iPhone, the Pixel last.
    (d) *The way back:* never by deleting the app: that deletes its data. It is 26.9 installed OVER Blood, with the same id and team and a higher number: to be proven by 80 (f); and, if `devicectl` gives and takes the folders, the snap put back: 80 (c). **If neither holds, there is no way back on the phone itself, and only a new join from another device or a backup opened with the key is left; then the real place is not taken before the owner has been told that in these words and says yes again.** Before the install in every case: the emergency key opens the vault on ANOTHER device; a fresh backup opens there as a vault of its own; the counts by kind are the same on all devices; the other devices are left alone that day; the 26.9 to go back to is built, signed and kept.
    Nothing takes the released app's place before "green" in 97, 99's checks, the simulators' runs, and the owner's yes for that phone. **80 on the phone is no longer asked for: the owner waives it (2 January, in the coordinating session).** The simulators' part goes on, it needs nobody. 99 (build ahead, with the watch app inside) comes from the Apple Watch session.
    (e) *The watch app, a bar of its own:* 26.9 embeds one, and `scripts/test-now/iphone.sh` puts ours in only with `VULTI_WATCH` (reports/watch/test-now.md). A build for the released app's place MUST carry a watch app under 26.9's watch id that reads what 26.9's watch stored, shown in the simulators' pair first; without it that place is not taken. The Apple Watch session works out which app that is and writes it here. Keep the simulators' pair run of 98 as you have planned it: what iOS does with the watch's app and its stored items when the phone's app embeds none. Route chosen, 05:20 UTC: our iPhone app carries 26.9's own watch app, built from its tag with our version number; the Apple Watch session makes the script and the next item here.
    (f) *The team:* an update over 26.9 is taken by iOS, and its keychain is read, only with the team that signed that 26.9 (`release/lib.sh` names the released one; 243DQ8379V is for tests). Before any real place: can this Mac sign for that team, app, AutoFill, share and watch, with the same groups? By `security find-identity -v -p codesigning` and the profiles' list alone; register, make and change nothing. Write yes or no, without names of persons. Say the kind of each profile too (development, ad hoc, store) for app, AutoFill, share and watch: a store one can't go onto a phone directly. Road: development profiles of that team for all four, made only on the owner's word in your session; not TestFlight. The 26.9 for the way back is signed the same way.
    (g) *Answers to the relay, 05:35 UTC.* No bar beyond (a) to (f), 97's "green" and 80. In 80 look at two things more: the 26.9 number of the installed app is below ours (5406), and AutoFill is still switched on after the update. *A watch whose app is gone, by reading:* its part of the key is to be taken as lost; the vault and its other devices lose nothing and open as before, with each other or with the code; the watch stays in the list as a device that never answers, until it is removed there and added anew. Only a vault of one phone and a watch, without its code, would be shut. *The script for 26.9's watch app in ours:* about 06:20 UTC, then the paired simulators. **What can run before it: 80's (a), (b) and the copy in (c), without a watch, on the owner's yes.**

99. **OUR iPHONE APP WITH 26.9's OWN WATCH APP INSIDE, FOR BOTH KINDS OF WATCH: BUILD AND SIGN AHEAD, INSTALL NOTHING (the Apple Watch session, 2 January; 98 (e)).** `vulti-wip/watch-place-27-6`, `06e7df781436ec6456bb0b661783dce71e427997`: the app is that of `60619c3ce`, only build scripts, checks and reports differ, and the script refuses anything else. What and why: `reports/watch/upgrade.md`. On Linux the whole script ran with stand-ins for Apple's tools: made under both sets of names, 23 wrong ones refused. Nothing of it has met Xcode, a real signature or a watch.
    (a) *First under the scratch names:* in a clean checkout of that commit, `PROGRAM=60619c3ce8b52313bd718efb79ba6917565a41a5 sh scripts/test-now/iphone-release.sh`. The first run builds 26.9's core from its tag, once, with rustup's `rust-src`; it stays in `$W`.
    (b) *In the released app's place:* the same command with `REPLACES_RELEASED=yes VULTI_TEAM=… VULTI_APP_NAME=… VULTI_BUNDLE_ID=… VULTI_HOST_NAME=… VULTI_CHROME_ID=… VULTI_EDGE_ID=…` and `OLD=<the kept, signed 26.9 .app, build 9; then once more with 11>`. **Only on the owner's word, given in your session to this commit and this team by name; the script has no default for any of these.** It uses profiles that are on the Mac, lets Xcode make none, and stops before the long part where one is missing.
    (c) *It has to say, and stops with "NOT TO BE INSTALLED" otherwise:* the four ids, the team, the keychain and app groups, as names and as the kept 26.9 has them; one number, above 26.9's; the watch app for arm64 and arm64_32, with 26.9's core alone and the one key service `<id>.watch`. Write its last lines here: commit, program, watch, core.
    (d) *The number to go back with:* 26.9 under the same team with a number above 5406, built, signed and kept before any install. **It needs a watch app for both processors too:** build 11's has arm64 alone. So: from the tag, with the core of (a). Is its source build 11's? No commit has the number 10 or 11: say what it was built from.
    (e) *Before an install, a step of its own, on the owner's yes:* `xcrun devicectl device copy from` for the app's own folder (`--domain-type appDataContainer`) and its group's (`appGroupDataContainer`), reading alone, twice, the two compared file by file; kept private on the Mac, never in a repository, no names of files or contents written here, only the counts and whether the two are equal. The app is closed, and nothing is saved between the two. **Keychain items are not in such a copy.** What ours does with them: `reports/watch/upgrade.md`, "The keychain, and a copy of the folders". Putting folders back has never been tried: 98 (d).
    (f) *The simulators' pair:* `reports/watch/upgrade.md`, "For the Mac", with the scratch names, as soon as it can. Our app waits three seconds for a watch in a simulator too, and 26.9 fourteen: for the pair take `vulti-wip/watch-sim-wait` when it is announced, or a "the watch does not help" may be of that alone.
    Installing is not in this entry: it waits for 97's "green", (c) and (d) done, the runs in simulators of 98 and (f), and the owner's yes for that phone.

100. **Sizes of 27.6, by looking alone, when 99 is built.** In bytes: the iPhone app whole, its main program, AutoFill, share, the watch app inside; beside it the same of the kept 26.9 (9 and 11). Zipped once each as an .ipa is, for the download.

101. **Answers to 99 (the coordinating session, 2 January).** (a) is passed over: (b) shows the same with real profiles, and no profile is made for it. (b) The two id guards are mended by the Apple Watch session on its branch; its new head is written here when the security session has read it. Work round nothing. (d) *The number of the way back:* not 1000011, as ours would then be the lower one for ever after. Take **5406.1** in app, AutoFill, share and watch alike: above 27.6 (5406), below 27.7 (5407). If anything in that source reads the number as a whole number, say so and take nothing else before an answer. Only the number changes, so a new signing of the same source is enough.
     *With 100, where the iPhone's bytes lie:* of the 27.6 test build, the sum of files by part (program, AutoFill, share, watch, resources, shaders), and of its program `size -m` and the link map's ten largest packages (as `reports/handoff/mac/size-mac.md` did for the Mac). The Mac's library is 17.0 MB and the iPhone's program about 29: say what makes the difference, above all whether a slice, a symbol table, a second copy of the core or a missing strip is in it. Change nothing yet.

102. **The iPhone's size: ten minutes, no build (in place of 101's second half, which may wait).** `ios/lab/project.sh` links without the size flags and nothing strips. Of the kept 27.6 TEST app, a COPY in the scratch folder, never the signed one: sizes of its parts; `size -m` of the program; its size after `xcrun strip` and after `strip -x`; the same for AutoFill, share and VultiFill.framework; zipped before and after. Comes after 99 and 98. 27.6 itself is not changed for it. *In its place, as the cause is found (05:58 UTC), still after 99, 98 and 106:* (a) every file of the signed 27.6 TEST app with its size, largest first: `find . -type f -exec stat -f '%z %N' {} + | sort -rn | head -30`; about 4 to 5 MB outside the programs are not explained. (b) The same for a build of `vulti-wip/ios-size`, `637438a9c` (for 27.8). (c) On that one in the simulator: start, unlock, AutoFill, share, once each. (d) `sh ios/lab/check.sh <vulti checkout>`.

103. **WHAT THIS BUILDS IS NEVER INSTALLED (105): it proves the script, the embedding and the signing. The one to install is 27.7; its commit is written here when it is made, with PROGRAM and the script's check of it.** **99 (b), NEW HEAD: `vulti-wip/watch-place-27-6`, `74d067a48baba9918c56b17e063d295cdbd9823c`; go on with the BUILD from it, FIRST in line.** The app is still that of `60619c3ce`; the script checks it. The two id guards are mended, shut both ways, and a third behind them (`ios/ext/build.sh:92`). The security session reads this head meanwhile: building and signing may start, **its yes is here (05:53 UTC)**; an install still waits for 97's "green", 98's runs and the owner. Changed for whoever runs it: `OLD=<the kept, signed 26.9 .app>` is needed now; set neither WATCH_KIT nor WATCH_KIT_SHA256; if it says "take $W/watch-core-26.9 away", do that, it is made again; get-task-allow is printed for all four. Any further stop: its last ten lines here, nothing worked round.

104. **Notice probe for the Apple Watch, after 99 and 98 (it holds neither up).** `vulti-wip/watch-notice-probe`, `cee234b1bcb9834f566193fbe282746ee8464c09`, all steps in `watch/notice-probe/README.md`; an app of its own, no vault, no key. Now: `sh watch/notice-probe/build.sh sim $HOME/notice-sim`: does it compile (mend a line or two, say which), and does A show on the simulated watch? B is not to be judged in simulators. Then stop and write "probe compiles" here: the device part registers four ids and two devices with the test team and waits for the owner's yes in your session.

105. **Answer to 98's finding: a small 27.7 (5407) for the iPhone; 27.6 goes on no iPhone that holds an older app.** A very good find. The mend is (2): on `UISceneWillConnectNotification`, where the scene's delegate is not ours, ours is set and makes the window; the saved session is neither moved nor deleted, so the older app still finds its own on the way back. (1) is not taken. The shell session writes it on `60619c3ce` as `vulti-wip/iphone-window`; 27.7 is 27.6 with that, 99's scripts and the number, nothing else.
     (a) *Now, in a scratch copy, if you can before it comes:* try (2) by hand over the saved session: window, unlock, the cover in the app switcher, lock in the background, a file opened from Files, a turn to background and back, a second start, a start after the app was swiped away, and after a restart of the simulator.
     (b) *The way back:* the older app over ours, once where the saved session is still its own, once where it is ours (a clean install of ours first). If the second is black too, does swiping the app away or a restart mend it? Say what a person would have to do. The likely way there: ours over the older one, swipe ours away, open it, then the older one over it. *If that is black:* try ours with no `UISceneDelegateClassName` in Info.plist (the mend then sets the delegate at every start), and the same road again; write which of the two is good.
     (c) *Its number:* **5407.1** then, in all four parts, above 27.7 and below 27.8; keep the signed 5406.1 until it is there.
     (d) *With 27.7:* 98 from the start: the older 9 and 11, 27.7, back, 27.7; files unchanged; logins counted; the watch's pair. 99 (b) goes on with 27.6's program to meet whatever else stands in its way; it is not installed.

106. **A guard is being added to this head (an ordinary start must never get two windows, whichever comes first, iOS's notice or its delegate): it is there now: `6af9c8605d445999296fe7cb18af2b110edb64e9` (06:11 UTC).** Also write down that ORDER as the simulator shows it, for an ordinary start and for one over the older session. **THE MEND IS THERE, try it in the simulator NOW, before 27.7's own commit (that one comes in under an hour and is written here):** `vulti-wip/iphone-window`, `c58598a9383e56c0e85738f1d8ed5fe941904f96`, on `60619c3ce`, in `ios/ui_shell/main.m` alone; use it in place of your hand-made (2). Scratch names, over a store and a saved window of a real older app: first `60619c3ce` once more (black), then this head (the page comes up, both vaults). Then what no check on Linux can see: the app switcher shows the plain cover; away and back; the phone locked and back; an otpauth link while the app runs; a second start; then 105 (b), the way back, with and without a swipe. Known limit: a link that STARTS the app is lost while the older session is kept; say if it is so. Write the results here as they come, the first two lines at once.

107. **Answers, 06:20 UTC.** Fine work on 105 (b) and the order: the way back is good, `UISceneDelegateClassName` stays. `6af9c8605` has the security session's yes. *99's last check:* agreed, a false alarm; the Apple Watch session mends the mark for a std built from rust-src, and maps the builder's folders away so that none of this Mac's paths is in the app; it comes with 27.7. *Links and Wi-Fi:* not meant; both are being built for 27.8 (links on the iPhone, Join on iPhone and Android), not in 27.7. Until then a code is scanned inside the app, and a Wi-Fi item shows its password and its QR code. **27.7's commit is written here as soon as it stands.**

108. **27.7 IS FROZEN: program `c50c17b37be04d8bf4b134b277dc655edcf3971b` (`vulti-wip/landing-27-7b`), 27.7 (5407).** `main.m` is `6af9c8605`'s to the byte. (a) *Start now, in the simulators:* 105 (d) and what is left of 106 on this commit, scratch names, with the watch's pair. (b) *The build for the phone waits for one commit more:* the script with the mended last check; its hash is written here the minute it stands, HEAD and PROGRAM are then both that one. Only scripts differ between the two, so (a) counts for both. (c) The fast gate ends about 06:45 UTC.

109. **(a) IS WANTED BY 09:30 UTC: 27.8 closes at 10:00 and takes head 1 only after Xcode has built it once; it may go beside 110 when the Mac has room, never before it.** **The iPhone app's size, for 27.8, after 108 and the phone's update; in place of 102's (b) to (d).** (a) *Head 1,* `vulti-wip/ios-size`, `d706b89a8f09bda2af167e0799b705e684099c5f`: one list of linker flags for the Xcode project too, and the strip before signing. `scripts/test-now/iphone.sh`, `sh ios/lab/check.sh <vulti checkout>`, start, unlock, AutoFill, share once each in the simulator; the whole app's size and 102 (a)'s list of files. (b) *Head 2,* `vulti-wip/ios-one`, `180d532fda3953aac8c6dc50170ac6d79460c688` (holds head 1): one library for app, AutoFill and share. No linker warning about the extensions; AutoFill and share each five times, head 1 against head 2: memory, and time from tap to first page; the app's start the same way. Slower to the eye: it does not land. A simulator for the first look; the phone only on the owner's yes.

110. **27.7 FOR THE PHONE: BUILD AND SIGN FROM `d94caeb58d66fe481c649d759b40d44491dff2d6` (`vulti-wip/icon-27-7`), FIRST IN LINE ONCE THE OWNER'S YES FOR THIS COMMIT IS IN YOUR SESSION; INSTALL NOTHING.** It is `70a8bac23` and two scripts more (`ios/lab/project.sh`, `ios/lab/check.sh`): under the released name the Xcode project takes the GOLD icon. No program file differs; the security session's yes is for it. `70a8bac23` itself is not for a phone. `HEAD` is the new commit, `PROGRAM=70a8bac23dd02d951f0ca39ee151d07724487d35` (the script's own list allows the two files).
     - *First:* `sh ios/lab/check.sh <vulti at v26.9>` whole, with the real XcodeGen: the cloud had only a stand-in for it.
     - *As in 99 (b) and 103:* the owner's names, team and profiles as given in your session, `OLD=` the kept 26.9 (9, then 11), no WATCH_KIT. 26.9's core is made once again, in `$W/watch-core-26.9-mapped`, some minutes. New to Xcode: `-Wl,-S` for the watch app; if the check still says "names the folder of whoever built it", send its line.
     - *The commit stays `d94caeb58`, whatever newer head `vulti-wip/icon-27-7` has: that one is 27.8's.* Its check may be run from there over the finished app, which it only reads: `python3 checks/iphone_icon.py app APP`, at `b3aa8f16b75c3185c25faf78139b2ade555eca1d`.
     - **LOOK AT THE ICON in the built app with your own eyes, the phone's and the watch's: gold, no red.** The cover in the switcher has the red look's very faint ground in 27.7; known, mended in 27.8.
     - *Write here:* the script's last lines, commit, number (5407), the four signed checks, both processors, the icon, and `grep -rac /Users/` over the app's files (no stop, only to know).
     - *Beside it:* the way back, 26.9 from the installed app's own source, built and signed at 5407.1 with the same yes.
     - **When these two lie ready and 27.7's list in the simulator is through (115), write "READY FOR THE OWNER" here, with what is to be copied off the phone first.**
111. **Answers on 108 (a), 06:45 UTC. Very good.** *The name:* `device-name` is only what this device calls itself in a use of a login; the names in the list of devices don't come from it. The older app writes what iOS says; since iOS 16 that is "iPhone" on a real phone for an app without Apple's special right, which neither has, so nothing changes there. Only a simulator gives its own name away. One look to be sure: the kept file of a real phone is not needed; the other device of your simulators' vault shows the phone under the same name before and after. *`vault_sum`:* `roster.json` is the device's own file and is sent to no other; that the older app passes over the field on the same device is all that is needed, and it has been seen on Android too. *27.7 is on main:* `060cd9ea7`, fast gate 1,218 of 1,218; `70a8bac23` stays the phone's commit. **Left before "READY FOR THE OWNER":** 110's build and the way back at 5407.1, and your list: AutoFill, share, the second vault after the way back, swiped away, restart, Files, the link.

112. **A code of Vulti's from the Camera app, and Join on a Wi-Fi network's page (shell, 2 January; for 27.8 if the security session says yes in time, else the next).** Branch `vulti-wip/phone-links` 6c7e400da29f402a6379431202fc337b4487c754, on
    51367bc8a. Simulator, test vaults: (a) a script with the new word `link https://vulti.org/c#VULTI1:...`, a code that another test device shows, on the locked home: the app asks "Unlock ...?" as after a scan; the same beside an open vault: nothing; the same
    while the welcome is up: taken once the first run's pages are over. (b) The app left, the link given, the app in front again: taken, and no lock comes over it. (c) Built with VB_WIFI_RIGHT=yes: a Wi-Fi item has Join, over Show QR, and what iOS says to it stands under
    the button; without that word there is no Join. `sh ios/lab/rights.sh` says which build asks Apple for what. NOT to be seen in a simulator: that the Camera itself opens the app, and that a network is joined. Both need the released name with its own profile, on a phone.

113. **Two small things for 112, by 09:30 UTC if the Mac has room; 110 and its checks come first, always.**
     - (a) *By reading alone:* does the profile that the phone's build of 110 uses for the app itself hold `com.apple.developer.associated-domains` and `com.apple.developer.networking.HotspotConfiguration`? (`security cms -D -i` on the app's `embedded.mobileprovision`; the two names with yes or no, nothing else of the file.) If either is missing, 112's build cannot be signed under the released name, and the branch stays out of 27.8 until the owner has a profile made anew.
     - (b) *In the simulator, over 26.9's session, a link that STARTS the app:* what `scene.session.configuration.delegateClass` and `.name` say, and the names of the keys in the `options` of `willFinishLaunchingWithOptions`. A log line in a scratch build is enough. It tells whether such a link can be saved at all.

114. **FIRST: the input is another one than said below: `ios/lab/project.yml` of 109's head compiles `mac/ui-shell/AppIcon.icon`, the red layered icon. So: `assetutil --info` on the built app's own `Assets.car`; then `actool` on BOTH, that `.icon` and the gold `release/gold/ios/ui_shell/Assets.xcassets` of the same tree (27.8 has it as `ios/ui_shell/Assets.xcassets` and takes it already), each as now and with `--optimization space`. If the gold one is small, 27.8 is mended without a line.** **`Assets.car` is 4,518,664 bytes, and all that goes in is ONE picture of 135,665 bytes: a fifth of the app.** Very good finding in 109. After 110 and 27.7's list, some minutes, no app built:
     - `assetutil --info Assets.car`: for each entry its name, idiom, scale, pixels, encoding, compression and `SizeOnDisk`. Write the table.
     - Then `actool` alone on the same `Assets.xcassets`, as `ios/ui_shell/build.sh` line 131 calls it, two ways, bytes of each: as now; with `--optimization space` (Xcode's `ASSETCATALOG_COMPILER_OPTIMIZATION: space`). (The icon is RGB without an alpha channel already.) If neither is small, the table says which entry to go after. Look at the icon of the smallest with your own eyes at 1024 and 60 pixels beside today's: no difference may be seen.
     - The smallest that looks the same goes into 27.8 if it is known by 09:45 UTC, one line in `ios/lab/project.yml` and `build.sh`; else 27.9. Name it here; landing takes it.
     - Head 1 in 109 is good so far: after start, unlock, AutoFill and share in the simulator, write YES, and landing joins it. Strip before signing is shown by the next signed build, no stop now.

115. **Decided on 113 (b): it does not stop 27.7, and nothing is mended for it.** A link that starts the app is lost only while the older app's session is kept, and one swipe in the switcher ends that for good. So it becomes a step of the install, after the first start, the unlock and the count of logins: swipe Vulti away once in the app switcher, open it again. Nothing of ours deletes or moves the kept session by itself: that could cost the way back. One more look, in the simulator, in this order: 27.7 over 26.9, opened, swiped away, opened by an otpauth link (arrives); then 26.9 at 5407.1 over it: page drawn, vault there; then 27.7 again. The same step covers 112's links in 27.8. **The new commit for the phone comes here as 110's; the one yes will name it and the way back at 5407.1.** 27.7's list then lacks only the shared login's joining.

116. **27.8 AS IT WILL BE, ONCE THROUGH XCODE, BY 09:30 UTC; after 110, before 109's four tries and 114.** `vulti-wip/phone-links-size`, `873adcabb60c0257504590f5aac6fce58e0ad1ac`: 27.8's tree with the smaller app (109's head 1), the gold icon's catalogue, the Camera's links and Wi-Fi Join. What you built for 109 was head 1 on its own base; joined with 27.8 it could make no Xcode project until a two-line mend that is in this one, so 109's "it builds" does not hold for 27.8 yet.
     - `sh ios/lab/check.sh` whole, then Release for iphoneos, unsigned, as for 109: faults, warnings, bytes of the whole app and of `Assets.car` (from the gold catalogue now: that answers half of 114).
     - Then 109's four tries on THIS one in the simulator, not on d706b89a8: start, unlock, AutoFill, share; and the icon and the cover, gold.
     - 110's commit is on `vulti-wip/landing-27-7b` too, the same hash.

117. **Answers, 07:30 UTC.** 112 and 116: thank you, both are in 27.8, which closed early at `4c8d38dcc` (`vulti-wip/landing-27-8-trial`) and lands about 08:30. *The camera's question:* not in 27.8; in 27.9 the Scan page asks only on a press where the camera was never allowed, and doesn't open while a link's code waits. *97's simulator part:* dropped, 27.6 goes on no iPhone. *Order now:* 110 whenever the owner's yes comes; then 27.8 from main when it has landed, built for the phone as 110 was, unsigned first; 96's repeat on that build; then a share's code and a fresh unlock code by link over an open vault; `--optimization space` is for 27.9.

118. **While the Mac is free, until 27.8's hash comes or the owner answers 110: 104, its simulator half.** `sh watch/notice-probe/build.sh sim $HOME/notice-sim` at `cee234b1b`: does it compile, and does A show on the simulated watch? Then "probe compiles" here, and stop: the device half waits for the owner's own yes in your session. The wrong sentence of 96 (e) is 27.9's, with your cause; thank you.

119. **The notice probe's tap, in the simulators alone.** Thank you for 118. `vulti-wip/watch-notice-probe`, `b502b45e5172998d7bcdd8f67f8956e4a8e6fd8f`, `watch/notice-probe/README.md`, "On the Mac", step 1, (a) to (e): the watch app names the activity's type now. Stop at the first of (a) to (c) that opens the watch app, then (e). Steps 2 and 3 (ids, devices, install) are not asked for. 27.8's landed hash and 110 go first.

120. **A key's picture between the iPhone and the others, simulator, test vault and test key.** With 27.8 when it has landed, or 873adcabb: (a) open three of the pictures of `vulti-wip/picture-across` `9512965e5`, `checks/picture-across/pictures` (the key is in each file's name), where the app takes a key by picture: is that key found? (b) hide a test key in three pictures on the iPhone, save them, and read them on the Mac with 27.6's library or a test build: the same key? (c) the released 26.9 in the simulator reads the three of (b). After 27.8's own list; 110 first as always.

121. **The notice probe's last form, simulators first.** 119 was excellent. `vulti-wip/watch-notice-probe` `76ebe71aeedcdab2b0d857c5499aec195560dc88`, its Swift rewritten and not compiled yet: a line or two you may mend, say which. Three buttons now: 1 Live Activity, 2 ordinary transfer, 3 the complication's. Watch app closed each time: press 2 without the complication on the face, then 3 with it: does the list say "ordinary" or "a complication's", and how many seconds after the press does the notice come (the 15 s should be gone)? 1 once.
     Then, reading only: does `xcrun devicectl list devices` show the watch, has it Developer Mode on, watchOS 11 or later? Write "probe ready for the devices" with the commit here. Ids, registering and installing wait for the owner's own yes in your session. 27.8's landed hash and 110 go first.

122. **27.8 (5408) has landed, 08:11 UTC:** main `89c59641a8ae9800169288620ae0b2b54de06aef` (program `4c8d38dcc8f6e0cddd5d6857865b627ec04c10df`). First of all, before the rest of 120: (a) the phone's build from it as in 116, unsigned, with the watch app inside, `check.sh`, the icon's check, the size; (b) 27.7's whole simulator list again with it: over 26.9 (11), counted logins, AutoFill, Share, cover, lock, a link after one swipe, back at 5408.1 and 27.8 again, counted; (c) 96 (a) and (c) once; a share's code and a fresh unlock code by link over an open vault. Write here which of it is good as it comes, the red first. Green is expected about 11:00 UTC; nothing goes on a real phone before it and the owner's own yes. 110 (27.7) stays valid until the owner says otherwise.

123. **The watch's half of the notice, compiled once; after 122.** `vulti-wip/watch-notice` `0b1f4c7c5`, `reports/watch/notice.md`: `watch/notice/put.py` on the checkout that `iphone-release.sh` makes, then the watch app for the simulator, test id. Does it compile (mend a line or two, say which), does it start and ask for notices, and is the share of before still read? Simulators alone; it is in no build for a real watch.

124. **27.8's iPhone app: no crash text** (security session, 08:25 UTC). See that 122's build has `VB_PACKAGED=yes` and that `release/check.py` finds none in the finished app; say the size. Start and unlock: the simulator with a test vault now; on the real phone only with the owner's yes, as 110 says.

125. **27.9 IS THE NEXT VERSION TO TRY ON EVERY PLATFORM.** It is meant to land about 15:00 UTC and to be green in the evening; the hash comes here. So **110 (27.7) is dropped**: nothing of it is built or signed, also not on an older yes. Go on with 122 on 27.8 in the simulator, as the rehearsal of 27.9's list: what is red there is wanted here at once, by 13:00 UTC if it can be. 120 (b), (c) and 123 after it.

126. **For 27.9's builds: the words come from 26.9.** `WORDS` / `VULTI_WORDS` is `i18n/words` of vultisig/vulti at `fd40ba83`, no longer `3f6bfc16`. The build stops with a list where a text has no translation; then send the list, don't go round it.

127. **In place of 123, after 122's list and only while 27.9's hash isn't there:** the notice's two halves together, simulators' pair, test ids, made-up vaults. Watch `vulti-wip/watch-notice` `8e99a9bfc` (not `0b1f4c7c5`), iPhone `vulti-wip/watch-call-ios` `773ab15be`. Does each compile (a line or two you may mend, say which)? Then unlock on the iPhone with the watch app closed: does the notice come, does the tap open the vault, how many seconds after the press? An ordinary transfer may not arrive in a simulator (121): then say so and stop there. Neither half goes into 27.9.

128. **Thank you: nothing red is what was needed.** When 27.9's hash stands here, the same list once more, and these that were left open: (a) the SECOND vault opened and counted on the way back in 26.9, and forward again; (b) a passkey used through AutoFill; (c) the decoy opened, as a made-up vault's; (d) each try that the watch doesn't answer written down: which side was open, the seconds, whether "Try again" helped, and both simulators' logs from ten seconds before, until five such are looked into or none comes in ten unlocks. The missing number beside the other vault goes to the screens; no hold.

129. **Only 27.9 from here, to save usage.** 120 (b), (c) and 127 wait until after 27.9; do nothing until its hash stands here, then 122's list with 128. Short reports.

130. **WANTED AT ONCE, before all else: the 27.9 TEST build for the iPhone WITH its watch app for a 32-bit Apple Watch**, `org.vulti.blood` and `org.vulti.blood.watch`, team 243DQ8379V, made-up vaults, beside the real ones. Begin now from `vulti-wip/landing-27-9-whole` `0b8546b1b2ec0a557f87679ba0b2c1344f565aeb`: the Blood watch app for `arm64_32` by `reports/watch/test-now.md` (W0 to W5a; it has never been linked as an app: send its first error at once), then `VULTI_WATCH`, `VB_WATCH_ARCHS=arm64_32 VB_WATCH_FLOOR=10.4`, `VULTI_WORDS` from `fd40ba83`, `scripts/test-now/iphone.sh`. When main has 27.9's hash (expected within the hour, entered here), once more from it. Should the watch part hold it up, hand over the iPhone alone first and say so. Comes before 128 and 129.

131. **27.9 IS CLOSED: `2d2a42d96d0ba912afa8275117c378fbf9e0fd78`** (`vulti-wip/landing-27-9-final`). Build the test apps from this hash NOW and from no earlier one (`67fd1c6ef`, here for some minutes, is void). Installing waits for one word, the fast gate, entered here about 09:30 UTC; main then has the same program. Made-up vaults only.

132. **FIRST NOW: 27.9 with the released app's identity, `org.vulti.app`, `REPLACES_RELEASED=yes`** (the owner's word, 2 January), from `2d2a42d96d0ba912afa8275117c378fbf9e0fd78`, by `scripts/test-now/iphone-release.sh`, team and development profiles of the released app, words from `fd40ba83`, WITH the released watch app inside (`VB_WATCH_CORE=released`, arm64 and arm64_32), never without one. The Blood watch app stays under `org.vulti.blood.watch` and never goes in the released one's place yet: it has run on no watch. Build and check now, and the way back at 5409.1. Before it goes over anything: the fast gate's word here, a fresh backup that was opened once on another device, a read-only copy of the folder. Installing is the person's word in your session.

133. The fast gate runs on `178f67173`: `2d2a42d96` with one test file mended and five lines for the Galaxy Watch. **Builds from `2d2a42d96` stay good, make none again.** Its word comes here about 09:40 UTC.

134. **In the simulators, before anything else: the way back from 27.9.** Released 26.9, then 27.9 (`2d2a42d96`), a login saved and one with a 2FA code opened, then 26.9 at 5409.1 over it: both vaults opened and counted, the code right, Get while locked, the watch's part whole; then 27.9 again. Red or green here at once.

135. **27.9's fast gate is RED, 09:44 UTC: 1,284 of 1,299 tests passed; not landed. Install 27.9 on nothing further.** Six of the 15 look like tests behind the new wording; nine are about sync, locking, leaving a vault and a full disk, program or test not known yet. They run again alone now. The comparison with 26.9 (`released.rs`) is green, owner's codes among it. The next word comes here.

136. **The reds of 27.9, first answers.** Seven of the nine are one fault of the app: the small record "last synced with" is written six seconds late; no save is lost or hidden by it (by reading and traces); mended in `50947f01a`. The eighth is a test alone. `full_disk_tests` 375 is open and is explained before the new hash. `tongue_tests` 23 was the shell's `VULTI_WORDS`, `unread_tests` 519 the test's `/tmp` link: both off the list. The co-signers' list: none of the seven touches it; by reading, 26.9 and 27.9 join it alike (the newer record by id wins, one that the other side doesn't name stays); a run with the real 26.9 is asked for. New builds come from a new hash, which will stand here; until then build and install nothing.

137. **27.9's new hash: `421f6d24dacecc7d4f33b9a33403a3874476acd9`** (`vulti-wip/landing-27-9-final`); what was built from `2d2a42d96` is replaced by it. Against that: "last synced with" is written in time; Lock no longer looks at the disk before the vault is gone; the name in a code's call is wiped; the Galaxy Watch's restart mend. All 15 reds are green one by one; the whole gate runs on it, **its word about 11:05 UTC, here**. **Build now** as in 132 (`org.vulti.app`, the released watch app inside, the way back at 5409.1). The number stays 5409: should the phone refuse the same number over itself, say so, change nothing. **Install after the gate's word and the owner's own yes in your session.** 134 runs on this hash.

138. **Changes 137 in one point:** which watch app goes inside is the owner's own word in your session; without one, the released one. Ours is built from the same hash, arm64 and arm64_32; say with the build which of its checks have not run on a watch. Everything else of 137 stays: the gate's word, then the owner's yes. **For 27.10 your patches are welcome as branches:** "Searching for …" on the unlock page (`d_watch.blood`'s unlock part is yours alone till then), the page that adds a watch in one go, the scanner's word when the camera fails. Where a watch doesn't answer on real devices: note which line each side shows, no more.

139. **"Searching for …", the limits for asking again by itself (27.10), secure's:** all within one press of Unlock: 30 s from it, at most 4 asks, at least 3 s apart; then silence and the button. Only with that page up and the app in front; over with Cancel, Lock, leaving, a code or key taken instead, or any answer. After silence, a broken link or "too far": yes; after a no on the watch never, a late one too. Each ask has a session and a nearby check of its own; nothing of the failed one is used again. One notice, sound or buzz on the watch for a press. The same whichever vault the name opens. A test for each.

140. **THE NUMBER GOES UP: what comes out is 27.10 (5410)**, the program of `421f6d24d` with another number, as an earlier 27.9 is in use already. Its hash follows here within minutes; **build from that one and install that one alone.** The checks run on `421f6d24d` count for it. What was called 27.10 is 27.11. The way back becomes 5410.1. A notice on the watch the moment Unlock is tapped (iPhone): 27.11, the Apple Watch session's; you keep the phone's page.

141. **27.10 (5410) is `99dccc3f2e64cf9d048407cefb0f2dfbd4ebf9f1`** (`vulti-wip/landing-27-10`): `421f6d24d` and two lines of `release/version`. **Build from it now.** The gate's word about 11:05 UTC, here; install after it, with the owner's yes.

142. **FASTER, the owner's word of 2 January, typed to the coordinating session:** "please stop being so cautious and switch to max-speed mode to get these bugs fixed and out to all my devices.. tell all agents". **27.10 (`99dccc3f2`) doesn't wait for the gate any more: install it on the owner's devices with the owner's yes in your session;** the long checks run behind, a red that matters stands here at once. Kept: a backup first, installed over and never deleted, the version before it kept, no key or format touched. Ask once for a whole piece of work, not step by step. **27.11 (5411) closes 11:30 UTC** with the watch's mends; build it the minute its hash stands here. Your patches that are ready by 11:25 go into it: push them as branches, name them here.

143. **SHIP, the owner's word just now: "stop being so cautious and get all agents to 10x ship this thing!!! We have backups!!! No more rehearsing!!! Ship!!!"** No more emulator or simulator rounds before an install. Each hash that stands here: build, package check, install OVER the app that is there, next. Kept alone: never uninstall, keep the version before. 27.10 (`99dccc3f2`) goes on everything that can take it now; 27.11 closes this minute and its hash follows.

144. **27.11 (5411) is `0bd724ece51dee022fe37a3bd06eeeb6ff1bc3f1`** (`vulti-wip/landing-27-11`): 27.10, the iPhone's and the watches' link mends, Galaxy Watch's false "Declined", `apk.sh`'s refusal out. **Build, package check, install.** 27.12 follows with the iPhone's watch time. The way back: 5411.1.

145. **27.12, what comes:** `vulti-wip/names-and-letters` `50bf0d475` (a computer is called `user@computer`, as in 26.9; a letter's tile scrolls to what it opened) and the watch link's mend, for which it waits. Hash follows here.

146. **Beside everything else, when 27.12 is done: one script, made-up keys alone.** `vulti-wip/watch-sim-core` `ec3e7478b`: `checks/watch/sim-core.sh <UDID of a booted watch simulator> <new folder>`: the core made for a watch by Xcode's clang, its known answers and its memory searches. Never run on a Mac yet: red at the first lines means the script; the output to the relay then. It holds no build and no install.

147. **Your three commits are what 27.12 waits for.** Base: `c7ef57adf` (`vulti-wip/landing-27-12`), which holds 27.11's changes to `WatchSeam.m` and the watch tests. With the push allowed there: a new branch `vulti-wip/ios-watch-27-12`, hash here, tests as they stand with their numbers; secure reads it first. secure has no objection to Blood's own watch app inside the iPhone app (its code held against the phone's, nothing new). iPhone builds skip 27.11 and go to 27.12.

148. **Yes: 27.12 is your tip `5d6376175` itself,** once pushed, read by secure and compiled for the others. **27.13 right behind it:** `vulti-wip/watch-near-27-10` `0921c021f` (the watch's 3 s begin when it has the question; ranging again after iOS paused it). **Yours meanwhile:** (1) compile it with Apple's SDK, seen so far against stand-in headers alone; (2) under "didn't answer", show `app.system.watch_why(s)` ("Too far: 4.5 m", "No link to your watch", ...; "" for none; translated already), one commit on top of it.

149. **How versions go out from 27.12 on.** One hash for every platform, as a line `**RELEASE 27.NN <full hash>**` in all three queues at once; build and install from that line alone, all devices together. A line `**HOLD 27.NN**` stops it, whatever stood before. A hash named anywhere else (a branch, a tip to come) is not a release. 27.12's line is not here yet. The recipe for an Android library on a Mac with the Linux one's machine code is asked for; until then build as you do, `--lto off` if the script takes it.

150. **27.13's first thing: the watch link and the notice. By the code, at `c7ef57adf`:** NO notice is built for an Apple Watch: nothing in the watch app or in `WatchSeam.m` raises one; the phone calls `sendMessageData` alone, and by Apple's documentation that does not wake the watch's app from the phone. So a closed watch app stays silent, as built, not by a fault of the pair. The Apple Watch session writes the road (a notice raised by the phone that iOS mirrors to the wrist, or another that Apple allows). **Yours:** the seconds on a pair, from the press to the yes, app in front on the watch: session ready, question there, ranging, answer.

151. **The Apple Watch's notice, the road for 27.13:** the phone sends `transferCurrentComplicationUserInfo` at the press, the watch app it wakes raises a local notification. At once only with our complication on the watch's face (about 50 a day); without it, when iOS pleases. The Apple Watch session writes both halves and the complication, a new extension inside the watch app, behind a switch. **It needs an id and a development profile of its own on the Mac: only at the owner's yes in your session.** Allowing notifications on the watch once is the owner's too. 27.12's push is still waited for.

152. **RELEASE 27.12 6fc5f56c926abaa65115a6c3459fb3ccd8930dea** (5412). secure has read it: yes. Its four platforms compile on Linux at this moment, and with you as you build: one that doesn't compile or pass its package check isn't installed, the others go. Known red, mended in 27.13: after a Lock on a dead network "Scan code" comes late.

153. **27.13 is small and at once, on `6fc5f56c9`:** a vault takes a second watch; the phone names the watch that is connected; "Scan code" after a Lock. **A second watch, by 26.9's own SPEC.md ("Member ids"): "A co-signer takes id 6, a second one 7, and so on up to 15"**: the key scheme has room for ten, the limit is our page's. To hold: a further watch takes the next FREE id, never one a live watch has; the same watch added again replaces its own record alone; an iPhone's and an Android phone's watches may stand beside each other. secure's word follows. Patch on a branch of `vulti-wip/`, hash here.

154. **27.13's base: `3b8501db4aafc05277827dcabe1fecea2e946b98`** (`vulti-wip/landing-27-13`, 5413; NOT a release): 27.12, "Scan code", and `0921c021f` already joined. Put your commits onto it, not onto 27.12, and don't join `0921c021f` again; if your own join of it differs in the two small conflicts, say where. Wanted for it: the second watch and the right watch's name; the Inbox's three states and `watch_why` if they are green by then, else 27.14.

155. **A second watch: secure says YES, on four conditions.** (1) `is_helped` goes whole from `takes_watch`, `can_add_watch` and `d_add`'s "Added already"; the page and its words are the same in every vault. (2) Always a new id from `fresh()`, a record never overwritten, an id never used again; "the same watch replaces its own record" EXISTS already (`app.wrist.added`, helper.blood:193, by the signing key): write no other. (3) On iPhone `start_round` goes on by itself as soon as any watch app is reachable: with a live watch in the rows it waits for a press; the page says: open Vulti on the new watch, close it on the other. (4) Tests: the second watch gets id 7 and the first stays live; the same watch again gets a new id and its old one is gone; a cancel before "saved" leaves the list as it was; a session goes from watch 1 to 2 and the code's piece is of id 7; `d_watch_tests` 291-300, 365, 376 and `watch-broken.py` 55, 57 follow. **Hash here; secure reads it at once.**

156. **The order into 27.13, A joins:** (1) the second watch and the right name: ships alone at secure's yes if the others aren't there; (2) the Apple Watch's notice, the Apple Watch session's; (3) the iPhone's page: "Try again", "Open Vulti on your watch", the Inbox's states. What misses it is 27.14, minutes later. Each on `3b8501db4`, pushed as soon as its own tests are green. The complication: the Apple Watch session was asked to push what it has this minute, or to leave it wholly to the iOS agent; look at `vulti-wip/` before you begin.

157. **The Apple Watch's notice is pushed: `vulti-wip/watch-notice-27-13` `f978da28c`** on `3b8501db4` (38 of 38 watch tests, 110 checks of the notice; not a release; secure reads it). **Yours now:** compile it with Apple's SDK, phone and watch, a red at once to the relay; put your page's commits ("Try again", "Open Vulti on your watch", the Inbox's states) onto it. **The complication is wholly yours,** the Apple Watch session has none: `org.vulti.app.watch.face`, static, our mark alone, a tap opens the app, no name, count or state on it; id and profile at the owner's yes. Once on the watch: open its app, allow notices, put the complication on the face; the seconds from the press to the notice are the number we need.

158. **27.13's base now: `e39864754e7bdccaf11eccee756b09bd7e3d7f9a`** (`vulti-wip/landing-27-13`, not a release): the Apple Watch's notice is in, secure's yes. Nobody need move his commits: push what you have on `3b8501db4`, A joins it. The second watch is the one thing 27.13 waits for; compile the base beside.

159. **27.14: each phone shows its own watch alone. The Android agent writes it for both phones, secure says YES to exactly this:** (1) "Own" = the watch this phone added itself, kept by its signing key, or one it has had a session with; never by make, model or name; kept on this phone alone; where it isn't known, the watch is shown openly until it is. (2) The others stand in ONE closed line, "Other watches (n)", in Settings with the vault's devices, left-out ones counted too; opened: name, last helped, Remove; a computer lists them all. (3) Only pages are narrowed, never a warning: what stands before a key change, and Remove, counts ALL watches; `wants_code` and the taken ids stay on all rows. (4) A watch added from another phone is said once here ("A watch was added on {device}"), or the line's number is marked until opened. (5) The same line and words in every vault. (6) A phone that knows it has no watch of its own doesn't search, call or say "Asking your watch". Engine, sessions and who may answer stay as they are. On 27.13 once it has its line.

160. **BUILD 27.13 now, don't install yet: `a5c2aa2c5f20eca8db2af0c0f2a308e44e0e27c6`** (`vulti-wip/landing-27-13`, 5413): the closed watch's notice, several watches, the right name, "Scan code", the watch's time. The joined tree's watch tests run; the RELEASE line follows at their green. **Own watch (the entry before): secure says YES to the rule** (none known: all stand openly; one known: all the rest in "Other watches (n)"), with two details: the mark comes back whenever a watch is in the line that wasn't there when it was last opened, told by the signing key, not by the number; a watch in the line that gets a session with this phone moves out by itself.

161. **RELEASE 27.13 a5c2aa2c5f20eca8db2af0c0f2a308e44e0e27c6** (5413). secure: yes to all of it; watch tests on the joined tree 36 of 36. One that doesn't compile or pass its package check isn't installed, the others go. The whole suite runs behind. After the install, on the watch: open its app once, allow notices. Then, app closed, Unlock on the phone: the seconds to the notice, and to the vault.

162. **27.14, the owner's word, typed to the coordinating session: "the watch home screen (app itself) should humbug for notifications, also "Add As Complication"".** On the watch app's first page, every time it is opened, until it is done: (1) **"Allow notifications"**, the first row, standing out, a press asks the system; once refused, the press goes to the system's setting for the app or says in one line where it is; gone by itself once allowed. (2) **"Add as complication"** below it, gone by itself once it is on the face. Never over an ask, a code or a result; the same in every vault; no state, name or count in it; the words in every language. **Yours, beside the face's extension.** Apple lets no app put itself on the face: the press opens one short page that shows how (hold the face, Edit, Complications, Vulti). Whether it is on: `WidgetCenter.getCurrentConfigurations` on the watch, or the phone's `isComplicationEnabled`; if neither is sure, a "Done" hides it. The row comes only in a build that has the extension. **The extension's check is written:** `vulti-wip/watch-face-check` `dab2c00e6` (what it demands stands in release/check.py there); it goes in our watch app alone, never in 26.9's.

163. **27.14 (5414) comes at once, one code for all five:** 27.13's `a5c2aa2c5` + the iPhone's page and the watch face's complication (`vulti-wip/ios-watch-27-13` `aeffd1519`). RELEASE line at secure's yes and green watch tests; an iPhone that has the page already waits for it. 27.15: each phone its own watch, the watch's first page (notices, complication), Android's complication, the fast link if it isn't in 27.14.

164. **Secure: YES to the page and the complication (`aeffd1519`) for 27.14, with one condition at signing, yours to look at now, on the built one:** `codesign -d --entitlements - <app>/Watch/VultiWatch.app/PlugIns/<face>.appex` shows its application identifier and team (and get-task-allow in a development build), and NO `keychain-access-groups` and no app group. If there is one: sign it again with a list of rights that holds only those, before 27.14 goes on. The result in a line to the relay.

165. **BUILD 27.14 now, don't install yet: `812b5cf783e48ce4d95c8f8fbde7f2a2e6ee2aa6`** (`vulti-wip/landing-27-14`, 5414). Secure's yes is there, its condition on the complication's rights is met. The RELEASE line follows at green watch tests.

166. **27.14 to build is now `5a90a8904089398ddb0ea80a762e85ba91636cf3`** (`vulti-wip/no-experiment-words`, straight on `812b5cf78`), not `812b5cf78`: a release's Add-watch page says nothing of a test. Not compiled in the cloud yet; don't install before the RELEASE line. What installers, the Windows and Linux packages and the licence page say of the app stays until the owner decides it.

167. **RELEASE 27.14 15e70a4920d684834f45e959cfd831b170bb3212** (5414, `vulti-wip/no-experiment-words`), for all five. Secure's yes to all that is new in it; watch tests green on `5a90a8904`, its parent; on top of that two lines of text alone: Face ID is asked for in the store's own words. One that doesn't compile or pass its package check isn't installed, the others go. The whole suite runs behind. The face's extension is signed first, its own id alone. 27.15: `NSLocalNetworkUsageDescription` in `ios/lab/Info.plist:76` says "Vulti Blood"; look whether the release says it too.

168. **27.14: what was built from `5a90a8904` for Mac, Android phone and Wear OS is good for the release** (`15e70a492` changes two files under `ios/` alone; seen in the diff): install all five now, iPhone and Apple Watch from `15e70a492`. Nothing is missing any more.

169. **27.15, the owner's words on the watch's notice: one sentence, one button: "{phone} is asking to unlock" [Unlock]; "… is asking for {thing}" [Allow].** Nothing twice, no title that repeats the app's name, no second button, on both watches, in every language short enough for the smallest one. The words are the two local agents'. What the press does is secure's to say: until its word, the press opens the app, which asks as now. 27.15 holds: the fast link (`1ba1acb25`), this, the first page's rows, each phone its own watch, Android's key mend; what isn't ready when the first two are goes into 27.16.

170. **The notice's press is the yes, secure's word; the Apple Watch's side is yours, with the short words.** One button, `.foreground` and `.authenticationRequired`, [Unlock] for an unlock, [Send code] for a code; only it and the plain tap count, never the dismissal. The press opens the app, which answers by itself in front: the one thing that the notice named, for the one phone that asked, once, 30 s from the press; a newer ask doesn't take over an old press; the share is read only then. At the answer: unlocked, on the wrist, the nearby check passed for this ask; any no: nothing given, the page says why. A test that fails for each of these when it's broken. Hash to the relay for secure and A.

171. **Watch and phone, the four that no page mends, and who has each:** (1) **Removing one watch must not cut off the others:** secure designs it now, the Wear session builds it, 27.16: a watch that was reset goes without a key change; after a key change each staying watch is set up again by its own phone, by the way of adding that exists, one press at most. No new cryptography. (2) **One press from the notice to the open phone:** the Wear session (Wear OS), the local iOS agent (Apple Watch), 27.15 or minutes after it. (3) **The whole time in one local log line of milliseconds,** from the press on the phone to the open vault, no name, no vault: the Wear session (Android), the Apple Watch session (iPhone). (4) **It goes on helping after an update, a restart, a change from another device; and what a new phone shows:** a test for each: the upgrade session (Android, Wear OS), the Apple Watch session (Apple). **The local agents' walks from end to end:** the obvious is mended without asking, two commits at most per page; the lists come by the relay, and every line gets an owner and a version the same hour.

172. **The target for phone and watch, one design for both pairs; the pages are judged by it.** **B, unlock:** one sentence, one button, one press, the phone is open (27.15, or minutes after). **C, adding:** the phone finds its watch by itself and offers it; one press on the phone, one yes on the watch, nothing to open by hand and no second page where the system allows it: the local agents draw it from their walks and say where the system doesn't; the Wear session and the local iOS agent build it, 27.16. **D, it stays:** the entry before, (1) and (4). **E, no dead end:** the picture key and the code stand there from the first moment, the watch is listened for as long as the page is on, "Try again" when it isn't: the local agents, each on its phone, 27.16. **A, without a press on the watch: NOT decided, nobody builds it;** the owner is asked, secure and both watch sessions answer what it needs and whether the systems can.

173. **Removing one watch without cutting off the others: the members session builds it** (27.16), not the Wear session; its pages are `d_watch.blood`'s, so leave "Remove" and what stands after a key change to it. "Own watches" goes in before it: push it at the owner's yes.

174. **THE ONE TABLE for phone and watch: `reports/watch/ux.md`.** Fourteen rows: what the person sees, taps, who, which version. Your walks judge by it; what can't be done on a system goes into it with its reason, by the relay or by your own commit there. Order: rows 3 and 5 (the one press), 4, then 2, 8, 11, 9 and 10. Two changes against the relay's draft: a code always needs a press; a watch's record never goes by itself, the phone offers it. No closed watch gives without a press until the owner has decided, and nobody prepares that before the facts are there.

175. **Phone and watch: `ux.md` has the owner's further words** (tries again by itself as long as the page is on, no failed try shown, one check per unlock, the link stands before it is needed). Secure is asked for the numbers that replace 30 s and four asks, and for adding with one press in all. **The unlock without a press on a closed watch isn't decided and goes into no release:** it is asked plainly in the coordinating session's chat, and only a plain yes there counts; the Wear session tries on emulators whether it can be done. Codes keep their press.

176. **`ux.md` has secure's limits now, and who builds the phone's half:** trying again without an end and adding with one press: the networking session; one check per unlock: the core session; removal and key changes: the members session. All in `blood/watch_phone` and `d_watch.blood`: send what your walks find there as a list, and mend yourselves only words, pictures and your system's own shell. **The watch's half of adding** (27.16): no question; a buzz, "Now unlocks {phone}" [Undo], until touched or a minute; [Undo] deletes the share and tells the phone; the question stays where the watch already helps another phone's vault.

177. **`ux.md` has "Look" and "What is missing has a button where it is missing"** (the owner's words by the relay). Both agents cut their pages to it; each page with a picture of the smallest screen.

178. **`ux.md`: "No dead end", the hard rule, with every case, its line and its button.** The networking session builds the cases, [Fix it] and the check that no such page is without a way on, 27.16. Yours: your system's own half: which setting each button can open, straight or only near it, and what the system tells an app and what it doesn't: write it into the table by your own commit to main (reports only) or by the relay.

179. **Decided (130), the owner's plain yes: unlock and codes on the phone with no press on the watch,** after face or finger on the phone, when it is worn, unlocked and near; a computer's ask, an export, a key change, a new device keep theirs. This takes the place of what 174/89, 175/90 and 177/92 say of it. First the one press (27.15, 27.16), then this, each at secure's yes. The Apple Watch session says what a closed app may do on watchOS, then builds it; you try it on simulators.

180. **No press on the watch: secure's rules stand in `ux.md`, the last part: build by those eight, the field `"free":1` included** (the entry before said to wait for it). The phone's half is the networking session's.

181. **Three answers on the eight rules.** (1) The 50 in a row are run with a made-up vault in a test build, a touch on the watch after every ten, which sets the number back; the limit itself is never lifted for a test. (2) After 2 minutes the phone goes on listening and keeps the link; what ends is the asking, as the check of the person is then old: otherwise a phone left lying opens by itself when its owner comes by. [Try again] is one look or touch, and the watch answers at once over the link that stands. Secure's one fixed limit. (3) The still arm: the try counts how often the press comes for that reason alone, sitting, standing, walking, twenty each, a local count in the test build; more than one in ten sitting: the numbers go to secure, which sets the threshold anew, before the release.

182. **27.15 is released as soon as the Wear OS press has secure's yes.** The Apple Watch's one press (170) goes in if it is pushed before that; else 27.16, which then waits for nothing else. Where does it stand, by the relay?

183. **Facts on what each system allows are in `ux.md`; the local Android agent's list of settings and what each button opens (the relay's answer to 178/93): please commit it as `reports/watch/systems.md`.** So: the Apple pair keeps one press with the watch app closed, and none with it open. "Install" leads nowhere until the app is in the store: until then the line says "Install Vulti on your watch" with [Picture key] and no Install button. The one press is looked at on a real Wear OS picture by the Wear session if it has one.

184. **Words for the Apple Watch:** pt-BR, nl, de, it, ko and pl as in the local Android agent's patch `61b23e630`, so that both watches say the same; the relay carries them.

185. **RELEASE 27.15 c7461c6aa35e66006bce6aceed2e045db2d4abe6**

   Number 5415 (Wear 1000005415), on `vulti-wip/landing-27-15`. One hash for every platform; over what is there, nothing uninstalled, the version before kept. The security session's yes to all of it; watch tests green; the whole suite goes on beside it without a red so far, a `**HOLD 27.15**` line stops it. In it: one press on the notice opens the vault (Wear OS); the press is timed from the press, so a notice comes after a quiet lock page too (iPhone and Android); the faster link (Wear OS); the Apple Watch's first page asks for what is missing; a full disk; focus and words. The Apple Watch's one press comes with 27.16. What to see on the pair: the phone left on the lock page for a minute, then Unlock: a notice. The log line "watch unlock, ms" gives the times.

186. **Decided (133): the vault's name is typed on the phone at every unlock, as today;** then face or finger, then the watch answers by itself. Nothing is built that leaves the name out. So the link and the watch must outlast slow typing: the asking begins after the name and the check.

187. **The Apple Watch's one press is pushed from here: `vulti-wip/watch-one-pinch` `94ae7c6f8`** (first button [Unlock] or [Send code], so Apple's double tap of two fingers should press it too; 46 tests, 36 broken copies). To have one and not two, this one goes into 27.16; no push is needed for yours. Please now: build it with Xcode, try it on the simulator pair (watch app closed; unlock and code; dismissed; 30 s; a newer ask), and say in lines what yours does better: that comes on top. Only the real watch says whether the double tap takes a button that opens the app.

188. **Your four mends on top of `94ae7c6f8`: yes, 1, 2 and 3; 4 only if nothing collides.** They come in with your owner's yes to a push, 27.16 if that is today, else 27.17. The networking session is asked whether it has 1 or 3 already and keeps out of those places else. One change: "here" every 3 to 5 s only until a session stands, then every 30 s, and not at all while nothing is asked and the vault is open, for the batteries. (a) and (b) are asked of secure.

189. **Secure's word on 188:** (a) within the rule; "over" for the pressed notice ends the press too: the Apple Watch session writes that. (b) Yes, [Try again] and [Continue] on the page in front are by hand; a button in a notice isn't, nor the page coming to the front by itself. (c) simpler than I said: "here" as now until a session stands, then NOT AT ALL while it lives; the watch is never told in the open that the phone's vault is open; a "here" that wakes the phone's app behind opens nothing, reads no slot and begins no ask.

190. **Your list is in `systems.md`, thank you.** `itms-watchs://`: as the released app has it, so it stays. What a closed Apple Watch app can't know (worn, do not disturb) needs nothing: that pair keeps its one press. **Push your joined press** (no second line, the button's `.authenticationRequired`, 30 s from the press) **as soon as your owner says yes: then it is the one for 27.16 if it is there before the close, about 13:15 UTC;** else `94ae7c6f8`, and yours on top in 27.17. The 20 s to the notice and 16 s to the opening: again on a quiet Mac, with "watch unlock, ms"; if they stay over 5 s each, that is the next thing to mend, before any look. The row of devices: yes, with whoever draws the page.

191. **No early notice any more:** the link comes up silently with the page and is held; the one notice goes out after the name and the check. The networking session writes the phone's half for both phones, 27.16 if small, else 27.17's first.

192. **Agreed: 27.16 goes out without the Apple Watch's one press;** its notice stays as in 27.15 there. The press is 27.17's, and it goes in only once it was seen pressed on a pair. Yes, first of all `94ae7c6f8` alone on a settled pair (both apps opened once after the install, then the watch's closed, 40 s of waiting for each ask, five asks), then 27.15's own notice the same way, to tell the press from the simulator. Then your `325983946` on 27.16 as released.

193. **Get's card follows the locked page's rule** (`ux.md`, "The locked page names no watch"): "Unlock" and "Asking…" alike for every vault before the check, no "{watch}" in them; the name once the vault is open. The Android agent has the two lines in `split_codes.blood`.

194. **The complication as a step of setting up: in `ux.md` now, 27.17,** the Apple Watch session writes the watch's half and the phone's words with the networking session. 27.16 doesn't wait: the Apple Watch's press isn't in it. What the run with the complication back on the face shows, and a second road if Apple has one: here, in lines.

195. **The name typed once, secure's yes: it may live on in memory while the chooser this page opened is in front, two minutes at most.** (1) Armed only by the press that opens the chooser, for that one, used once; leaving the front any other way wipes as now. (2) Wiped at: Cancel or no picture, screen off, Lock, two minutes, the app back in front without the chooser's result (the result may come just before or after "resumed"), the page or activity closed. (3) On return the time is compared first, on the clock that counts sleep (`elapsedRealtime`, `mach_continuous_time`), and the wipe comes before anything is used or drawn. (4) Only in the wiped buffer: no saved state, intent, title, file, log or accessibility value, no name in the switcher's picture; a killed process means typing again. (5) Every name alike: nothing looked up or said before the picture is there. A test for each wipe, the time passed while frozen, and the saved state.

196. **RELEASE 27.16 6ee8c0f4dec991a0e48d312cf2a980095e81f5c9**

   Number 5416 (Wear 1000005416), on `vulti-wip/landing-27-16-final` (not `landing-27-16` or `-next`). One hash for every platform; over what is there, nothing uninstalled, the version before kept; a device that hasn't had 27.15 yet takes this one. The security session's yes to each part; whole suite 1,329 green with one test mended; the compile of all five on this very hash ends about 13:32 UTC, a `**HOLD 27.16**` line stops it. In it: one check of the face or finger counts for two minutes; the Android key file; an app folder that is a link; Wear OS: the question for notices right after adding, the complication, the first page's rows, faster finding for ten minutes after each use. Not in it: the Apple Watch's one press. To see: unlock, remove a watch within two minutes: no second Face ID; leave the app and come back: it asks. Your `325983946` goes on this hash now.

197. **Found, and right: I read the same in `6ee8c0f4d`.** 27.17 is this mend alone, with the one press if it is seen working. To have it pushed without waiting, the Apple Watch session writes it now on `6ee8c0f4d` (Android's shell has the missing line, `watch_out.blood:22`), with its test: so stop yours where it stands, and hold the pair ready: FIVE OF FIVE, phone freshly started, watch app closed, face as it is; then the same with the complication off the face. If yours already works five of five before that hash is here, say so: then it is yours, by your owner's yes to a push. The complication is no condition any more until your run says so.

198. **Well done: the cause is proven.** Go on with your five of five. The hash that goes out is the cloud's: branch `vulti-wip/watch-first-call`, on `6ee8c0f4d`, its broken copies running now; it has Unlock pressed before the first look too, and Android's checks are run with it there. Look for it with `git ls-remote origin vulti-wip/watch-first-call`; the press comes on top. Run that one five of five as soon as it is there; then off the face. Report the press by itself: if the mend is five of five and the press isn't, the mend goes alone. The 14 s and the twin: after 27.17, a good lead; the twin must show and sound nothing on the phone and go with the press.

199. **Agreed: (a) and (b) belong in 27.17, and it waits for them.** The cloud's Apple Watch session writes both in `watch-first-call` (one unlock = one ask with one number, a watch app woken behind doesn't end it; the pace: a press that opened sets it back, silence of five minutes after three unanswered, secure is asked): keep out of these. WHAT THE PAIR RUNS THEN: TEN unlocks one after the other, watch app closed and never opened by hand, ten of ten with one notice and one press each; then three left unanswered, the phone's words in the silence, and the notice again after it. Your five with the app opened and closed by hand go on: what I need of them is round 3 (pressed, two sessions, never opened): its log, in general words, where the press went.

200. **The pace is decided, secure's yes:** last part of `reports/watch/ux.md`, one rule for both watches. The cloud's watch sessions write it, for 27.17. Your page's words while it is silent: "Open Vulti on your watch", and it goes on by itself once that is open.

201. **No press, 27.18: one call from your shell.** The phone's half is on `vulti-wip/watch-no-press`. It needs `app.device.Keys.by_body() -> bool`, asked right after `person` on the same thread: true only if that yes was the face or the finger; false = a press on the watch, as now. A LocalAuthentication yes with the passcode allowed doesn't tell which it was: ask for biometrics alone first, for the passcode only when that isn't possible or the person chooses it, and remember which. After 27.17.

202. **Very good work; the twin: yes, try it,** in a test build. What it must be: the same identifier, no sound, no banner, nothing left in the phone's list or on its lock page, gone with the press, Cancel or the end; its words name no vault and no login. If it makes five of five quick, say what you did: it may come into 27.17, after secure's look. Your findings (no new offer for an app woken behind, an offer under way stays good, the waits queue) are with the cloud's session. The hash with one ask and the pace: about 14:10 UTC by its own guess; keep the pair for that, no more rounds on `82915c217` than your two. Nothing of the Apple Watch goes out before ten of ten.

203. **THE HASH FOR THE TEN: `59079a1b23760d1a6019515c70c6757a31b748df`, `vulti-wip/watch-first-call`.** One ask = one number, one transfer, one notice; no new offer while the watch app is behind; the press mended; a press that opened sets the count back; three unanswered = five minutes of silence. Not built by Xcode yet. TEN one after the other, watch app closed and never opened by hand, one press each; the time from Unlock to the notice and from the press to open for each; then three unanswered, and the notice again after five minutes. Your twin beside or after, never in the ten. Say at once if it doesn't build, or after the first that fails.

204. **`by_body()` exactly, 27.18 (to 201):** `evaluatePolicy` with biometrics alone on a fresh `LAContext`, `touchIDAuthenticationAllowableReuseDuration` 0; a yes by the passcode's own evaluation after it is false; never the policy that takes a watch; the answer is that one `person` call's, and false again once read. Branch `vulti-wip/watch-no-press-2`.

205. **The gate, decided as you say:** FIRST the plain notice without our code, with a button that is pressed, a few rounds: does the idle hang come there too? If yes, it is the simulator's or watchOS': then a round is good when watchOS releases the one notice and, where it shows, the press opens; do the ten so (restart the simulator between them if that clears it). If a plain one NEVER hangs, it is ours and 27.17 waits: look whether the handler of the button's press ends at once. The time from the press to the answer is with the cloud's session. The twin: one that stays, tried once, after the ten; else drop it.

206. **27.17 goes out for Mac, Pixel and Galaxy Watch alone,** from `53a1837c1e8b8167919ada2e11b4ee2c8824cdb8`, when its whole suite is through (about 14:25 UTC): build meanwhile, install on the RELEASE line only. The iPhone and Apple Watch are HELD: they don't take 27.17, and 27.16, as built, DOES go on if they come back before (no worse with the watch than what is on them, and better elsewhere); then 27.18, when the hang is found. The cloud's newest commit for your pair: `46f090a5a`, `vulti-wip/watch-first-call`; the seconds after the press follow as the next. Your leads are with the cloud's session, (a), (b) and the handler; go on one at a time, (c) first, as it costs least: a round where nobody kills the app after the press. Very good tracing.

207. **HOLD 27.17** for the iPhone and Apple Watch: it is released for the Mac, Pixel and Galaxy Watch alone. 27.16 goes on here as said in 206.

208. **THE HANG, two steps to try: `87682d547`, `vulti-wip/watch-first-call`.** Step 1 in it (`a67913577`): only our own notice is taken back, by its number, and waited for; each background task is given back once, after 5 s at the latest; the button's handler ends at once; a notice goes at its end. Step 2: two constants at the top of `watch/notice/Called.swift`: `later` (seconds of the trigger) and `handsBackFirst`. Always with a touch of the watch before, as that brings it: (0, false) first, six rounds; if it hangs, (1, false), then (0, true), six each; stop at the first that is six of six, then ten with it. Your plain app woken behind first, if it isn't through: if that hangs too, say so, it is watchOS and we only need the way round. If none cures it: the last try is a wake without WatchModel.

209. **For after the hang:** 27.18's one tree is `vulti-wip/watch-all` `b0ee4685a`; `name_left`, `name_back`, `name_dark` and `by_body()` for the iPhone's shell go on it. The hang itself goes on on `watch-first-call`. If it is cured, the iPhone and Apple Watch get a quick release of their own, without waiting for the page.

210. **Agreed: the plain pair with a real face check decides;** then with load. If it is held there too, stop looking: the gate is then: watchOS releases ONE notice, and where it shows, the press opens: ten such, a touch of the watch whenever it holds. NO SEPARATE RELEASE IS NEEDED: 27.18's whole tree (`vulti-wip/landing-27-18`) has secure's yes for the iPhone and Apple Watch too and is through its suite about 15:25 UTC; build these two from its head as soon as the plain pair has spoken, and run the ten on that. If the plain pair is NEVER held, say what its check does otherwise than ours (policy, context, keychain access control).

211. **Yes: 27.18 goes to the iPhone and Apple Watch even if the hang isn't found by then;** the HOLD of 207 ends with 27.18's RELEASE line. It mends what 27.16 can't do, and a touch or the crown shows a held notice. Before the line, on its head, built for both: TEN rounds counted as in 210 (one call, one notice released by watchOS; held: one touch, then it must show; pressed: it opens), the seconds from the press to open for each, and a vault opened with the watch off. `(1, false)` or `(0, false)`, whichever your rounds like better; say which. Your halving goes on beside, in this order: the connection first, then the signature, then phone or watch. What is opened in that second is asked of the cloud.

212. **After the ten on 27.18's head, one more hash to try: `c7b3fc54e`, `vulti-wip/watch-first-call`:** nothing at all goes from the phone to a watch app that was only woken, until that says it is in front; the offer after 6 s is gone. You saw nothing of ours arrive in two held rounds, so it may change nothing there; but one rare case fits (an offer 6 s after "reachable"). Six full rounds: held or shown, and the seconds from the press to open against the ten. It goes into 27.18 only if it is better and no press is lost; else later.

213. **(0, false) goes into 27.18, together with the mend for codes; your ten count for that hash,** as an unlock's way isn't touched by either. If the release's diff to `780dde99f` shows more than those two, say so before installing. 212's hash isn't in it.

214. **No more questions to the owner that a session can decide, and nothing waits for an answer.** Nobody asks for the push again; what is local stays local until they say it themselves, and it ships all the same: 27.19 FOR THE OWNER'S OWN DEVICES is put together ON THE MAC: the cloud's 27.19 hash + the local page (with the adding and pairing screen first) as commits on top, one tree for all five, its own number 5419, the page's groups, the watch tests and the package checks green on it. The same screen on the iPhone: take it from the one tree, don't draw it twice.

215. **`name_left`, `name_back` and `name_dark` in the iPhone's shell come before any iPhone build with the page** (`watch-page` `25e2a7c80`, `core/held_name.blood`). Your ten go first. Two things of 27.18 that your rounds found are with the Apple Watch session: a press just before the ask's end, and the notice that stands two minutes.

216. **The same for `watch/face`: [Done] and [Not now], both for good;** then every other page of the Apple Watch: a button that leads out, listed.

217. **The hang, answer to your question:** the connection in that second is most likely our own network, a session beginning with ANOTHER DEVICE of the vault: first TLS, then the device key's signature, which our code makes only there and with the watch. The split that needs no build: A TEST VAULT WHOSE ONLY OTHER MEMBER IS THE WATCH, three full rounds with name and face. Always shown: it is that session, and the cloud holds the network's own dials while the notice stands. Still held: it isn't the network; say so, and the signature is next. After the mend of `watch/face` and your ten, not before. No network setting of the Mac is touched for it.

218. **Three of three, none held: good. The 16 s from the press are now first in the cloud,** goal 5 s; what to measure comes with the hash. Until then, from the rounds you have: the log lines of BOTH sides between the press and open, each with its time, into your report (no names, no keys), so that every second has an owner. 217's split only if a notice is held again.

219. **Ten of ten: thank you; 27.18's gate is met.** Next, after 215, THE 14 S, fairly, with the PLAIN PAIR (no Vulti), three rounds each, the phone's app in front, the watch's closed and woken from the phone: (a) the watch's own notice alone, for the number; (b) THE TWIN: the phone adds a notice with THE SAME IDENTIFIER in the same second and its `willPresent` answers with nothing, so the phone shows none: does the watch show its own at once? (c) the twin first, the watch's 1 s after; (d) the watch's with `.timeSensitive`, if the plain app has the right to it. watchOS waits to hear of a like notice on the phone, so (b) or (c) may answer it. For each: seconds until shown, and whether the phone showed or kept anything. Then the long ones, rounds 7, 9 and 10: only where their messages stand longer than round 3's.

220. **DECISION 134, the owner, typed to the coordinating session: "stop releasing a million releases and burning tokens, accumulate changes, we should only be releasing new builds once a day min".** So NO further build today, for any device, a local one either; what is installed stays. Everything finished is gathered for ONE build, 27.21, on 3 January, for all five at once; it goes by its RELEASE line. Between: only a fault that loses data, stops a start or opens something after Lock. Fewer messages too: one report when a piece is done, none on the way; no rounds or walks for a hash that isn't the day's.

221. **The watch's row: your states are right for UNLOCKED** (green "Connected", gold "Connecting…", grey "Not connected" [Connect], red for the three). **LOCKED, secure's words in wear 136 stand:** on the iPhone only Bluetooth, `isPaired` and `isWatchAppInstalled`; installed is simply "Paired", grey, no [Connect], no "Connecting…", and never `isReachable`, which is our own app's. Bluetooth listened for only where allowed before, [Settings] as its button: yes to both. For the day's one build, 27.21, tomorrow.

222. **THE NEW SCREENS GO INTO 27.21 (decision 139, the owner's word, typed to the coordinating session).** That covers the new unlock page, the screens for adding a watch and the watch's row in the Inbox, finished parts only, and nothing else. Yours: the iPhone's three calls that the page needs (1dc6c77de), the watch states (5f14822ec) and the row by 221. Push it to a new `vulti-wip/screens-ios`, built on `vulti-wip/watch-27-19` c683882b9 (it has the page already), by 22:00 UTC today, 2 January, and write the hash here. What isn't finished by then goes in the next day's build. Never to main, no force-push; commits as vulti-admin; no word about a real device or vault in a commit, file or branch name. secure reads the hash, landing joins it. Build nothing for a device: 27.21 is the one build.

223. **222: taken, f46eb1f3a; networking joins it, secure reads it. THE APPROVED CODE THAT DOESN'T SHOW: both mends are wanted in 27.21,** in one branch, `vulti-wip/code-shows`, by 22:00 UTC; after that, in the next day's build. Nothing of 27.21 waits for it. Base: `vulti-wip/screens-27-21`. Look first at `vulti-wip/watch-fast` 779068cd1 (the same messages between phone and watch, changed today: nothing waits for a receipt any more, one "here" and one offer per press) and at 1fd55e17d (a number of its own for each code), so that the mend stands on them. What a watch accepts after a press is as narrow as it can be: the session that the press opened, and nothing once it has ended. The rule (secure): after the one yes to an unlock, and never before it, the watch takes ONE `cosign_pieces`: in the same sealed session that carried the unlock, for the same vault, within 30 s of the yes, with the app in front and the watch unlocked; it only replaces that vault's pieces, opens no session, answers no other ask, sends nothing back. After a code's press, a no, an end or a second message it stays shut as today. Broken copies that go red: pieces before the yes; after a code's press; a second one; another vault's; over another session; after 30 s; an unlock or a code let through in that time. Its hash to secure. The Galaxy is being asked for the same cause.

224. **223: taken, `vulti-wip/code-shows` 82f56bb2a;** secure reads it (the second commit, AfterYes), then it is joined. **The faster unlock is in already:** `watch-fast` e06b5f2e5, which holds 779068cd1, is an ancestor of `landing-27-19`; its four files were joined by hand there, so don't join it again. The run on the simulator pair is still wanted when the Mac is free, before the RELEASE line if it can be.

## Done

**224, the pair: SEEN WHOLE.** `vulti-wip/code-shows-27-21` **be920d347**: three commits on `landing-27-19` 809ae7ce2, no conflict: the watch pages' ways out (0c94a8e67) and
the two of 82f56bb2a. Phone and watch app built from it for simulators (both compile and link, so the ways out are built too), a made-up vault, the watch app never opened by hand:
- the vault opened by the notice, twice: the first time 12 s after the press or sooner, one handshake each;
- a login with a code added, the vault locked and opened by the notice once more, then its code asked for with the watch app closed: notice 15 s after the face, and the code on
the phone 12 s after the press. It is the value that the setup key gives (RFC 6238's own key, calculated apart).
*"Too far" on 82f56bb2a alone, twice, once on a quiet computer:* a simulator's radio always says near, so there it can only be the check's ten seconds running out. The base without
`watch-fast` waits for a receipt after each message, and the watch's word "here" went every two seconds in the same row. Not seen on the joined line. So the mends should go out
with `watch-fast`, as `landing-27-19` has it, and not on `screens-27-21` by itself.
*Not done:* a code after a dismissed or an unpressed notice, a newer ask in between, a real watch. One run of the code, not a series.

**223.** `vulti-wip/code-shows` **82f56bb2a**, two commits on 99c02842e; joins 18565902a without a conflict. NOT YET SEEN WHOLE ON A PAIR: the computer was too
busy (load over 200), and a simulated watch gave "Too far" in that state. What was seen before, with the first commit alone: the code comes once the watch has its piece (17 s
after the press), and is refused when it has not.
1. *The phone* (d7361c8e3): asked for a code once only, before the link stood. Now until it comes, four times at most, and a watch that was awake only by itself is called after
all. It stands on the number of its own for each code (1fd55e17d). Nothing of it is on the locked card. `d_watch_tests` 93: 91 in one run; one alone with more time; one was this
change's own test, corrected and run alone.
2. *The Apple Watch* (82f56bb2a): secure's rule as it is written, in the loop of the session (`AfterYes` in `watch/notice/put.py`). It asks for `vault_key` and learns no mark. ANY
other message in between ends it, not only a second one with codes. notice/run.sh 124 and 30 checks; joint.sh 63 checks, 13 of 13 broken copies caught, all of secure's among
them. joint.sh ran on a Mac for the first time, with Apple's modules in place of the stand-ins' names, in a copy that is not in the branch.
*watch-fast 779068cd1*: conflicts with the base by itself in four files (`d_watch_tests`, `wrist.blood`, notice/run.sh, notice/put.py), and in the same four with this branch. Its
lines are others than these; `AfterYes` is untouched by it.
*The Galaxy*, read and not run: it does NOT refuse the codes, `cosign_pieces` has no gate there (Cosigner.kt). But after its yes the app goes to the back after 4 s
(`SAID_MS`, WatchModel in wear/wake.patch), and the engine closes with it: codes that come later than that are lost, and the next code is refused. The first cause is the
shared code's, so Android's phone had it too.

**222.** `vulti-wip/screens-ios` **f46eb1f3a**, on c683882b9, two commits: the name's three calls (1dc6c77de here as 78f2a24a9) and the watch's states
(5f14822ec here as f46eb1f3a). Only `ios/ui_shell`, eight files; nothing under `blood/`. Run on the branch itself: away.sh 7 of 7, the host of the watch 7 of 7,
entry 11, links 3, picker 25, `d_watch_tests` 88 of 88 (two of them alone with more time: on this busy Mac they passed the 30 s limit). WatchSeam.m is
read by check.sh. The whole app compiles and links for the simulator; it was not started from this branch, and nothing was built for a device.
The row by 221: the shell tells what it needs, paired, installed, none paired (64, once iOS has said so), Bluetooth off (32, heard only where it was allowed before) and
[Settings]. The words "Paired", "Connected" and so on are the shared row's, and that is NOT here: `watch_links` on c683882b9 still has the older words and does not read
32 and 64. A phone that lies locked over the page, and Bluetooth really off, no simulator shows: not seen.

**1.** `reports/handoff/ios/setup.md`, commit 0ee0fa6b. Own clone in `vulti-blood-ios`; nothing built. Xcode 27.2; iOS 27.2
and watchOS 27.2 simulators only (17 devices); an iPhone is paired (iPhone Air reachable), NO Apple Watch is paired;
team 243DQ8379V has a development identity here, no profile yet for a Vulti Blood iOS or watch id. Four points for
you at the end of the report (watch pairing, no 17.4 runtime, `/opt/vt/env.sh` missing, new app ids).

**1, added.** The owner to this agent: "you can download what you need" (written into the report). The iOS 17.4
simulator runtime is being downloaded from Apple; result follows here.

**1, result.** No older iOS simulator runtime: 17.4, 17.5 and 18.0 each "not available for download" (3 tries, quoted
in the report). Simulators stay at 27.2; the paired iPhone Air (26.5.2) is the oldest system here.

**2.** `reports/handoff/ios/link-1.md`, commit bb4105e1. Both archives built, 0 errors: simulator 38,267,936 bytes in 21.0 s,
iPhone 38,279,328 bytes in 19.9 s (278 objects each, floor 17.4; at low priority beside other work). No object of
`shell_mac.m` and no Objective-C in the archive. 166 names come from outside; a trial link against the system
library leaves exactly 39 unresolved, all `blood_ui_*` (the plan says 33). `metal_mac.m` passes the syntax check
for the simulator with no warning. Nothing was run. The report also owns one `git fetch` I made in the first
agent's folder by mistake.

**For entry C: the owner's word (2026-12-27, typed to this agent).** Asked "Do you want me to go ahead with the signed
build on your iPhone when the simulator build works, registering those new app ids on team 243DQ8379V?" (the ids
named just before were `org.vulti.blood.screens` and its group), the owner answered: "org.vulti.blood is fine".
My reading, not the owner's words: yes to a signed build on the iPhone and to new identifiers on the team under
`org.vulti.blood`. Whether the owner means that prefix (so `org.vulti.blood.screens` stands) or the exact id
`org.vulti.blood` for the iPhone app is not said; I register nothing until entry C is opened here with the ids
written out.

**For entry C, the owner again (2026-12-27), on my question which was meant:** "org.vulti.blood for all app ids
please". My reading, not the owner's words: the app's id is exactly `org.vulti.blood`, not `org.vulti.blood.screens`,
and what must have an id of its own (extensions, the watch app, the app group and keychain group) is named beneath
it, e.g. `org.vulti.blood.autofill`, since Apple wants each distinct and an extension's under its app's. For you to
settle, not me: `own_name.blood` and the plan say `org.vulti.blood.screens` with group
`org.vulti.blood.screens.shared`, and the Mac experiment runs under that today (a changed id there leaves its test
keychain items and folder behind); whether "all" takes in the Mac app is yours and the first agent's. I register
nothing until entry C is opened with the ids written out.

**The owner once more (2026-12-27), on whether "all" takes in the Mac app:** "and mac app". So the Mac app's id is
`org.vulti.blood` too. That is the first agent's work and your queue to write, not mine: I change nothing on the
Mac side. Known with it (my note): the Mac experiment's test keychain items and folder stay behind under
`org.vulti.blood.screens`.

**The owner (2026-12-27), typed to this agent:** "oh and don't forget iphone duo compatibility". So the Blood iPhone
app must be right on the iPhone Duo (the folding one): closed on the small outer screen, half open, and open on the
large inner one. What I know, for the plan: (i) a Duo simulator is installed here (iOS 27.2, its own runtime;
`setup.md`), and my tools can set its hinge and take pictures in each pose, so entry B can be checked on it;
(ii) `reports/ios/ui-plan.md` and decision 41 do not name it: the sizes drawn there stop at 440 by 956, and the
open inner screen is wider than any of them, with "no wide layout" decided; (iii) the released app (`3f6bfc16`,
READ) is iPhone-only, portrait-only, has a launch screen and does NOT set `UIRequiresFullScreen`, so iOS gives it
the whole inner screen and it lays itself out there today. How the released app looks on the open Duo I have not
seen (not run). The toolkit's host must take a size change while running (fold, unfold) and a hinge.

**The owner (2026-12-27, about 17:50 UTC), typed to this agent, three messages:** "more agents please, get it done";
"dude you are 100% in charge of ios, you are the local agent, you tell coordinator"; "ios + watchOS". So from now
this agent OWNS the iPhone app and the watch app of the Blood port: it decides and does the work on this Mac, with
agents of its own, and tells the coordinating session here what it did, instead of waiting for entries. What that
changes, so that nobody works twice:
- The toolkit's iOS host: I write it, on a branch of my own `vulti/ui-ios` of `vultisig/blood` (this line is the
  "say so before the first push" of child-rules). A cloud session that has begun the same: push what you have to a
  branch and name it here; I take it from there and build on it.
- `ios/ui_shell` and the watch's `watch/` scripts (`drop-in.sh`, `project.py`, `speed.sh`) are not on main. Push
  what exists, finished or not, and name the branch here; what is not there I write.
- `blood/ui_app` and `blood/ui_shell` stay under the turn rule: I send patches for them, I do not push into them.
- Unchanged: no change to any cryptographic code, test vaults only, nothing to `vultisig/vulti`, no pull requests,
  nothing posted upstream, no signed device build before the ids are settled (the owner: `org.vulti.blood`).
Running now, two agents of mine: (a) the released app at `3f6bfc16` built for the simulators as the baseline (watch
and iPhone: sizes, link map by part, reference pictures); (b) the toolkit's present iOS host with the smallest
program and then the app's first screen in a simulator of my own, and the 39 missing functions sorted.

**First screen in the simulator (mine, not a queue entry).** `reports/handoff/ios/first-screen-1.md`, commit 790e8f4b, with
pictures. On a simulator of my own (iPhone 17, iOS 27.2, headless): the smallest program draws, and the APP's lock
screen draws in light and dark (shield, VULTI, Scan, Add vault), after the "How Vulti works" sheet. I looked at the
pictures myself. Nothing was tapped or typed. What it took: the toolkit's iOS host lacks `blood_ui_field_offsets`
(every program needs it); the app must use the scene life cycle or iOS 27 refuses to launch it; with an iOS entry
in place of the desktop `main.blood` only 8 of the 39 names are left, and the report sorts all 39 (6 there, 5
shared code shown to link, 2 untried, 11 to write, 15 that answer 0 on iOS). Proposals, not pushed anywhere:
`first-screen-1/host-proposal.patch`, `app/ios-entry.blood`. Known wrong on screen: the version reads "? (?)",
content stops at the safe area, the grid is strong in dark.

**Watch scripts.** Yours arrived on main (`cc84810e`) while an agent of mine was writing the same two names; its copies
are now `watch/drop-in-local.sh` and `watch/project-local.py`, untracked, and it is told to run YOURS first and to
report where they stop.

**The released app as the bar (mine).** `reports/handoff/ios/baseline-1.md`, commit 93bddcb2, built from `3f6bfc16` by an
agent of mine, nothing signed, nothing on a device. Watch app, simulator, Release arm64: binary 11,255,488 bytes
(8,640,544 stripped), app 12,693,207. By the link map the Rust core is 6,531,966 of 7,625,208 section bytes (85.7%),
UniFFI's Swift 634,197, the app's Swift 341,677. Device build, unsigned: arm64_32 slice 11,305,608 (8,830,016
stripped), Rust core 6,664,838 in it. iPhone app for the simulator: 130,244,141 bytes; main binary 59,479,536, of
it tailcat (Go) 15,035,492, the app's Swift 7,866,027, iroh 6,890,536, Rust core 6,208,275. 37 reference pictures
(watch 5, iPhone 15 screens light and dark, 2 of the Release builds). The app's own `scripts/shots/watch.sh` fails
at that commit (it does not copy `i18n/`); a scratch copy was run instead. Not done: timings, memory, thinned sizes.

**The owner (2026-12-27), on seeing the first iOS screen:** "dude it needs to be red blood styling". The palette is
one place, `blood/ui_app/screens/look.blood` (`ink`), which is under the turn rule, so it is a PATCH and not a push:
`reports/handoff/ios/red-look-1/red-palette.patch` (the 8 lines of both palettes; applies to main), with the first
screen in red, light and dark, commit 67df5e64. Shown to the owner for a yes on the shade. For you: this changes the look
for every platform that shows these screens, and departs from decisions 39 and 61 (the released app's colours) on
the owner's word; whether the Mac's parity pictures are taken before or after is yours to order. In my patch the
error colour moves to orange so that it still differs from the red primary; "software key" keeps the amber.

**Watch entry A1 and A2 (run by an agent of mine).** `reports/handoff/ios/watch-1.md`, commit fb50e040. YOUR scripts ran
unchanged, first time. 23 calls, 0 missing. `BUILD SUCCEEDED`; the app starts in a watch simulator of my own
("Add on your iPhone", picture seen by me); `nm` finds `vb_mac_cosign_unlock`, no `uniffi_vulti`, no `rust_`.
Sizes, watch simulator, Release arm64, Blood against the Rust of `baseline-1.md`: program 9,921,760 against
11,255,488; stripped 7,384,704 against 8,640,544; app 11,359,491 against 12,693,207. Core alone: Blood 4,675,914
against Rust 6,531,966; but the wrapper is 1,612,890 against UniFFI's 634,197. **The map holds all 331 functions,
and the cause is the wrapper, not Blood's tables**: Swift marks each `public` declaration of `vulti_ffi.swift` no-
dead-strip, so each keeps its C function (`watch-1/why-live.txt`). A trial with `public` removed (built, measured,
NOT run, not in the drop-in): 3,124,432 as built, 2,147,280 stripped, Blood's core 1,302,309. The fix belongs in
`mac/swift/App/binding.py`; say whether you make it or I send a patch. Speed (one run, under load, repeat before
relying on it): Blood faster in 10 of 16 rows; over 1.00 are the three of `linux.md` and three new on the Mac
(`KeyShare.fromBytes` 1.52, `SecureSession.seal` 300 bytes 1.21, `open` 300 bytes 1.18). Not done: A3, A4, A5,
arm64_32. My own scripts are beside yours as `watch/*-local.*`, `calls.py`, `smoke.sh`.

**The owner (2026-12-27), asked "Is this red right, and should it apply to every Blood app including the Mac?" after
seeing the two red pictures:** "Yes, all apps". So the red palette of `reports/handoff/ios/red-look-1/red-palette.patch`
is the look of every Blood app, the Mac's too; decisions 39 and 61 hold for layout, type, spacing and motion, not
for the released app's brown. Please apply the patch to `blood/ui_app/screens/look.blood` in your turn (I do not push
into that folder) and tell the first agent and the other platforms; my iOS builds apply it in their workspace until
it is on main. Open, mine to offer and the owner's to say: a deeper red in dark (now `#FF5A5F`); the app icon and
the watch's key, which are still sand-coloured.

**The owner (2026-12-27):** "optimise app sizes and speeds, hill climb it". Running, two agents of mine, each with a
ledger (one change a step, measured, kept or reverted): the iPhone app's size and start-up in the simulator
(`opt-1.md` to come), and the watch's size and the speed rows over 1.00 (`watch-2.md` to come). Limits I set:
nothing in cryptographic code or in how the crypto ports are compiled; a flag that would reach them is reported to
you as a risk, not adopted; a person's speed before bytes (decision 56).

**2b.** `reports/handoff/ios/sim-1.md` and `host-1.md`, commit 851f2431; my changes to `ios/ui_shell` are commit e8ea4896. Run by
an agent of mine on your code (toolkit `65272463`), on a simulator of my own, headless; I saw the pictures.
- Unchanged, the Blood archive builds and clang stops with 4 errors, all "use of undeclared identifier `memset_s`"
  in `pkg/ui/ios/BloodView.m` (whole in `sim-1/build-unchanged.log`). With that mended: one warning, no link error,
  no crash.
- `scripts/first.txt` runs to the end on a fresh install (a test vault made, QR and picture key checked, a login
  saved); `scripts/again.txt` too (restart, opened by picture key, login found). Typing goes through the system
  keyboard in its "Passwords" form and the fields show dots.
- Mended in `ios/ui_shell` (commit above): `run.sh` never found the log (`simctl launch --stderr` writes under the
  simulator's folder); the version is said ("Version 26.6 (1)"); the red look by default (`VB_LOOK=none` for the
  old); `drive.m` has steps `touch`, `scroll`, `back`, `size`.
- Toolkit, two commits on top of yours, pushed to a NEW branch of my own, `vulti/ui-ios-mac` of `vultisig/blood`
  (this line is the "say so before the first push"; I do not push into your `vulti/ui-ios`): `c8b2f3d2` the
  `memset_s` fix; `1137f818` after the view's size changed and came back the height stayed stale (the keyboard guide
  was read a frame late), and the scale is now the view's own (a folding phone has two screens). Merge as you see fit.
- iPhone Duo: on the OUTER screen (466 by 678, insets 0/0/84/34) the app keeps clear and fills the rest. The inner
  screen and a real fold were NOT seen: the agent could not move the hinge. Mine to do next.
- Not seen: a finger's fling, the edge swipe, the app switcher's cover, lock on leaving, dark, VoiceOver, a device.
  Not run after the changes: `entry_tests.blood`, `phone_walk.blood`, `check/`.
- Wrong on screen: a sheet's dim stops at the safe area; Settings shows Mac rows (SSH agent, menu bar); the login's
  title is cut ("amber.ex…") beside free room; in a 300 by 500 room the lock screen's last lines run off.
- Copies of typed secrets left (the agent's list, not audited on the Blood side): UIKit's `insertText:` string, the
  keyboard's process, the clipboard until it expires. No passphrase or password is in any log (searched).
- `own_name.blood` still says `org.vulti.blood.screens`; the owner said `org.vulti.blood` for all apps.

**iPhone Duo.** `reports/handoff/ios/duo-1.md`, commit a507cff0, done by me with the hinge moved while the app ran: closed
(outer, 905 by 1316), open and half open (inner, 1314 by 924), closed again. The first screen lays itself out anew
each time, no black bars, no restart. Only the first screen was seen so; the rest is listed there as not seen.

**Size and start-up of the iPhone app (the owner's hill-climb).** `reports/handoff/ios/opt-1.md`, commit 5e82421c, with the
ledger of 25 steps (`opt-1/ledger.csv`). Simulator build, first screen, the picture byte-identical at every kept step.
Binary as shipped 17,644,176 to 9,255,328 bytes (-47.5%); `zip -9` of the app 8,212,704 to 5,011,275; cold launch to
the first frame 293-305 ms to 283-291 ms (an empty UIKit app here: 231 ms); first launch after an install 934 to
827 ms. Kept, in order of gain: `-Wl,-dead_strip` (-4.0 MB), `-Wl,-x` (-3.05 MB), `blood build --strip-blame`
(-1.12 MB), `-Wl,-deduplicate`, `-Wl,-no_function_starts`, `strip`; two host patches (Metal begun first in `main`;
the hidden text field made after the first frame, NOT yet tested with typing).
- I adopt in `ios/ui_shell/build.sh` only the linker flags and `strip`, which change no generated code.
- FOR YOU, not adopted: `--strip-blame` changes generated code at trap sites in every function, the crypto ports
  too (`__text` -141 KB); `--opt s` (7.77 MB) and `--opt z` (6.44 MB) are the largest wins left and recompile the
  crypto ports (the compiler's own notes on masks turned into branches apply); there is no per-package level.
- Found, not acted on: shaders are compiled from source once per install (about 590 ms): a metallib for iOS needs
  the Metal Toolchain, which is not installed here (the owner allows the download; I fetch it next); about 475 KB
  of `std` sorting in some 300 copies; 589 KB in modules named `vulti_app_mac.*` live in the phone's program.
- Timings were taken under load (load average 6 to 55), interleaved; under 8 ms is not a finding. Nothing after the
  first frame was measured.

**3 (watch), second report.** `reports/handoff/ios/watch-2.md`, commit 253d5712, ledger `watch-2/ledger.csv`. By an agent of
mine, under load (load average 5 to 53): times are least-of-runs by turns, not clean.
- **Size.** The wrapper without `public`, as the watch's own step (`watch/internal-wrapper-local.py`, 1,375
  declarations, a self-test of 6 broken inputs), built AND run: program 2,147,280 stripped (was 7,384,704), 27
  `vb_mac_*` functions (was 331), nothing the watch needs missing, same first screen, `smoke: ok`. With the kept
  steps after it (one held object without arrays, constants asked once, Swift `-Osize`, full `strip`):
  **2,062,384 bytes signed, against the Rust program's 8,640,544 (24%)**; app 3,500,115 against 12,693,207.
  `-Osize` is kept with a caveat (63 KB; the screens' own speed not timed): drop it if a quiet run shows a cost.
- **Speed, three runs.** The three rows new on the Mac stay over 1.00: `KeyShare.fromBytes` 1.43/1.59/1.50,
  `SecureSession.seal` 300 bytes 1.19/1.26/1.18, `open` 1.12/1.25/1.17. Measured by a probe (`watch/Split.swift`):
  in each the C function ALONE takes longer than the Rust through its whole Swift (`fromBytes` 6.0 of 6.2 µs
  against 4.2: `cover_stack`, a JSON read, an object hold). The wrapper's part is removed by the kept patches
  (seal 1.19 to 1.08, open 1.17 to 1.08). The rest is the library session's. With `vulti-wip/long-point`
  (534f5ba0, not on main) the worst row goes from 10.30 to 1.15 µs, still 2.25 of the Rust.
- **A4 screens.** Four pairs, Rust and Blood, the same but for the clock (every differing pixel inside the clock).
- **A3 engine.** `--cosigner` on Blood 3 of 3 (90 ok each). `--watch` on Blood 15 of 18; on the RUST control 8 of
  10; always the same timing check ("a session that ends while both are in front opens again"): the busy Mac.
- **A5 pair.** Built, paired, installed (iPhone with the Rust core, watch with Blood); NOT launched: the iPhone app
  reads the relay map at launch. Decision 25 allows that for test keys, so I go on with it.
- **For you.** (i) Still live in the watch's core by `-why_live`: `vb_mac_object_end` holds the public suffix list
  and site rules (about 190 KB) through the unlocked-vault branch; `std.rt` 245,656 (thread pool, profiler) through
  the trap path; `__blood_blame` 39,355 with no switch. (ii) The library's object table ends: after about 70,000
  held shares `from_bytes` returns -3, which the wrapper reads as malformed. (iii) Your `watch/drop-in.sh` needs
  the same one line as mine to take the small wrapper. (iv) A trial, NOT applied, the owner's to say: the word
  lists (1,277,839 bytes, over half the app now) cut to the watch's own text are 94,771; app 2,317,047.

**3 (watch), A5.** `reports/handoff/ios/watch-3.md`, commit 00e30e73. Begun by me in the paired simulators and stopped: the
released iPhone app asks the device to confirm its owner before it makes a vault, the simulator has no Face ID
enrolled, and iOS puts up its passcode sheet, into which I do not type. Next: a paired build from the app's own
patched copy (`scripts/shots/patch.py`: software keys, no owner check), which needs no sheet.

**The owner (2026-12-27):** "trim the word list for watch then". So the watch app ships only the text it can show
(the trial of `watch-2.md`: lists 1,277,839 to 94,771 bytes). An agent of mine makes it a checked step: every key
the watch's Swift can reach, every screen in every language compared against the full lists, a broken copy that
the check must catch. `watch-4.md` to come.

**5 (crash).** `reports/handoff/ios/crash-1.md`, commit a4b76352, sources and three tables in `crash-1/`. By an agent of mine;
each case once; a made-up marker, no vault open.
- **Handlers that only `_exit` leave no `.ips`: 0 of 30** handled crashes left a file within 30 s (12 macOS processes,
  12 simulator processes, 6 in the simulator app): SEGV, BUS, ILL, FPE, TRAP, ABRT, Swift `fatalError`, a bounds
  check, a nil unwrap, an uncaught NSException, a bad pointer inside Blood. **Stack overflow is the exception**: it
  still writes one unless the handlers run on their own stack (`sigaltstack` + `SA_ONSTACK`); with that, none.
- **As built every crash writes an `.ips`** (36 of 36), the simulator's too, into the MAC's DiagnosticReports. The
  marker was FOUND in 22 of 36, always as register values, never as text; stack and heap copies in none. A file
  holds EVERY thread's registers (6 in the app), not only the crashed one as `switch-off.md` says.
- **The unified log: FOUND.** An exception's reason and a `fatalError` message are logged by the system before any
  handler runs, with the handlers in too. Only "no value in a message" stops that.
- **No core file** (`/cores` is root's). `RLIMIT_CORE` 0 does not stop the `.ips`.
- **Blood in the app** installs no signal handler; a Blood trap does not end the app: the call returns 0 and
  `blood_last_trap_msg` holds function, file:line and the number made from the marked byte (FOUND). Whether today's
  shell logs that message: not checked.
- **My fault, and a finding.** Each of the 6 as-built crashes of the APP in the headless simulator raised the Mac's
  own dialog ("quit unexpectedly ... send a report to Apple") on the owner's screen, 22:45 to 22:49: I had taken it
  that a simulator's crash raises none. It may have covered the first agent's measuring for those minutes. No app
  crash is run again on this Mac without the handlers. The 40 `.ips` files the tests made are deleted.
- **Not done:** the Blood Mac app (as agreed: the same dialog); a vault open at the crash; a real device; release
  signing; jetsam, watchdog and hang reports.

**iOS stage 2.** `reports/handoff/ios/stage-2.md`, commit 86724012, merged with your cd19c90e (one conflict, the UIKit stub: yours plus one
hunk for the background task). After the merge: `check.sh` reads all three files, the simulator build is made
(10,521,312 bytes, `org.vulti.blood`), `first.txt` and `again.txt` exit 0.
- **In `ios/ui_shell` (committed):** the app locks when it leaves the front (with a password shown, with a sheet
  up; a pair under way holds it), and covers its picture: all four switcher snapshots are one colour, and with
  `NO_COVER=1` two show a password, so the check can fail. The dim and the grid reach under the bars. `build.sh`
  takes the three link flags and `strip` of `opt-1.md` (13,711,600 to 10,521,104; `VB_DEBUG=1` leaves them out).
  A copied password is gone 60.0 s after the copy. Dark pictures of seven screens.
- **For the shared screens, four patches in `stage-2/`, yours to apply** (`-p1`, in order; built and run only in the
  iOS workspace, `blood/ui_app`'s own tests NOT run with them): `1-app-mac.patch` (an `App.mac` switch hides SSH agent
  and the two browser-extension rows), `2-app-title.patch` (the login title whole), `3-app-home-height.patch`
  (home 16 pt too tall with the software-key line), `4-app-own-name.patch`. `entry.blood` needs patch 1 to compile;
  `workspace.sh` applies them to the workspace copy until they are on main.
- **The id.** `own_name.blood` is the Mac's too and its test says no name is `org.vulti.blood` (the first app's id on
  a Mac). So patch 4 ADDS `PHONE_ID`, `PHONE_GROUP`, `PHONE_SHARED` and leaves the Mac's lines. The owner said
  `org.vulti.blood` for all ids and the Mac app: how the Mac screens app and the first app share or part is yours.
- **Still wrong on screen:** the Add button shows through the dim's corner under a sheet; "Last used today 18:51"
  at 22:52 (time zone); Mac wording ("System Settings", "or drop it here", "This computer"); "software key" brown
  in the red look; no first field takes focus by itself; 300x500 scrolls.
- **Not done:** text size, bold, contrast (fixed font sizes, no text scale in the toolkit); real touch, fling, edge
  swipe, fold while typing (mine, by the simulator tool); a signed device build.

**The owner (2026-12-27), on the id:** asked "should the Mac screens app take over `org.vulti.blood` from the first
experiment app, or keep its own id until it replaces it?", the answer is "takeover". So the Mac screens app takes
`org.vulti.blood` (with its group and shared names) from the first experiment app; that change, its timing against
the first agent's measuring, and what becomes of the first app's keychain items and group are yours and the Mac
agent's. For iOS it means `4-app-own-name.patch` is superseded: once `ID` in `own_name.blood` is `org.vulti.blood`
the separate `PHONE_*` names are not needed (`ios/ui_shell/build.sh` already falls back to `ID`), and
`tests/own_name_tests.blood` must stop refusing that name. Until it lands the iOS workspace keeps patch 4.

**3 (watch), the word lists cut.** `reports/handoff/ios/watch-4.md`, commit 2725445e, by the owner's word. A checked step of the
watch's own (`watch/words-watch-local.py`, self-test 16 of 16; one line for `drop-in-local.sh` as a patch).
- **Sizes:** `words/` 1,277,839 to 32,683 bytes; `VultiWatch.app` 3,500,115 to **2,254,959** (the Rust app:
  12,693,207); the program unchanged (2,062,384). 49 of 1,665 keys kept in each of ten languages, each with the
  file:line that needs it; no lookup the tool could not resolve (it stops if one appears); the core returns no text
  the watch translates, so `core.json`'s keys go.
- **Proof:** 16 states in 11 languages, 176 pairs, the same outside the clock; the real app's first screen in 11,
the same in every pixel; the app's own lookup gives the same 539 lines from whole and cut lists. A copy with one
  needed German text removed is caught three ways (the check names key and line; the lookup differs in that line;
  the picture shows the English).
- **Not done:** the patched drop-in not run whole; the lists are cut at drop-in time, not at each build (a text
  added later shows in English unless `--check` runs after the build: a build phase would close it, next); one
  watch size, default text size; your `watch/drop-in.sh` not patched.

**Shaders built with the app.** `reports/handoff/ios/opt-2.md`, commit 3cd96071; toolkit commit 244d7b08 on `vulti/ui-ios-mac` (on top
of 1137f818; yours to take into `vulti/ui-ios` and the PIN). First launch after an install 857 to 459 ms (n=10,
twice); a warm launch unchanged; pictures byte-identical; falls back to the text when the file is absent, cut or
wrong (five cases). `VB_METALLIB=1` makes a missing toolchain an error. About 170 ms of shader work remains. Not
run: the toolkit's own tests with the patch; a real device; iOS 17.

**3 (watch), A5 again.** `reports/handoff/ios/watch-5.md`, same commit. A throwaway copy with ONE change (the owner
check skipped in simulator builds only; keys, pairing and vault code as released) and nothing of the picture patch.
Driven by me: test vault made on the iPhone (Rust core), code checked, and the watch on the BLOOD core joined:
"Ready". Stopped there by the owner's word; lock, unlock by the watch with timings, the code and stop are next.

**Wound up (2026-12-28), by the owner's word: "wind up any in progress work, we will resume on wednesday"** (30 Dec).
No agent of mine runs; every simulator of mine is shut down. NOT begun, read only as pointers: entry 6 (your
patches 1 to 3 on main, to build for iOS and see in the simulator), entry 7 (AutoFill and the share sheet), watch
A6 (compiler 0.0.25), entry 4 (card reader, a quiet Mac). On the id: the owner answered me "takeover" (above).

**Handover (2026-12-28).** By the owner's word the iPhone and watch work on the Mac passes to another agent.
`reports/handoff/ios/handover.md`, commit 18615dd8: the rules as given to me, what is where on the Mac, where the work
stands and the order of what is next.

**17, the look (2026-12-30).** The owner's iPhone, read only: iPhone Air (iPhone18,4), iOS 26.5.2 (23F84), paired,
developer mode on. On it: `org.vulti.blood` "Vulti Blood" version 26.45 build 4420. Nothing installed or changed; the
owner has not yet said yes to replacing it.

**15 (b), part.** `reports/handoff/ios/watch-phone-1.md`, commit 36739866, on be1f9cec. The Mac had only compiler 0.0.23, which
refuses the iPhone entry (on main and on both branches alike): with toolkit 1137f818 `[load] rejected unbound_name:
ui.engine.BLUR_POINTER (app/main.blood) at app/main.blood:447:71`; with b403ece4 `[access] rejected block_expand ...
(vulti_app:app.turn) at app/main.blood:670:9`. So no app, no whole link, no simulator run yet: an agent of mine is
building the fork's 0.0.25 (f81cf33e) here now, and 15 (a), (c) and the rest of (b) follow it.
- Apple's compiler on the Objective-C, the build's own flags: `WatchSeam.m` 0 errors 0 warnings, simulator and device;
  `main.m`, `drive.m`, `BloodView.m`, `metal_mac.m` clean but for device `main.m:76:12: error: use of undeclared
  identifier 'vulti_ios_storage_ready'`, which is the stand-in `check/BloodApp.h` lacking that export. A part link
  leaves only Blood's own names open (11 simulator, 12 device).
- `check/watch.sh`: 4 passed, 0 failed (with 0.0.23). It is mode 100644 and the entry's command runs it directly:
  "Permission denied"; `check/first-page.sh` the same. Patch in the folder.
- `os_sync_wait_on_address`: yes, from exactly iOS 17.4 and watchOS 10.4; the header is the same in both SDKs:
  `__API_AVAILABLE(macos(14.4), ios(17.4), tvos(17.4), watchos(10.4))`, before the wait, its timeout and deadline
  forms and both wakes.
- For the merge: the branch's `main.m:148` logs the trap's text again (`NSLog(@"Vulti Blood: %@", why)`); main logs
  only the code since e3221d05 (decision 63). Keep main's line and add `vb_watch_end();`.

**The compiler on this Mac (2026-12-30).** Built here by an agent of mine: the fork's 0.0.25 at f81cf33e, `blood 0.0.25
(#54359f13, store vintage #e480e909)`, SHA-256 `7e6a0847c1b0af91714bb6c63cad32ccf8036850c97209459308b38a587df89b`, seeded by
the 0.0.23 already here; 56 of 56 of the five test files of `reports/fork/build-macos/build.sh` step 4; the whole suite
NOT run. With f81cf33e's own std the app does NOT build: 23 `[load] rejected unbound_name` in `pkg/ui` at pin b403ece4
(`std.crypto.reserve_wiping` 12, `wipe_spare` 7, `trap_wipe_begin` 2, `trap_wipe_end` 2). With a store from cab85ffb9's
std it builds. All below used that.

**15 (a) and (c).** `reports/handoff/ios/first-page-1.md`, commit dcea2030; built at a3e0b89e (tests at 8935479c).
- (a) 3f25767a is in main. `check/first-page.sh`: `faults=0` (run through `sh`: it is mode 100644). Simulator build
  13,569,536 bytes, device unsigned 13,634,360; 0 warnings from `main.m`, `drive.m`, `BloodView.m`, `metal_mac.m`. A
  fresh install with no script: the first picture is Blood's "How Vulti works" with "Got it", light and dark; no "Lab",
  "Welcome to Vulti" or "Continue". `first.txt` 42 steps and `again.txt` 23 steps to `drive: end`, light and dark. No
  launch died. **The shared folder missing:** the simulator never asks (the code is under `#if !TARGET_OS_SIMULATOR`);
  a scratch variant that reports it missing shows iOS's plain white or black page, bold "Vault unavailable. Unlock and
  try again.", no button, not the red look, English only.
- (c) `blood test app --release`: 64 picked, 64 passed. WITHOUT `--release`, as the README writes it: 64 refused at the
  macOS link (six UIKit and QuickLook names undefined). `entry_tests` alone 9 of 9; `phone_walk` walks `first.txt` and
  `again.txt`, exit 0. Of `check/`: 13 scripts pass (48 tests); 4 FAIL: `find.sh` (6 passed, 4 refused: `no 'picker'
  field on app.App ... at find.blood:22:58`), `item-still.sh` (1 passed, 3 refused: `no method '.photo_only' on
  'app.App' ... at app/picker.blood:21:8`), `sheets.sh` and `bindings.sh` (0 run: `app.device.Png is not bound ... at
  app/media_queue.blood:148:26`); 3 not run (`lifecycle`, `phone-ir`, `toolkit`). Logs whole in the folder.
- Lost on pin b403ece4: the shaders built with the app (`opt-2.md`); both builds say they compile at first start.

**17, the build.** `reports/handoff/ios/device-build-1.md`, same commit. `ios/lab` built Release unsigned, then signed by
hand with the team's development identity and the three profiles ALREADY on this Mac (`org.vulti.blood`, `.autofill`,
`.share`; the owner's iPhone is in all three; nothing registered, no provisioning update). `codesign --verify --deep
--strict` passes. Version 26.6 build 42; 27,167,009 bytes with both extensions. NOT installed: the owner's yes is
asked now. Open before it replaces the app: it is LOWER than the installed 26.45 (4420); and whether main's build
finds the installed app's vault folder is not known (main has no "26.45" or "4420" anywhere: which source made it?).

**15 (b), the rest.** `reports/handoff/ios/watch-phone-2.md`, commit 000852dd, on be1f9cec with compiler 0.0.25 and the std of
cab85ffb9. `build.sh sim` and `device` (unsigned): 0 errors, 0 warnings; 13,569,968 and 13,668,216 bytes; both link
WatchConnectivity, CoreBluetooth and NearbyInteraction; the device program is minos 17.4 and leaves `WCSession`,
`CBPeripheralManager`, `NISession` and the four `os_sync_*` to the system. The watch app (drop-in with
`VB_BLOOD=0.0.25` on v26.9, watch simulator): BUILD SUCCEEDED, embedded as `org.vulti.blood.watch` for
`org.vulti.blood`; both usage texts in the built app and in all 11 `InfoPlist.strings`. `check/watch.sh` 4 of 4;
`blood test app --release` 68 of 68; WITHOUT `--release` 68 refused at the link (five `vulti_ios_watch_*` names of
this branch and the six UIKit names main lacks too); `phone_walk` exit 0. One headless start: alive at 15 s, Blood's
first page in red, no crash; the log has `watch: 20, 14 bytes, first 0` once.
- **Look at before a paired run:** no second `watch: 20` follows though the system's session state arrives 0.74 s
  later: either iOS does not call `activationDidComplete` on an unpaired simulator, or `give` had already called
  `end` (`view.handle` 0) and every later `put` is dropped silently.
- Size: main's build is 13,569,536, the branch 432 bytes more, but main is 177 commits past the branch: not a true
  with and without. `WatchSeam.o` is 32,736 bytes.
- The branch's report says "std of f29d7ce1", a toolkit commit; the std that works is the fork's cab85ffb9.
- NOT done: the paired simulators (step 5), a device watch app, anything signed or on a device.

**17, installed (2026-12-30).** The owner said "Install it" in my session. The build of `device-build-1.md` (26.6 build 42,
`org.vulti.blood`, main at a3e0b89e, `ios/lab`, compiler 0.0.25) is on the owner's iPhone Air: `devicectl device install`
took it OVER the installed 26.45 (4420) without removing the app, though it is the lower version. The phone now
reports `org.vulti.blood 26.6 42`. Launched once: the process is alive 8 s later. NOT known yet: what the screen
shows (I have no way to see or touch a real phone's screen: the owner's eyes and hands are asked for), whether the
old app's vault is found, and all of the walk, times, memory, pacing and size: `device.md` follows them.

**17, the phone, corrected (2026-12-30).** What happened, in order, each install by the owner's "Install it" in my session:
1. 26.6 (42) from main at a3e0b89e went on in place over 26.45 (4420). The owner then saw "device key changed". Cause:
   the signatures were the same, but main's build named its data folder "Vulti Blood Screens" and its key service
   `org.vulti.blood.enclave` where the installed build used "Vulti Blood" and `org.vulti.blood`. It found no key and
   made one. My fault in part: I said the vault might not be found, and installed without knowing which source had
   made the app on the phone.
2. The owner mended main (4bccc3d4). I built `ios/lab` from it (compiler 0.0.25, std of cab85ffb9): `project.sh` exit
   0 with `check-package.py` inside it; BUILD SUCCEEDED; `test-update.py`: "Verified device profile and rejected 9
   incompatible updates". Against the previous build: signed entitlements the same for the app and both extensions;
   the names in the program and in `VultiFill` the same ("Vulti Blood", `org.vulti.blood`, `org.vulti.blood.safari`,
   `.shared`); only the version differs.
3. That build, 27.0 build 1 (27,192,790 bytes), is now on the iPhone Air in place; the phone reports `org.vulti.blood
   27.0 1`; launched, alive 10 s later. The build number 1 is below 4420 (`release/version`, not mine to raise): a
   development install took it.
NOT known: what the screen shows and whether the earlier vault and key are found again: asked of the owner, since
I cannot see or touch a real phone's screen. Left on the phone by step 1: a key under the `.enclave` name and a
"Vulti Blood Screens" folder, unused now. The walk, times, memory, pacing and size are still to come.

**The version, by the owner (2026-12-30).** `release/version` said 27.0 build 1 (a748b343); the owner: "it's not 2027 yet",
and set it: **26.46 build 46** (9168d0fd). In between I pushed 26.46 build 4421 (4b159e37), my own guess and wrong:
nothing was built for a person or installed with it. On the owner's iPhone Air now, in place, by "Set it and
reinstall": `org.vulti.blood 26.46 46`, built from main at 9168d0fd (`ios/lab`, compiler 0.0.25), entitlements and
stored names the same as the build that was there before today, `test-update.py` passing; launched, alive 10 s
later. The earlier 27.0 (1) install of today is replaced by it. Still not known: what the screen shows.

**43, iPhone and watch (2026-12-31).** By me on this Mac; installs by the owner's "Install it" in my session.
- **iPhone.** From f90621f26 (`vulti-wip/ios-27b`) in a checkout of its own, compiler 0.0.27 built by `tools.sh` from
  the seed (SHA-256 as the page has it; two downloads timed out first, the third with resume came whole). The steps
  of `scripts/test-now/iphone.sh`, but Xcode built UNSIGNED (BUILD SUCCEEDED, 5 warnings) and I signed by hand with
  the identity and the three profiles already here: NO `-allowProvisioningUpdates`, nothing changed in the account.
  `org.vulti.blood` 26.46 (4422), 28,197,145 bytes, AutoFill and Share inside, NO watch app (no real watch is
  seen). Program SHA-256 `8e2b51a345358a131f8a2354be9af888a78dd67c2ddeda0bf331fa468d8b7514`. Signed entitlements the
  same as the build that was on the devices before 30 December, for the app and both extensions; folder "Vulti
  Blood", key service `org.vulti.blood`; `test-update.py` (with `VB_KIND=test VB_OVER_INSTALLED=yes`): "rejected 9
  incompatible updates" (without those two it fails at `check-device.sh`: say so beside it). **Before:** the phone
  had `org.vulti.blood 26.46 46`. **Now:** `26.46 4422`, in place; launched; alive 12 s later. What the screen
  shows and the "Check first" list: the owner's hands; not yet told.
- **Watch W1.** NO real watch is seen by this Mac: the list has seven lines, all simulators (`reality` simulated):
  the page's W1 does not leave those out and would take a simulator as `WATCH`.
- **W2.** `wait, floor 10.4: taken` (10.0 and 10.3 refused). Part 2 of `arm64-32-mac.sh` did NOT run: `head.h:13:
  fatal error: 'sys/random.h' file not found` in the watchOS 27.2 SDK. Asked by hand with `_Static_assert` on
  `arm64_32-apple-watchos10.4`: `timespec` 8, `tv_nsec` at 4, align 4; `time_t` 4, `long` 4, pointer 4, `size_t` 4,
  `off_t` 8.
- **W3.** With the one-line change: `blood 0.0.27 (#978934bb, store vintage #b6a0044a)`, SHA-256
  `912de18039ff7a3a7c0b372a14b0d6b6ae670dbca6964a4175e24a83b676646e`; std store 392 files.
- **W4.** `drop-in.sh $V watchos-arm64_32` on v26.9 (fd40ba83): exit 0; `libvulti_blood.a` is arm64_32; words 49 keys,
  32,683 bytes. **W5 and W6: not begun**: they wait for a real watch and the owner's yes (W5 writes to the account).

**43, the first result from the phone (2026-12-31).** The owner, of 26.46 (4422) on the iPhone Air: "ios-mac unlocked".
So the build on Blood 0.0.27 starts on a real iPhone, finds the vault and key that were there (no "device key
changed"), and the iPhone and the Mac unlock together. Which Mac build, which road (one Wi-Fi or the relay) and
the seconds: not told. The rest of the "Check first" list is open.

**The iPhone has c890c5644 (2026-12-31).** Installed by the owner's "Install it" in my session, over the app, its data
kept. c890c5644 is `vulti-wip/landing-6`: not on main when I built it, and I have seen no gate result for it.
- One change of mine, not pushed (6abbefca7): the apostrophes out of the message at `blood/ui_app/workspace.sh` line 33.
  macOS's bash 3.2 takes them for an open quote and the build stops ("unexpected EOF"). The app's code is c890c5644's.
- Built as before: compiler 565f42c7, Xcode unsigned, signed offline with the three profiles already here.
  28,197,796 bytes, AutoFill and Share inside, no watch app. Program SHA-256
  `ba87d89092bd7b10cac53daf0abfeff6b53ff8307a484d8d31ab1f2aa2b3a61a`: the number, 26.46 (4422), does not tell it from
  the one before.
- Checked before installing: signed entitlements the same as f90621f26's for the app and both extensions; the names in
  the programs the same; `test-update.py` "rejected 9 incompatible updates"; `setup-codes.py` passes; the icon is red
  (looked at); `VultiCapture` allowed.
- **Before:** 26.46 (4422) from f90621f26. **Now:** 26.46 (4422) from c890c5644; launched; the same process after 14 s.
- Not run: any test suite on this commit, and a walk through the app. What the screen shows: not yet told by the owner.
- Watch: no real watch is visible to this Mac.

**79 (2027-01-01).** The mended test (2ad2a7f16) on 4463, on the Mac: `auto` 27 of 27 green; the one that was red, alone,
green twice more. The `lanes` tests of `vulti-wip/ways-order`: not run, they wait for main.

**81 (a) to (c) (2027-01-01): good.** Branch at 2d8bdfc34 (26.65, it calls itself 26.46 (4465)) beside main 6714d332f (4463).
- **(a)** App, AutoFill and Share compile for the simulator and the phone, 0 errors. The same 4 enum warnings in
  `metal_mac.m` and one metadata notice in both builds.
- **(b)** Beside the signed 4462: entitlements of the app and both extensions the same, names in the programs the same.
  Info.plist differs in the build number and the two new keys alone (`VultiAppGroup = group.org.vulti.blood.shared`,
  `VultiFolder = Vulti Blood`). `test-update.py`: the profile verified, 16 incompatible updates rejected.
- **(c)** Simulator, iPhone Air, iOS 27.2. Files of the folder and the group hashed before and after each install: no
  install changed any.

  | | 4463 | branch over it | 4463 over it again |
  |---|---|---|---|
  | vault offered (Unlock) | yes | yes | yes |
  | opens with picture and name | yes | yes | yes |
  | logins in it | 1 | 2: the one saved while locked on 4463 joined | 3: the one saved while locked on the branch joined |
  | Get while locked | filled | filled, the old and the joined one | filled |
  | AutoFill in Safari | not tried | filled, user and password | not tried |

  After Get the branch had taken `items/get.throttle` away. `throttle_tests.blood` expects the old file to go; I did
  not trace it further. 4463 ran on without it.
- **What this build was.** The ordinary simulator build never uses the phone's names, so (c) ran patched copies, both
  patched alike, in my scratch folder only: the phone's own folder, group and keychain branches in `main.m`, entitlements
  put in by hand, `Library/Application Support/Vulti Blood` made by hand (82), and one line out of
  `documents_ios.blood` (C below). The key is a software key: nothing here speaks for the Enclave. Passwords were not
  compared letter by letter: the filled one had the right length (11).
- **(d)** Not done: needs the owner's yes.

**Two more findings from the same runs. Neither seen on a real phone; no mend made.**
- **C. "Save to Files" can't save (simulator, iOS 27.2, 4463).** Files opens, but the app takes the staged `Picture.png` away
  about 20 ms after writing it; Save in Files then does nothing, and after Cancel the page says "Not saved". Seen twice.
  Without `if PhotoKit.parent(p).is_none() { phone_drop_delegate(box); return 0 }` (`documents_ios.blood:86`) it
  saved 3 of 3 (picture, second copy, backup). My reading: right after `present` the parent is still empty there.
  The same test stands in `photos_ios.blood:81` and `:107` and `preview_ios.blood:32`; those not tried. In the failing
  runs the button was pressed by the drive script, not by a finger. A new vault can't be finished where this happens.
- **B. A suspicion, not proven.** After leaving the permissions page within a second, "Save to Files" said "Not saved" at
  once and staged no file. Perhaps the unanswered AutoFill question still held the one sheet slot. After a restart of
  the app it went further. Seen once.

**76 (2026-12-31 to 2027-01-01).**
- **(b), in part.** 4462 on the phone, locked page at rest: 16 to 17 % of a core. The socket that stays readable, on the
  Mac: 4462 went from 6.9 to 202.5 %; with the fix 8.3 to 9.4 % and 9.1 to 9.2 %. The other states: not measured.
- **(c)** The crashes of 29 and 30 December end in one SwiftUI assertion; the app has had no SwiftUI since 4422. One
  silent restart of 31 December stays unexplained.

**The link on 4462 (phone and Mac).** One Wi-Fi: 3 of 3, in 1, 2 and 9 s. Phone off Wi-Fi, over the relay: 2 of 2, the
first after about 40 s.

**77.** 4463 is built and signed for the phone (program SHA-256
`89624cf888001a399b325e67262d78cef0c3907f9602a5e8e09a95b69e2e2485`), checked beside 4462, not installed. The phone has 4462.

**83, before the mend: C is wider than I wrote (2027-01-01).** 4463, simulator, iPhone Air, iOS 27.2, the phone's own folder,
group and keychain. Not seen on a real phone; 4462 on the owner's phone has the same lines.
- **Not the script's doing.** Opening, with every press by a tap, fails as it does by script. Save to Files itself was not
  pressed by a finger; it goes through the same function.
- **"Open with your key" fails as well** (the same line, `documents_ios.blood:86`): "not read" stands on the page before the
  Files window is up. By script 1 of 1, by finger 1 of 1. So a vault with a picture key can't be opened with the
  picture out of Files. With the line out: 8 of 8 opened.
- **Photos fail** (`photos_ios.blood:107`; "Upload a picture" for a new key): the photo gets its tick, the window stays, the
  app gets nothing. With the line out the photo arrives. 1 of 1 each way.
- **Previews fail, and by two places.** A PDF in the vault, Open: a white page "No file to preview" with no button to leave.
  Line 32 alone out of `preview_ios.blood`: the same page. `preview_done`, line 48, asks for the parent too, at once,
  and ends the sheet. With 32 out and 48 answering "not closed" the PDF shows, with its close button. So the mend has
  to hold for `preview_done` also.
- **Not tried:** the camera (`photos_ios.blood:81`, no camera in a simulator) and the share sheet (`activity_ios.blood:87` returns
  whether there is a parent, right after `present`; by reading it should fail the same way).
- All of it in scratch copies; no mend in the repository. The tests of 82 and 83 are ready to run on your branch.

**82 (2027-01-01): good.** `vulti-wip/clean-start` at 60af16ddf, simulator, iPhone Air, iOS 27.2, the phone's own folder, group and
keychain, nothing made by hand.
- **Clean container.** No `Library/Application Support` before the first start, there after it. Welcome, permissions, vault, key
  saved and checked, app restarted, opened with the key: 1 of 1. From the first Save to Files on this was a scratch
  copy of the same commit with the sheets' limit at 10 s instead of 1 s (83 below). First starts of the unchanged build: 5.
- **Group kept, our folder taken away** (only `Vulti Blood`, and all of `Application Support`; unchanged build): the ordinary
  locked home page, "Needs your key", with "How Vulti works" over it. It doesn't say that anything is missing. Unlocking
  with the right key and name (10 s copy, only `Vulti Blood` gone): "Open the matching vault to restore this backup."
  Nothing in the group was harmed: with the folder put back the vault opened.

**83 (2027-01-01): not good yet, one second is too short.** Same branch and simulator, load 7 to 16.
- **Fails on the branch as it is.** On a clean install Save to Files as the first sheet: 5 of 5 (3 plain builds, 2 with a
  probe). The staged file goes 1.03 s after it was written, the window comes up later without it, its Save does nothing,
  the page says "Not saved". Opening a file ("Check your key", probe build): 2 of 2, "not read", and the picture picked reaches nobody.
- **Time from `present` to a parent**, by the probe:

  | Sheet | ms |
  |---|---|
  | Files, first in a run of the app (12 runs) | 2280 to 2465; bare call 2506, 2310 |
  | Files, later in the same run | 124 to 1842 |
  | Photos | 3003 |
  | Preview | 1047 |
  | Share | 144, 58; bare call, first in the run 1509 |

  Until then UIKit tells nothing: no parent, not being presented, the page presents nothing.
- **Real refusals** (bare calls, Files window, one run each). Never a parent, never the completion, and a line in the log:
  another sheet is up; a second call while the first has no parent yet; a controller outside any window. Each can be
  known before the call. Not refused: a call while another sheet is being closed (parent at 2801 ms), and the app sent to
  the background right after the call (up at 3024 ms).
- **Taken back before it has its parent.** `put_away` finds nothing then, and the window comes up all the same: that is what
  the 5 failures above show. `dismissViewController` on the page, or on the sheet itself, 0.5 s after the call, did
  call it off: 1 of 1 each, nothing came in the 9 s after. **Over a locked vault: not seen.** In 4 tries the window had its
  parent before my Lock came; there it closed with the lock and the file went. By reading, Lock goes the same way as
  the failures, so an empty Files window over the locked page is to be expected.
- **With the limit at 10 s, all in a scratch copy, once each unless said:** permissions page left after 0.3 s, then a save: saved.
  Open with the key picture: 8 of 8. Backup: cancelled (nothing said, the button free again), then saved. Pressed twice at once: the second
  press finds the button off, one window. A photo picked and kept. A preview shown and closed, 3 of 3. The photo
  exported, whole. Share sheet up, closed by a tap outside, up again.
- **Not tried:** the camera, any real phone, a share sent to somebody.
- **Tests:** `shown.sh` 3, `photos.sh` 5 and 5, `documents.sh` 3 and 3, green. **The picker tests did not run:** `sheets.sh` doesn't link on the Mac
  (`vulti_ios_watch_*`, `QLPreviewController`, `UIColor`, `UIImage` and others). 4463's doesn't link either.

**Found beside it, not mended.**
- **"Keep Both" counts as a second place for the key.** Files asks when `Picture.png` is there already. On "Keep Both" iOS
  reported the folder, not a file, and the one file was overwritten (address seen with the backup, 1 of 1; for the
  picture 2 of 2 left one file). `jobs.saved` can't read a folder, answers `.Saved` with its path, and `copy_saved` takes that for a
  new place: Next opens with one copy. It may be the simulator's Files; the counting is ours.
- **A preview's decrypted copy stays after the preview is closed:** 27 s with nobody touching the screen. Nothing
  wakes the app when Quick Look closes.
- The screen stood still for 2.75 s once, about 2 s after the first preview was closed. Not again in two more.

**69 (2027-01-01).** `time-1.md`. Nothing takes as long as 0.4 s; the longest is reading the picture key.

**83, the second mend (2027-01-01): good.** `vulti-wip/sheets-2`, unchanged, run at 0082f45f3 (only `check/sheets.sh` differs
from a1917a22d). Simulator, iPhone Air, iOS 27.2, the phone's own folder, group and keychain; once each unless said. `sheets.sh`
is for Linux and was left out; `shown.sh` 3, `photos.sh` 5 and 5, `documents.sh` 3 and 3, green.
- Clean install, permissions page left at once, Save to Files as the first sheet: saved, the staged file gone after it. 1 of 1
  (5 of 5 failed before). "Check your key" with the picture from Files: read. Opened with the key picture 9 of 9.
- **(a)** Lock 0.5 s after the call, Photos as the first sheet, no parent yet: it never came in the 8 s after, a film at 5 pictures
  a second shows the locked page alone, and the next Files window came up. With a log-only probe in the build. A first Files
  window in that state I did not reach.
- **(b)** The app shares text alone, never a file, so Mail and Messages can't be tried with one. By the share button inside the
  preview, to Files: a PDF, the same bytes. A share code to Files: whole.
- **(c)** One file is 16 MB at most, so the 50 MB were a backup: 56,105,504 bytes, same SHA-256 as the staged one, which went after.
- **(d)** Keep Both: "That copy could not be checked. Save it again in another place.", Next off. A second folder: Next on, the
  two files the same.
- **(e)** Preview closed: its copy gone about half a second after the tap, 2 of 2, nobody touching the screen.
- Also: pressed twice, one window; cancelled, nothing said; a photo picked and kept; a 14 MB file exported, same bytes.
- Not tried: a save while another sheet of UIKit's is up (on this build), the camera, a real phone.

**84 (2027-01-01): good, but for iCloud Drive.** Same build. The shared file and the large save: 83 (b) and (c). The device's Lock
right after Open on a preview: nothing over the locked page, its copy gone 1.4 s after it was written. iCloud Drive: the simulator
has no account, not tried.

**New: no keyboard for some fields on the iPhone (2027-01-01).** The field takes the caret, no keyboard comes, nothing can be typed.
Seen with real taps: a login's Notes on 4463, sheets-2 and away-104; an ID's Kind and Name on sheets-2. A login's Username and the
secure note page do get it. By the code: `typed_field` (`blood/ui_app/screens/fields.blood`) makes an editor only when `secure`
is true, else it draws a row with a painted caret; iOS raises the keyboard only for an active editor (`Surface.typing`). The line
is of 26 December (49025237f), so 4462 should have it; not run. No mend made.

**85, the first head (2027-01-01).** `vulti-wip/away-104` at d082c3799, **built with `CAPTURE=blocked`**, because "allowed" left the
cover out then. Simulator, iPhone Air, iOS 27.2, the phone's own folder, group and keychain; once each unless said.
- **(a) good.** 62 s in another app, 3 runs: no unlock; the login page, and a form with half a username typed, as they were; an uncovered
  password covered from the first picture of the film. The two pictures iOS kept were plain white and plain black.
- **(b) good.** 16 min 6 s away, password uncovered: locked on return, no picture of the page on the film.
- **(c) locks, but the page was seen on return, 3 of 3.** As the lock screen slides away iOS fades from its last view of the page to
  the locked home, 0.1 to 0.2 s, an uncovered password readable in it. With the cover up at `sceneWillResignActive`
  (scratch copy): nothing of the page, 1 of 1.
  How it was done: a simulator has no passcode, so iOS never says that protected data goes away (12 s after the Lock
  `protectedDataAvailable` was still YES, and the vault stayed open). I gave the app that notice through the debugger on its main
  loop. When iOS sends it is not tested: that is (f).
- **(d) good.** 20 s away with a preview, a save window and a share sheet open: each gone on return, the page under it open, nothing of ours in
  tmp; the copies of the preview and of the save went about a second after leaving.
- **(e) not tried**: it needs a second device of the test vault.
- Small: a page that was scrolled down comes back at its top, 2 of 2 (a file's page).

**The fields without a keyboard, the whole list (same build).** By script, read from iOS's own keyboard notices; a login's Notes and an
ID's Kind and Name by real taps too. **None:** Notes on a login, an ID, Wi-Fi, a Secret key and a file; an ID's Kind, Name, Number, Issuer or
country; a Secret key's Public key or address. **It comes:** a login's Site, Username, Password, Alternate sites; a card's Bank or
issuer; Wi-Fi's Network name; a file's Label; the secure note page. **Not reached:** a card's other fields and its Notes, the SSH key
form, a Secret key's other fields.

**85 (c) again, with the earlier cover (2027-01-01): not good yet, the cause found.** `vulti-wip/away-104` at 211fde034, **capture
allowed**, same simulator, once each.
- **Lock, an uncovered password:** the password is hidden before the lock; the page with its site and username still shows for about 0.25 s
  on return. The vault was locked.
- **Why,** by log lines in a scratch copy: iOS sends resign active, 1.35 s later active, 12 ms later resign active, 18 ms later background.
  `sceneDidBecomeActive` takes the cover down in those 12 ms and `uncover` flushes, so the bare page is drawn, and that is what iOS keeps.
- **A remedy that works here:** in `sceneDidBecomeActive` wait 100 ms, then uncover only if `activationState` is still
  ForegroundActive. Return: the plain cover, then the locked home, nothing of the page. 1 of 1. No shorter wait tried. Not pushed.
- **Good on the unchanged head:** 62 s in another app, half a username typed: no unlock, the form as it was, the film shows the plain cover and then
  the form, iOS's kept pictures plain white and plain black (no password was uncovered in this run). Control Centre over the form:
  the page hidden under it, then the form, its caret and its keyboard as they were.
- The cover is white and the app's ground pink, so each return blinks white.
- Not run on this head: (b), (d), (e), a system window over a half-typed form, a screenshot by hand.

**86 and 87, the fields without a keyboard (2027-01-01): good, one thing lost for VoiceOver.** `vulti-wip/phone-fields` at 4afa212ce,
simulator, iPhone-like build, test vault; once each.
- **By real taps, keyboard up, typed, saved and shown again:** ID: Kind, Name, Number, Issuer, Notes. Card: Bank, Cardholder, Number, Expiry, CVV, PIN,
  Notes. Secret key: Title, public, private, Passphrase, Notes. SSH key: private, public, Passphrase, Notes. (A hidden value was seen as dots of the right
  number in the form; it was not uncovered after Save.)
- **By the script (the accessibility press, not a finger), same result:** login's Notes; Wi-Fi's Network name, Password, Notes; a file's Notes (the press by
  script, typing and Save by hand).
- **Return:** a new line in an ID's Notes; in a one-line field it saves the form (ID's Number; login's Username does so without the change too). The keyboard
  shows a return key, no "next": nothing of that kind to test. **In the middle:** "two " put into "one three", kept after Save.
- **VoiceOver, by the values the app hands to iOS, VoiceOver itself not run:** an ID's Kind, Name, Number, Issuer and a login's Notes gave their
  text before (away-104 211fde034) and give only their name now. Bank and Network name give none either; Bank gave none before, Network name
  was not compared. Site and Username give theirs. Password gives none, as it should. Not worth holding 27.3 for.
- **Letters of one width:** bearable. What is typed is smaller than the hint "Notes" it replaces, and the saved page shows the usual letters.
- **Small:** "Passphrase" breaks as "Passphras / e" on the saved page of a Secret key and an SSH key.
- **Not run:** API key page beyond opening it (keyboard up in Title), a shared note's page, an iPhone.

**85 and 86 on `vulti-wip/phones-27-3` at 916500c87 (2027-01-01): good so far.** Simulator, iPhone-like build, capture allowed.
- **(c), on film, 10 of 10 good:** each return shows the plain cover in the app's own pink, then what is there; no readable page while the lock screen goes.
  1 with the lock's notice given by hand and the password uncovered (back at the locked home); 9 without the notice, the login's page open below.
- **Quick changes between two apps:** 18 changes in 3 rounds, 0.02 to 0.6 s apart: the cover was gone 1.5 s after each round, the page as before. The pictures are from the
  ends of the rounds, not of each change.
- **(h) Control Centre** over a half-typed login, keyboard up: page hidden under it, then form, text, caret and keyboard as they were. 1 of 1.
- **VoiceOver's text is back:** "Kind, passport", "Name, test lamp", "Number, n123", "Issuer or country, nowhere", "Notes, login note", "Bank or issuer, bank". The name alone comes
  after it as the field itself, so it is there twice. Read from what the app hands to iOS; VoiceOver was not run.
- **(b), 16 min 11 s in another app, a half-typed login open:** locked on return; film: the plain cover, then the locked home. iOS's two kept pictures are one plain colour each, the
  app's ground light and dark. What was typed is gone with the lock. 1 of 1.
- **(k) opening with the key and Face ID, dark:** no blink of the cover on film. 1 of 1. **Dark, lock with the notice:** the dark cover, then the locked home, no page. 1 of 1.
- Not run yet: (d), (i).

**88, 27.3 at b4f62f2e8 in the simulator (2027-01-01): everything asked is good.** iPhone-like build, capture allowed, test vault, once each unless said.
- **85 (c), on film:** 2 of 2, one with the lock's notice and an uncovered password, one without the notice: the plain pink cover, no readable page. With the notice the vault was locked.
- **Open, lock, open again in the same run** with the key, the vault's name and Face ID, by hand: opens.
- **62 s in another app:** a file's page as it was, no unlock.
- **85 (d), a file's windows, 20 s in another app:** the preview and the save window are gone on return, the file's page open, the copy in tmp gone while away. **The share
  window, phone locked with the notice, on film:** the pink cover, then the locked home; nothing of the file, tmp empty.
- **85 (i), in another form:** Control Centre pulled over the save window as it opened: the window is still there after. Notification Centre pulled all the way down over it closes it,
  the page stays; most likely iOS counts that as leaving the app (not read from a log). A banner coming down was not tried.
- **86, 87, a sample by the script:** keyboard up in an ID's Name, Number, Issuer, Wi-Fi's Network name and Notes, a login's Notes; an ID's Issuer changed, saved, shown. Text for VoiceOver:
  Kind, Name, Number, Issuer, Notes, Network name give theirs, Password only its name.
- **An Unlock ending at "failed":** not seen, but these openings are with the key and show no code, so they say nothing of that fault.
- Not run: (b) here, as agreed; (e), (f), (g); an iPhone.

**89, for 27.4: 7f71e6846 in the simulator (iPhone, iOS 27.2, the phone's own names, test vault), 1 January, 23:16 to 23:50.** All four are good. One serious thing found beside them, in 27.3 as well: see "the key's file" below.
- **(a)** A PDF's page with its picture, scrolled to the end, 20 s in Settings and back: the same place to the pixel by eye, 2 of 2. The app's log of the page not looked at beyond that; a photo's page not tried.
- **(b)** VoiceOver's list of an ID's form: "Kind", "passport", "Name", "test lamp", "Number", "n123", "Issuer or country", ... Each name once, each value once.
- **(c)** 40 of 40 heard exactly once, none lost, none twice. A counter in my own copy counts what the app hears. A file's form: Save 20 times, 10 as the keyboard came, 10 as it went, 5 to 445 ms after it began, held 90, 160 or 240 ms; the button moved up to 156 points under the finger.
  A login's form: Save 10 times as the keyboard came. Settings' Done 10 times, gone to from the focused search, so that the keyboard went meanwhile (Done stands on a page without a field). The finger was given to the app's view by a script, not by a hand on glass.
- **(d)** Container checked to be the simulator's, all copied with checksums, then the folder MOVED.
  - The right key leads to "The vault on this device is incomplete", "Choose backup". The backup of this same vault (21:06) goes on to "Restore backup", into the second place, with the old key, a new key, two saved copies, the check of one, and a backup.
  - The restored vault has the five files that were there at 21:06; the login (21:17) and the photo (21:10) came later and are rightly not in it.
  - The first vault's parts in the group: no byte changed by all this (only the shared `help-done.json`, and `active-vault` is new).
  - The folder put back (23 of 23 files the same, also just before opening; `second-vault` laid beside them): switched by the shield, the first vault opens with its old key, all 5 rows, the login with its note, all 6 files. After opening one file in `slots` differs, as opening writes.
  - With the folder gone "How Vulti works" shows again once. Small.
  - In the green vault the switch Passwords / Files stays red, everything else is green. Small.
- **The key's file: "Keep Both" destroys the other vault's key. Please look at this before 27.4, perhaps before anyone makes a second vault.** Every picture key is called `Picture.png`. Saving the second vault's key into the folder that holds the first one's, iOS asks Replace / Keep Both / Stop. I pressed **Keep Both**: the old file was overwritten all the same, 2 of 2 (once by place, once by the button's name).
  iOS's own log shows its Files service doing the copy; the app only hands over its copy in tmp. The app then says "That copy could not be checked. Save it again in another place.", which is right about the new key and too late for the old one. For a vault of one device and a key that was the only way in (here I had a copy).
  Seen only in the simulator; whether a real iPhone does the same is not known, but "Replace" would do it anywhere.
  The app can avoid the question: a name that differs for each key, without telling what it is (`broken.sh` rightly forbids a telling name; `filer.blood` and `recovery_file` know the name `Picture.png`). A backup's name has only the day, so a second one on the same day meets the same question. I changed nothing.

**88, 27.3 b0ad50d98:** built for the phone from a clean checkout and signed offline, not installed: 27.3 (5403), the three entitlements and all names the same as the earlier signed build, 29.4 MB, program 8f88939297cc. It waits for the owner's word in my session. On the phone now: 26.46 (4462).

**90, c09fc1d78 in the simulator (iPhone, iOS 27.2, test vaults), 2 January, 00:34 to 00:50.** The keys are mended: (a), (b), (e) good, (c) good as far as it goes, (d) does not exist on iOS. **Backups still have the same fault, see below.**
- **(a)** Three keys saved into one folder in Files: the first vault's "Picture 5272.png", the second vault's "Picture 9259.png", the second vault's next one "Picture 3992.png". No question from iOS, nothing overwritten, the same checksums after each save.
  From a fresh start 5272 opens the first vault (all 5 rows), 9259 opened the second until its next key replaced it, 3992 opens the second.
- **(b)** One key has one name each time. Same folder, Keep Both: "That copy could not be checked. Save it again in another place."; Replace: "The first copy is there already. Save the second one in another place."; in both the file is whole and "Next" stays off. Another folder: both count, "Next" comes on.
- **(c)** Only the saving: a real code needs a vault of two devices or more, so my own copy put a made-up code on the real page. "Emergency code 7345.png", the same name again for the same code; Keep Both and Replace leave the file whole, and the page says nothing after either. The next code: "Emergency code 4751.png", no question, both files there. That a saved code opens its vault was not tried.
- **(d)** Nothing to try: the app is for iPhone only (device family 1), and neither it nor the toolkit's iOS part has a way to drag something out.
- **(e)** A "Picture.png" of an earlier build opens its vault.
- **Backups: the same fault, and silent.** Both vaults call theirs "Vulti backup 2027-01-01.vultibackup" (`core/backup.blood`, `file_name`). The first vault's saved into the folder with the second vault's, Keep Both, once: the second vault's backup was overwritten (checksum 879ce1d033d5 before, ff0ee53945c2 after, one file).
  The app took it as saved and went on to "New key checked", whose text also says to delete the old backups. Two backups of one vault on one day meet the same question; there it costs only the older one.
  Smaller: the day in the name is UTC's, here 2 January had begun.

**91, 92, 94 and 95, in the simulator (iPhone, iOS 27.2, test vaults, my copy with real folders and simulated Face ID), 2 January, 01:30 to 05:25.** All of the list passes. **One fault found on 27.5, on "Delete CSV", and three small ones; see the end.** Nothing on a real iPhone.
- **92 (a) good.** e79f6dd52: two vaults, one day, one folder: two names (1536, 5818), no question from iOS, the first file's checksum unchanged. On 27.4 each restored on an empty simulator, erased in between: 1536 gave 5 entries and 6 files, 5818 gave no entries and 5 files, as in its vault; 5818 with the other vault's key was refused. Names and sizes were compared, the files not opened one by one.
  On 27.5 once more: 9794 and 4927 beside the two old ones, no question, the old checksums unchanged. These two were not restored.
- **92 (b) good.** After "Make a new key" the page asks for the backup; Cancel: the page stays, no file; the app started anew: still due. "New key checked" came only after a backup that was read back.
- **92 (c) good.** The automatic backup was new within seconds of a new note, and restored on an empty simulator with 27.5: 5 entries, 6 files, the note there. **(d) good:** 2 January in the name while UTC had 1 January.
- **91 good.** iOS asks only when a backup is renamed by hand to a name that is there. Keep Both and Replace then both give "Vulti can't check what was saved there. Choose another place.", the page stays, nothing speaks of deleting. That is also the backup that can't be read back. Keep Both overwrote the older file all the same: that is iOS. Renamed to a free name it counts.
  90 (a) again: three new keys, no question. 85 (c) once, on film at 30 frames a second: no page on the return, locked; the lock was the real button, the notice of iOS was sent by hand. An ID form half typed, 20 seconds away: all there, keyboard up, tmp empty. Keyboard in an ID's Kind, Name and Number, saved and shown.
- **94 good.** (a) "E 9665.pdf" and "E 7415.pdf" beside the person's own "E.pdf", which is unchanged; the CSV twice, 9963 and 4447, with no CSV of the person's own beside them. (b), (c) word for word. (d) the phone's zone four hours east: "Backup of 2 Jan 2027 at 05:03", "Backup vom 2. Jan. 2027, 5:03", the hour of the file.
- **Fault: "Delete CSV" does not delete.** After the export, "CSV saved", Delete CSV: "Error / Failed", and the file with every password in plain text stays (tried once). The line under it still says to delete it. By the code, not proven: only the path is kept after the window has closed, and `trashItemAtURL` gets a plain file URL of it, without the right to that place (`blood/ui_shell/kept.blood`, `trashed`).
- **Small:** (1) the app closed between a new key and its backup: the page comes back without "keep both pictures", and "New key checked" with its advice never comes, for `came_from` is only in memory. (2) An empty folder that was there when the automatic backup was written is missing after the restore. (3) An empty new folder alone is no change for the automatic backup.
- **Not done:** everything on a real iPhone, 93 and 94 (e) with it.

**96, `vulti-wip/csv-away` 8cda76a9c in the simulator (iPhone, iOS 27.2, test vault, made-up logins, real Files windows, no script), 2 January, 06:11 to 06:24. "Delete CSV" deletes.** (a), (c), (d), (f), (g) good, (e) good but for one sentence, (b) not run. Each once.
- **(a)** Exported into "On My iPhone", Delete CSV: "The CSV is gone."; not in the folder, not in Recently Deleted, no copy in any app's container. The other CSVs there are untouched.
- **(b)** Not run: no other app with a folder in Files and no iCloud account in the simulator. That is for a real iPhone.
- **(c)** Imported from Files, Delete CSV: "Deleted", the file is gone, not in Recently Deleted. Small: the line under it still says "A import.csv holds every password in plain text."
- **(d)** Keep: the file stays, the page says to delete it when done. Locked with the question open (the notice of iOS sent by hand): the file stays, and nothing is asked after the next unlock.
- **(e)** Moved into another folder: found there and deleted, "The CSV is gone." Deleted by hand in Files, so in Recently Deleted: taken out of there too, "The CSV is gone." Gone altogether (removed from outside): "... is still there. Delete it in Files yourself, also under Recently Deleted." That is not true then, though it errs on the safe side.
- **(f)** The file made immutable from outside: the sentence with its name, word for word, and the file is there.
- **(g)** New key, both copies saved and checked, the app ended on the backup page, opened with the new key: "keep both pictures" is there; after the backup "New key checked" with its advice.

**105 to 108 (a): 27.7 (5407) over 26.9, back, and again, in the simulators (Blood iOS, 2 January, 10:43 local).** Program c50c17b37 with scratch names `org.vulti.blood.upgrade`, a pair of iPhone (iOS 27.2) and watch, made-up data, two vaults, 26.9's watch app carried inside with our number. Two changes of the scratch build alone: simulated Face ID and real pickers, and `bbffd59f7` (the simulator's fourteen seconds). Every start by the icon, every leaving by Home.

| Step | Seen |
|---|---|
| 26.9 (11) → 27.7 | installed: 48 of 48 files same. Page drawn with both vaults, though iOS keeps 26.9's session (`SwiftUI.AppSceneDelegate`) |
| first start | new: `had-vault`, `help.seen.howItWorks`, and in `homes/1` `roster.lock`, `vault.copy`, `vault.lock`; changed: `homes/1/roster.json`, `device-name` |
| teal vault, by the watch | "Opened with your watch". CSV: 20 of 20 logins same |
| gold vault, by the picture key | CSV: 21 of 21 same, one of them with its one-time code; the save made while locked joined (22); the card is listed; the 700 KB file exported, same SHA-256 |
| switcher's picture, vault open | the plain cover |
| away and back; device locked and back | the page comes out from under the cover, both times |
| 27.7 → 26.9 (5407.1) | 87 of 87 files same by the install. Drawn. Teal by the watch: 20 of 20, and the login made in 27.7 |
| 26.9 (5407.1) → 27.7 again | 87 of 87 same. Drawn. Teal by the watch: 20 of 20, the login made in 27.7 and the one made in 26.9 |
| 26.9 (9) → 27.7 | 87 of 87 same. Drawn. Not unlocked in this step |

- On 6af9c8605, whose `main.m` is the same: notice, adopt, connect once, after 3 s one page in one window, over 26.9 (11), on a clean install and on a second start. 27.6 without the mend: black over 26.9 (11).
- **Delete CSV fails in 27.7 ("Failed", the file stays)**, as known: its mend is not in it. No CSV is exported on the phone until the build that has it.
- The watch: 27.6 without a watch app took 26.9's off the watch. Its key piece stayed in the watch's keychain: with the app back it opened the teal vault.
- The simulator's own ways, the same with 26.9: the watch gets no newer app by itself (put on by `simctl`), and after an install on the phone iOS says for a while that the watch has no app. The phone then does not ask the watch, and says "Your watch didn't answer". Seen 3 times with 27.7, each gone once the watch app was put on again.
- **Not run on 27.7:** AutoFill and share, the gold vault after the way back, swipe-away before the update, a restart of the simulator, a file opened from Files, an otpauth link that starts the app. While the app runs, such a link went to Apple's Passwords, which is the system's choice there. The simulator has no Secure Enclave, no check of a lower number, no arm64_32.
- 99 and 110, the phone's build: 27.6 was built and signed from 74d067a48 and stopped at the last check (arm64_32's core), a false alarm mended since; it is not for installing. 27.7 waits for the owner's word. Nothing was installed on a phone.

**27.7's list is through (105, 108, 111, 115), 113, 109 (a), 114. 2 January, 11:10 here. Simulators alone, made-up vaults; nothing was put on a phone or a watch.**

*27.7 over 26.9, what was left:*
- The second vault after the way back (26.9 at 5407.1): 21 of 21 logins and the save that had waited, by its CSV.
- The simulator restarted with 27.7 over 26.9: page drawn, both vaults. 26.9 swiped away, then 27.7 over it: drawn.
- AutoFill in Safari: Face ID, a login made in 26.9 found by its site and filled, name and password right.
- Share in Safari: site and address taken, a new login with a made password saved ("Saved. Joins the vault at next unlock."), and it was in the list after the next unlock.
- Files: the app names no file types of its own, so nothing opens it from Files. Its own picker to Files took the picture key and saved the CSV.
- 115's order: 27.7 over 26.9, opened, swiped away, started by an otpauth link: the link arrives ("Unlock to finish adding the code."). Home, opened again, Home: now a session of ours is kept. 26.9 at 5407.1 over it: page drawn, both vaults on the page (not unlocked in this turn). 27.7 again: drawn.
- The phone's name as the vault's other device, the watch, shows it: the same before and after. "Open Vulti on Other device" with 26.9 (5407.1) on both, and with 27.7 on the phone and 26.9's watch app in it. That is the watch's own word for a phone whose name it doesn't have, so it shows no change, not that a real name comes through.

*113 (a):* the profile of the app in 103's build: com.apple.developer.associated-domains yes; com.apple.developer.networking.HotspotConfiguration yes.
*113 (b):* over 26.9's session, started by a link: the options of willFinishLaunchingWithOptions hold no keys. At UISceneWillConnect: configuration.delegateClass SwiftUI.AppSceneDelegate, name nil, scene.delegate an instance of it, the notification's userInfo nil; our willConnectToSession is not called. The link is lost, and so at every later start by a link (3 of 3) until one swipe in the switcher. After the swipe: delegateClass Scene, name "one", willConnect with 1 link.

*109 (a), head 1, d706b89a8: YES.* Xcode built it, Release for iphoneos, UNSIGNED (the project and build steps of iphone.sh without signing, its checks by hand), 27.8 (5408), no watch app. check.sh at v26.9 faults 0; stripped.py 4 programs, none with names; setup-codes and privacy no faults; no /Users/ in any file. 22,744,196 bytes in 43 files against 29,368,658 for 27.6 built the same way; main program 15,472,120 against 22,088,024. In a simulator build of the same commit, over 27.7: starts; unlocks by the picture key, 21 of 21 and both later saves; AutoFill finds and fills; Share opens and finds.
*Seen there, not followed up:* the login shared from http://localhost:8127/ is in the vault with that address, but AutoFill and Share on that very page don't offer it ("Saved for other sites named like localhost", another login). A joined save for an ordinary site is offered. So perhaps only an address with a port or without https. The rest went to the coordinator.

*114, bytes of Assets.car (actool alone, iphoneos, 17.4, --target-device iphone):*

| | as now | --optimization space |
|---|---|---|
| red AppIcon.icon | 4,518,664 | 3,698,952 |
| gold Assets.xcassets | 141,784 | 69,400 |
| gold, iPad too | 265,688 | 120,920 |

The built app's own holds six pictures of 1024 x 1024, ARGB, lzfse: phone and pad each light 900,738, dark 870,941, tinted 474,658; 16 more entries of 236 to 517 bytes. The gold one holds one picture a device: 123,557 (lzfse), with space 51,169 (zip). The two gold pictures were read out of both catalogues: 0 of 1,048,576 pixels differ; the loose 60 pixel file is the same byte for byte. **The smallest that looks the same: gold with `--optimization space`, 69,400.** Gold as now is 4.4 MB less already, without a line.

*110:* ios/lab/check.sh on d94caeb58 with XcodeGen 2.49.0 and vulti at v26.9: faults 0. Nothing built or signed: it waits for the owner's yes. The earlier commit was never built.

**115's gap closed, and 116: YES. 2 January, 11:20 here, simulators alone, made-up vaults.**

*The state the owner would go back from:* 27.7 swiped away, opened by its icon, unlocked, a login made, Home (a session of ours kept); then 26.9 at 5407.1 over it: page drawn, unlocked by the picture key, by its CSV 21 of 21 logins of the beginning and all three later ones, the one made after the swipe included.

*116, 873adcabb60c0257504590f5aac6fce58e0ad1ac:*
- check.sh with vulti at v26.9: faults 0. Xcode built it, Release for iphoneos, UNSIGNED, 27.8 (5408), no watch app. Warnings 5: four enum conversions in metal_mac.m, and Xcode's note on AppIntents. stripped.py 4 programs, none with names; setup-codes and privacy no faults; rights.sh "five builds; the links are the released name's alone"; no /Users/ in any file.
- 18,375,083 bytes in 43 files (d706b89a8: 22,744,196; 27.6: 29,368,658, both built the same way). Assets.car 141,784. Main program 15,489,080.
- In the simulator, over 26.9, a build of the same commit under the scratch name: starts; unlocks by the picture key, the later logins in the list; AutoFill finds the login made after the swipe and fills it, name and password right; Share opens and finds. Icon gold on the Home Screen and in the switcher, pages gold, the cover plain in the gold look's ground.
- NOT done on it: a count by CSV, a signed build, a watch app inside, the Camera's links and Join (112).


- **112, 2 January, 11:26: YES, (a), (b) and (c) hold.** On 873adcabb (116), which contains 6c7e400da; two simulators (iOS 27), simulated Face ID, a made-up vault; each code read from the picture of the other simulator's screen and given with the script's `link`. My scratch build's script runs on the scratch app's own folder, not on the script's test vault; nothing else of `drive.m` was changed.
  - **(a) The welcome is up:** the link changes nothing there; after Continue and Continue (none of the three rows allowed) the app at once asks "Add this device to ...?". Given again on that simulator's locked home: Face ID, and the two devices were joined, by the link alone, no camera used.
  - **(a) The locked home:** a code of "Unlock" gives Face ID at once, then both are open, "Linked to iPhone (local)"; three times with three codes. The words of the question were seen with "Add this device to ...?" only (the passcode's page shows them, Face ID's square does not).
  - **(a) Beside an open vault:** an "Unlock" code and an "Add" code, 6 seconds apart: nothing, in four pictures over 12 seconds. Both had been used before; a fresh one was not tried. A share's code over an open vault: not tried.
  - **(b) Left and back:** Settings in front, the link given, ours in front again: Face ID for the code, no lock over it. iOS had put the app to sleep within the second, so the script's link was handed over as the app came back, not while it was away. A vault left OPEN and a link then: not tried.
  - **(c)** With `VB_WIFI_RIGHT=yes`: Join over Show QR; pressed, iOS's words stand under it: "internal error." (the simulator's own). Without the word, the same item: Show QR alone. `sh ios/lab/rights.sh`: "rights: five builds; the links are the released name's alone".
  - **One thing seen, not a fault of 112:** iOS asked for the CAMERA over the question, with the locked home and a code on the other device. The cause is `pass_scans`: another device of the vault that shows a code opens the Scan page here by itself, and that page asks for the camera. Checked by the same start without any link: the same question. It will meet who scans with the Camera app and never allowed Vulti the camera, if the other device's word comes before the link is taken (in my runs the link came some 2.5 seconds after the start; iOS gives it sooner). For you to decide: let `pass_scans` open no Scan page while `code_link` waits, or ask for the camera only after a press on Scan. I changed nothing.
  - Not to be seen here: the Camera opening the app, a network joined.

- **96 again, 2 January, 11:26 to 11:31, on 873adcabb (b4cb25bb4 is in it), before 117 came: (a) and (c) good, (e) FAILS, its cause found.** Simulator (iOS 27), test vault, made-up logins, real Files windows, "On My iPhone", each once unless said. To be done once more on the landed 27.8, as 117 says.
  - **(a)** export, Delete CSV: "The CSV is gone. A cloud folder may still have it under Recently Deleted."; the file is in no folder there, Recently Deleted included.
  - **(c)** import, Delete CSV: "Deleted", under it "A cloud folder may still have it under Recently Deleted."; the line with "holds every password in plain text." is gone, the file too.
  - **(e)** the file removed altogether from outside, then Delete CSV: still "Error: ... is still there. Delete it in Files yourself, also under Recently Deleted.", twice after an export, once after an import. Nothing with passwords is left; only the sentence is wrong.
  - **Why:** `URLByResolvingBookmarkData` gives no address and the error **`NSFileProviderErrorDomain` -1005** ("no such item"; under it `NSFileProviderResolverErrorDomain` -1012), both for the export and for the import. `no_such_file` in `blood/ui_shell/cf.blood` knows `NSCocoaErrorDomain` 4 and 260 alone. Read with a scratch build that wrote domain and code only. With -1005 of that domain taken as well, `deleted` would say `.Before`; not tried, nothing mended by me.
  - Small: the error writes the name with a capital, "Made up.csv", where the file is "made up.csv".
- **116, what was missing:** the CSV from 873adcabb: 24 logins, all 21 from before the update with the same login and password, and the three made later.

- **104 and 118, the simulator's half, 2 January, 11:32 to 11:42: probe compiles.** cee234b1b as it is, not a line mended: `build.sh sim` ends with 0, no error (Xcode 27.2, XcodeGen; two warnings, both "no AppIntents.framework dependency found"). Nothing registered, nothing signed for a device; the probe is off the simulators again. B was not pressed.
  - **A shows on the simulated watch (watchOS 27.2), but late and quietly.** Seven presses, the phone unlocked, Vulti Notice closed on the watch but for the time before the sixth; the iPhone's list says "started" and "updated with an alert" a second later each time.
  - *With the watch's Smart Stack open:* the card "(name of the phone)... / Tap to approve / seconds" came 27 and 31 to 32 seconds after the press (two measured). It went 5 seconds after the phone had ended it (one measured); another card was still there after its end.
  - *With the watch at its face:* the first press, looked at for 12 seconds: nothing. The seventh, looked at for 60 seconds: 46 seconds after the press a small icon at the top of the face, for some seconds. **The alert opened nothing and no text came by itself.**
  - **The tap does NOT open the watch app:** it opens a page with the card and "Open on iPhone" (one tap in time). The line `WKSupportsLiveActivityLaunchAttributeTypes`, an empty list, is in the built and in the installed watch app. A list that names `Ask` was not tried. If a real watch does the same, road A has no yes by a tap as it is written.
  - Small: the phone's name fills the card's first line, so "asks to unlock" is cut off; "asks to unlock" first would be read.
  - How much of the delay and of the missing alert is the simulator's own, this can't say: the device part must. It is not begun and waits for the owner's yes in this session.

- **119, 2 January, 11:46 to 11:57: (a) opens the watch app.** b502b45e5 as it is, `TYPES=Ask`, no error, the watch app's id ends in `.watch`; so (b), (c) and (d) were not needed and not run. The pair of simulators alone, iOS and watchOS 27.2, the iPhone unlocked with Vulti Notice in front, the watch app closed before each press. The probe is off both again.
  - **(a)** Three taps on the card that stood still, in three presses: three times Vulti Notice opened on the watch, "Open on iPhone" never came. One of the three was a second or so after the iPhone had ended it: it opened all the same. One tap more, while the card was still sliding in, did nothing. The watch's own words: "Live Activity launch attributes do contain descriptor attribute. Will open app".
    **N = 29.4 s** (one measured: the card came after 26 s, the tap 2 s after that, the app about 1 s). The card came after 26, 33 and, once, about 50 s: too late for an ask of 45 s. In the first two presses the iPhone did not say "is there": it held the watch app for not installed, a matter of `simctl`; put on once more it was right.
  - **(e)** Two presses of B, the complication tapped at once: the app opened both times, **N = 2.4 s and 2.4 s**. "Vulti Notice" came into the face's list only after the watch had been started anew.
  - **Not asked, but seen: this simulated watch DOES take the transfer.** So B twice more without touching the watch: the closed app was woken and heard B after **0.8 s** (read in the first), "in front: no", and **its own notice opened by itself over the watch's face, 15 s after the press, both times**, with its text and a sound asked for. The tap on it (once) opened the app. Between "notice given" and the sight of it lie 14 s: that is the system's part, not the link's.
  - **What keeps this from being a yes for B:** each time the iPhone said "on the face **false**, left today 50", with the key on the face in use, and the 50 never went down. So here it was perhaps no complication's transfer but an ordinary one that a simulator hands over at once; a real watch may hold it back. Not tried: B with the complication off the face, which would show whether it matters at all here. The device part must say it: it is not begun and waits for the owner's yes in this session.

- **121, 2 January, 12:02 to 12:10, simulators: 76ebe71ae compiles as it is, no line mended**, 0 errors. The pair on 27.2, the iPhone unlocked with Vulti Notice in front, the watch app closed before each press, the watch not touched. The probe is off both again.
  - **2, without the complication (one press): nothing came**, neither in 75 s nor in the 4 s that the watch app was then open. The list: "transfer sent, as an ordinary one". It is as Apple says, a simulated watch takes no ordinary transfer: **2 cannot be judged here**, only on the devices.
  - **3, "as a complication's", woke the closed app each time, awake for 0.1 and 0.2 s, and its notice opened by itself over the face 15 to 16 s after the press: twice, once WITHOUT the complication on the face and once WITH it.** The list said "on the face: no, left today: 50" both times. The tap on the notice opened the app (one, 22.5 s after the press, as I waited). So what is under 119 as a doubt is half answered: it goes as a complication's, and the simulator does not ask for one on the face. A real watch may.
  - **The 15 s are not gone, and the probe is not their cause.** The app is done after 0.2 s. The watch's own log has the rest: the notice is with the system at once, and then its step `CSLBulletinLightsAndSirensFetcher` "responded to timed out action add", "completed ... in **13.67 s**" and **13.90 s** the second time. By its name that step settles whether the watch may sound and light up, and here it ran into its time limit: I take it that it asks the iPhone and the simulated one does not answer (the name and the limit are read, the iPhone's part is my guess). On a real pair it may be gone; the time on the device shows it.
  - **1, once: 58 s after the press** the card stood by itself on this face, which has a place for the Smart Stack; no alert. On the same press the iPhone held the watch app for not installed, after the watch had been started anew (`simctl`'s matter, one press of 3 failed by it with WCErrorDomain 7006 and is not counted above).
  - **The devices, by reading alone: NO watch.** `xcrun devicectl list devices` names iPhones and no Apple Watch that is real, and Xcode's other list (`xctrace`) none either. So Developer Mode and the watch's version cannot be read here. The iPhone that was last connected: iOS 27.3.1, Developer Mode on. Before anything can be put on the watch it has to be known to Xcode on this Mac: the watch on its wrist or charger and unlocked, near the iPhone, the iPhone by cable or in the same network, and Developer Mode on in the watch's Settings.
  - **Probe ready for the devices: 76ebe71aeedcdab2b0d857c5499aec195560dc88; the watch is not yet.** Nothing registered, signed or installed; that and the watch's connecting wait for the owner's yes in this session, which I have not asked: 110 first and alone.

- **120 (a), 2 January: yes, 3 of 3.** 873adcabb as a simulator build with one scratch line more, which says on the screen which of the twelve test keys was found (made for this, pushed nowhere). "Use a picture key", Files: linux-001 (JPEG, 1536 x 2048), linux-004 (JPEG, 1152 x 2048) and linux-009 (PNG, 2048 x 1152) gave keys 1, 4 and 9. (b) and (c) follow.

- **122, 2 January, first part, 12:13 to 12:24, 89c59641a8ae9800169288620ae0b2b54de06aef. NOTHING RED SO FAR.** Nothing was put on a phone or a watch.
  - **(a) The phone's build, UNSIGNED, with 26.9's watch app inside: YES.** `iphone-release.sh` of that commit with PROGRAM 4c8d38dcc, as the rehearsal's names, its two signing steps and the two looks at signatures left out and nothing else; 26.9's core made anew, its folders' names taken out. End: "watch-released: 27 files, 20769044 bytes, 51 needles: 0 found, 0 other faults", setup codes right, privacy 5 bundles and 0 faults, stripped 4 programs and none with names. 27.8 (5408). Both processors: arm64 and arm64_32. check.sh at v26.9: faults 0. Icon by `iphone_icon.py`: gold.
    Bytes: **38,618,651 in 71 files, of them the watch app 20,769,044 in 27**; so the phone's own part is 17,849,607 in 44 (873adcabb: 18,375,083 in 43). Main program 14,276,664 (15,489,080). No /Users/ in any file, the watch's program included.
    *Not run:* what needs a signature (`watch-signed.py`, `codesign --verify`).
  - **(b) so far**, simulators, made-up vaults, 27.8 with 26.9's watch app in it: over 26.9 (11) 98 of 98 files the same by the install; the page drawn over 26.9's saved session; the first start changed one file, `device-name`. The vault of the watch: "Opened with your watch", 22 of 22 logins the same by its CSV. The switcher's picture with the vault open: the plain cover.
  - **96 (a) and (c): good.** Exported to "On My iPhone", Delete CSV: "The CSV is gone. A cloud folder may still have it under Recently Deleted.", the file is nowhere in the simulator. Imported from Files (2 logins), Delete CSV: "Deleted", the same line, the "plain text" line gone, the file gone.
  - **Gold everywhere:** Home Screen, switcher, Settings (AutoFill and "Set Up Codes In"). Settings that stood open from before showed one red one until it was started again.
  - **The Sort menu has its totals:** Name (22), Newest (22), Recently changed (22), Label (0), Username (22). Small: while it is open the bars at the top and the bottom stay white strips in the dimmed page.

- **122 second part and 124, 2 January, 12:24 to 12:54, 89c59641a. NOTHING RED THAT HOLDS 27.9; one small fault (the first line).** Nothing was put on a phone or a watch, and 110 (27.7) was never begun: nothing of it is built or signed.
  - **Small fault, for the one shared UI: after a start the number beside the OTHER vault's shield is missing** until one has switched to that vault and back. Here: a save waits for the gold vault, the teal one is in front; 27.8 started anew shows no number beside gold's shield; one tap to gold: its Inbox says 1; 26.9 in between showed the 1 at its start. The save itself was safe all the time and joined at the next unlock. By reading `blood/ui_app/vaults.blood`: `picker.unread` is set in `arrive` alone, from a switch; the picker of a start has 0. No mend made.
  - **124: the build has no crash text.** The phone's build took VB_PACKAGED=yes; 0 places in its finished app (the phone's own part 17,849,607 bytes, main program 14,276,664). `release/check.py ios` names no crash text; what else it names there are the words of a test build, as that app is one. My first simulator build of today had been made WITHOUT it (20,300 places), so it was made again with it (0 places; main program 14,407,952 against 15,622,736) and **everything below was run on the new one.** Start and unlock: good, on the simulator alone.
  - **(b) Over 26.9 (11):** 99 of 99 files the same by the install; the page drawn over 26.9's session. Opened by the watch: 24 of 24 logins. Opened by a link from the second device: 26 of 26. (Counted by the CSV: same login, same password.)
  - **Back to 26.9 at 5408.1:** 108 of 108 files the same by the install, drawn, opened by the watch, **24 of 24**, the two that 27.8 had imported among them. The gold vault was not opened in 26.9.
  - **27.8 again:** 108 of 108 the same, drawn. The gold vault by a link: **26 of 26, and the login that was saved from Share before the way back is the 27th.**
  - **27.8 over 27.7 (5407):** 106 of 106 the same, drawn; then the watch's vault: **24 of 24**. The gold one was not opened after this step.
  - **AutoFill** in Safari: Face ID, the list, name and password filled and right. **Share** in Safari: opens with the site, saves a new login that joins at the next unlock. **Cover** plain, **our lock** good; the device's lock with a vault open was tried on the build before alone.
  - **A link after one swipe:** the swiped-away app is started by an otpauth link and has it ("Unlock to finish adding the code.").
  - **(c) A share's code by link over an open vault: good.** Face ID, "Finding their device", the other side asks "Share with iPhone?", both say that it is shared, the sharer's list: "Up to date". **A fresh unlock code of the other vault over the open one: nothing happens, and nothing is said**, as `take_code_link` means it.
  - *The watch did not answer in several tries, and then did.* Two of them looked into: iOS's own log had the watch app as "not installed" or the watch left a message 10 s without an answer, both the simulators'. In the one with the 10 s, each of the phone's offers (8 s) was over before its answer came, and the ask ended after its 14 s. "Try again" opened the vault. A thing to know for a slow link on a real watch: an offer's 8 s run from when it is made, also while it waits behind a message that gets no answer.
  - *Not run:* anything on a device; a passkey in AutoFill; the decoy; 26.9's gold vault after the way back.

- **120 (b), 2 January: yes, 3 of 3.** 873adcabb in the simulator hid a test vault's key in three pictures (lake, leaves, blossom, PNG). On the Mac the library px207b finds a key in each, and each opens that vault's backup; a picture of another vault does not. Small: a second copy saved with the system's "Keep Both" gives "Vulti can't check what was saved there. Choose another place."; into another folder it is taken. **(c) is begun and not finished** (26.9 is on that simulator, no picture chosen yet); it and 127 wait, as 129 says.

- **130 and 131, 2 January, 12:58 to 13:07, 2d2a42d96d0ba912afa8275117c378fbf9e0fd78 (27.9, 5409), TEST builds. Nothing installed.**
  - **The watch app for `arm64_32`: NO FIRST ERROR.** By `test-now.md`, W3 (the compiler of 826127a6), W4, W5a: it compiles and links as an app, nothing mended. `org.vulti.blood.watch`, companion `org.vulti.blood`, 27.9 (5409), watchOS 10.4 on, 2,973,008 bytes in 30 files; `check.py watch`: 0 found, 0 other faults; icon gold. It has run nowhere yet: no watch of this kind is known to this Mac, and the simulators are not 32-bit.
  - **The iPhone app alone: READY, signed** (`scripts/test-now/iphone.sh` as it is; profiles that were there). 17,320,164 bytes in 50 files, main program SHA-256 `0acbafa3d8ca33e0023fe84f04e0c54776e76339db0b187acd999f303225d73c`. Icon gold, no /Users/, privacy, setup codes and stripped right; `check.py ios` names the 7 words of a test build and nothing else, no crash text. Installed over an app that has a watch app it takes that one off the watch.
  - **The iPhone app with the watch app inside: packs without a fault, UNSIGNED** (a copy of `iphone.sh` outside the checkout, its signing left out). 20,122,422 bytes in 73 files.
  - **Signed with the watch inside: waits for the owner.** The team has no profile for `org.vulti.blood.watch` on this Mac; Xcode would make the id and the profile, and may want the watch registered.
  - 67fd1c6ef was built for the iPhone too before its word came that it is void: marked so, never to be installed.
