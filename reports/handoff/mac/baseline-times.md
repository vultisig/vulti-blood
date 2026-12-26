# Baseline speed of the Mac app at 3f6bfc16 (Release)

Five runs of everything asked for, except tailcat: 4 of 5 linked at each size, 1 of 5 did not. Medians:

| | 1,000 logins | 10,000 logins |
|---|---|---|
| Launch to first screen (UI) | 0.20 s | 0.19 s |
| Unlock: name entered to code, plus code answered to list (UI) | 0.75 s | 5.5 s |
| List: open one letter (UI) | 0.07 s | 0.73 s |
| List: open All (UI) | 3.3 s | not finished after minutes, stopped |
| Search, by query (UI) | 0.06 to 0.11 s | 0.08 to 0.14 s |
| First sync over Bonjour (engines only) | 1.7 s | 12.9 s |
| First sync over tailcat, direct on this Mac (engines only) | 2.1 s | 11.8 s |
| One save to the other device, Bonjour / tailcat | 0.30 / 0.31 s | 1.7 / 1.7 s |

Apple M5 Max, 128 GB, macOS build 25G72, Xcode 27.2. Test vaults only, made by the app's own code.
Every run is a new process. Load is `vm.loadavg` (1 minute) just before each run; other work was going on on this Mac.

- **UI-level** (`app-run`): the real screens in "Vulti Baseline", a patched throwaway copy, Release.
  *drawn* is the end of the first main run-loop turn in which the new state was laid out and committed to the window server;
  *settled* is the end of the last piece of main-thread work of 8 ms or more that followed. Animations are not waited for.
- **Core-level** (`core`, `bonjour`, `tailcat`): the app's engines with no screens, built `-O`, two test devices in one process.

## UI-level: the app

**The app's window was not visible in 8 of the 10 app runs** (only runs 2 and 4 at 1,000 were), because it no longer forces itself in front of the owner's work. Layout and commit were still done and timed; putting pixels on the screen is not in those numbers. At 1,000 the visible and hidden runs look alike. At 10,000 there is no visible run to compare.

| Part | Logins | Measurement | Runs (ms) | Median | Load |
|---|---|---|---|---|---|
| app-run | 1,000 | launch: home screen drawn (in process) | 214, 199, 192, 193, 197 | **197** | 3.7 to 4.0 |
| app-run | 1,000 | launch: window on the screen (window server) | 836, 157, 152 (3 runs) | **157** | 3.7 to 3.8 |
| app-run | 1,000 | unlock 1: name entered to code shown, drawn | 68, 50, 43, 42, 43 | **43** | 3.7 to 4.0 |
| app-run | 1,000 | unlock 2: code answered to list shown, drawn | 722, 793, 684, 707, 681 | **707** | 3.7 to 4.0 |
| app-run | 1,000 | unlock 1+2 | 791, 843, 727, 749, 724 | **749** | 3.7 to 4.0 |
| app-run | 1,000 | unlock 2: code answered to list shown, settled | 1208, 1171, 1144, 1126, 1147 | **1147** | 3.7 to 4.0 |
| app-run | 1,000 | list: open one letter (A), drawn | 59, 70, 72, 75, 72 | **72** | 3.7 to 4.0 |
| app-run | 1,000 | list: open one letter (A), settled | 74, 70, 72, 75, 72 | **72** | 3.7 to 4.0 |
| app-run | 1,000 | list: close it, drawn | 48, 49, 49, 52, 46 | **49** | 3.7 to 4.0 |
| app-run | 1,000 | list: close it, settled | 48, 49, 49, 52, 46 | **49** | 3.7 to 4.0 |
| app-run | 1,000 | search: first key ("a"), drawn | 109, 120, 103, 91, 107 | **107** | 3.7 to 4.0 |
| app-run | 1,000 | search: first key ("a"), settled | 109, 120, 103, 110, 107 | **109** | 3.7 to 4.0 |
| app-run | 1,000 | search: "am", drawn | 57, 57, 53, 60, 56 | **57** | 3.7 to 4.0 |
| app-run | 1,000 | search: "am", settled | 57, 57, 53, 60, 56 | **57** | 3.7 to 4.0 |
| app-run | 1,000 | search: "amber", drawn | 116, 93, 109, 112, 109 | **109** | 3.7 to 4.0 |
| app-run | 1,000 | search: "amber", settled | 116, 115, 109, 112, 109 | **112** | 3.7 to 4.0 |
| app-run | 1,000 | search: matches every login ("mail"), drawn | 121, 119, 93, 95, 95 | **95** | 3.7 to 4.0 |
| app-run | 1,000 | search: matches every login ("mail"), settled | 121, 119, 113, 116, 118 | **118** | 3.7 to 4.0 |
| app-run | 1,000 | search: cleared, drawn | 65, 81, 78, 77, 86 | **78** | 3.7 to 4.0 |
| app-run | 1,000 | search: cleared, settled | 83, 81, 78, 77, 86 | **81** | 3.7 to 4.0 |
| app-run | 1,000 | list: every row (All), drawn | 3437, 3267, 3112, 3150, 3272 | **3267** | 3.7 to 4.0 |
| app-run | 1,000 | list: every row (All), settled | 3437, 3267, 3301, 3150, 3272 | **3272** | 3.7 to 4.0 |
| app-run | 1,000 | lock, drawn | 400, 329, 362, 495, 203 | **362** | 3.7 to 4.0 |
| app-run | 10,000 | launch: home screen drawn (in process) | 200, 193, 187, 187, 194 | **193** | 3.0 to 3.8 |
| app-run | 10,000 | unlock 1: name entered to code shown, drawn | 253, 248, 249, 247, 252 | **249** | 3.0 to 3.8 |
| app-run | 10,000 | unlock 2: code answered to list shown, drawn | 5358, 5271, 5253, 5259, 5265 | **5265** | 3.0 to 3.8 |
| app-run | 10,000 | unlock 1+2 | 5611, 5519, 5502, 5506, 5518 | **5518** | 3.0 to 3.8 |
| app-run | 10,000 | unlock 2: code answered to list shown, settled | 5738, 5696, 5720, 5655, 5725 | **5720** | 3.0 to 3.8 |
| app-run | 10,000 | list: open one letter (A), drawn | 713, 728, 725, 729, 727 | **727** | 3.0 to 3.8 |
| app-run | 10,000 | list: open one letter (A), settled | 713, 728, 1941, 729, 1919 | **729** | 3.0 to 3.8 |
| app-run | 10,000 | list: close it, drawn | 461, 494, 362, 498, 344 | **461** | 3.0 to 3.8 |
| app-run | 10,000 | list: close it, settled | 495, 494, 362, 498, 377 | **494** | 3.0 to 3.8 |
| app-run | 10,000 | search: first key ("a"), drawn | 127, 112, 128, 136, 149 | **128** | 3.0 to 3.8 |
| app-run | 10,000 | search: first key ("a"), settled | 127, 131, 128, 136, 149 | **131** | 3.0 to 3.8 |
| app-run | 10,000 | search: "am", drawn | 77, 77, 77, 76, 94 | **77** | 3.0 to 3.8 |
| app-run | 10,000 | search: "am", settled | 77, 77, 77, 76, 94 | **77** | 3.0 to 3.8 |
| app-run | 10,000 | search: "amber", drawn | 113, 134, 132, 134, 145 | **134** | 3.0 to 3.8 |
| app-run | 10,000 | search: "amber", settled | 133, 134, 132, 134, 145 | **134** | 3.0 to 3.8 |
| app-run | 10,000 | search: matches every login ("mail"), drawn | 140, 140, 118, 141, 165 | **140** | 3.0 to 3.8 |
| app-run | 10,000 | search: matches every login ("mail"), settled | 140, 140, 139, 141, 165 | **140** | 3.0 to 3.8 |
| app-run | 10,000 | search: cleared, drawn | 103, 87, 101, 122, 123 | **103** | 3.0 to 3.8 |
| app-run | 10,000 | search: cleared, settled | 103, 101, 101, 122, 123 | **103** | 3.0 to 3.8 |
| app-run | 10,000 | lock, drawn | 81, 37, 76, 70, 94 | **76** | 3.0 to 3.8 |

"Window on the screen" is polled from the window server and exists only for runs whose window was there to see.
In the app's own log, `VaultSession.open` ("vault opened") is 4.9 s of the 5.3 s of unlock 2 at 10,000 (runs 1 and 2 read).

## Core-level: the engines

| Part | Logins | Measurement | Runs (ms) | Median | Load |
|---|---|---|---|---|---|
| core | 1,000 | core: save all logins at once | 1187, 1161, 1160, 1154, 1156 | **1160** | 3.7 to 3.9 |
| core | 1,000 | core: unlock, both devices, code to both lists held | 1052, 1052, 1048, 1046, 1047 | **1048** | 3.7 to 3.9 |
| core | 1,000 | core: read the whole vault (reconcile) | 41, 31, 41, 30, 41 | **41** | 3.7 to 3.9 |
| core | 1,000 | list: built and first shown, core | 0.82, 0.88, 0.80, 0.86, 0.82 | **0.82** | 3.7 to 3.9 |
| core | 1,000 | list: built and first shown, Swift | 2.27, 2.23, 2.18, 2.24, 2.25 | **2.24** | 3.7 to 3.9 |
| core | 1,000 | search "a", core | 0.04, 0.04, 0.04, 0.04, 0.05 | **0.04** | 3.7 to 3.9 |
| core | 1,000 | search "a", Swift | 2.01, 1.61, 2.02, 1.64, 2.04 | **2.01** | 3.7 to 3.9 |
| core | 1,000 | search "amber", core | 0.02, 0.02, 0.02, 0.02, 0.02 | **0.02** | 3.7 to 3.9 |
| core | 1,000 | search "amber", Swift | 1.70, 1.63, 1.66, 1.79, 1.66 | **1.66** | 3.7 to 3.9 |
| core | 1,000 | search "mail", core | 0.04, 0.05, 0.04, 0.04, 0.04 | **0.04** | 3.7 to 3.9 |
| core | 1,000 | search "mail", Swift | 1.96, 2.08, 1.98, 2.07, 1.92 | **1.98** | 3.7 to 3.9 |
| core | 10,000 | core: save all logins at once | 10080, 10160, 10085, 10084, 10009 | **10084** | 3.7 to 4.1 |
| core | 10,000 | core: unlock, both devices, code to both lists held | 10354, 10345, 10569, 11146, 10369 | **10369** | 3.7 to 4.1 |
| core | 10,000 | core: read the whole vault (reconcile) | 319, 312, 317, 333, 309 | **317** | 3.7 to 4.1 |
| core | 10,000 | list: built and first shown, core | 9.86, 9.78, 9.96, 12, 9.85 | **9.86** | 3.7 to 4.1 |
| core | 10,000 | list: built and first shown, Swift | 25, 25, 25, 33, 26 | **25** | 3.7 to 4.1 |
| core | 10,000 | search "a", core | 0.48, 0.45, 0.48, 0.61, 0.36 | **0.48** | 3.7 to 4.1 |
| core | 10,000 | search "a", Swift | 22, 22, 22, 25, 24 | **22** | 3.7 to 4.1 |
| core | 10,000 | search "amber", core | 0.14, 0.14, 0.14, 0.25, 0.14 | **0.14** | 3.7 to 4.1 |
| core | 10,000 | search "amber", Swift | 18, 16, 18, 16, 15 | **16** | 3.7 to 4.1 |
| core | 10,000 | search "mail", core | 0.43, 0.35, 0.43, 0.36, 0.36 | **0.36** | 3.7 to 4.1 |
| core | 10,000 | search "mail", Swift | 22, 22, 22, 21, 20 | **22** | 3.7 to 4.1 |

"Unlock, both devices" is two devices' work in one process, so it is not comparable with the app's unlock, which waits for one.

## Core-level: sync over Bonjour

| Part | Logins | Measurement | Runs (ms) | Median | Load |
|---|---|---|---|---|---|
| bonjour | 1,000 | Bonjour: host starts to linked | 1000, 1037, 992, 1068, 1054 | **1037** | 2.7 to 3.3 |
| bonjour | 1,000 | Bonjour: host starts to all logins on the other device | 3084, 1635, 1585, 1852, 1658 | **1658** | 2.7 to 3.3 |
| bonjour | 1,000 | Bonjour: one save to the other device, link open | 300, 296, 303, 295, 294 | **296** | 2.7 to 3.3 |
| bonjour | 10,000 | Bonjour: host starts to linked | 1073, 1084, 1060, 1049, 1024 | **1060** | 2.8 to 6.5 |
| bonjour | 10,000 | Bonjour: host starts to all logins on the other device | 12190, 12277, 13389, 12885, 13286 | **12885** | 2.8 to 6.5 |
| bonjour | 10,000 | Bonjour: one save to the other device, link open | 1677, 1701, 1748, 1743, 1762 | **1743** | 2.8 to 6.5 |

## Core-level: sync over tailcat

| Part | Logins | Measurement | Runs (ms) | Median | Load |
|---|---|---|---|---|---|
| tailcat | 1,000 | tailcat: a device's node started, first time | 20, 12, 14, 20, 13 | **14** | 3.9 to 4.0 |
| tailcat | 1,000 | tailcat: the other device's | 3.80, 3.13, 4.80, 5.42, 3.49 | **3.80** | 3.9 to 4.0 |
| tailcat | 1,000 | tailcat: host starts to linked | 73, 88, 111, 81 (4 runs) | **84** | 3.9 to 4.0 |
| tailcat | 1,000 | tailcat: host starts to all logins on the other device | 669, 2102, 2132, 2110 (4 runs) | **2106** | 3.9 to 4.0 |
| tailcat | 1,000 | tailcat: one save to the other device, link open | 309, 307, 318, 305 (4 runs) | **308** | 3.9 to 4.0 |

| Part | Logins | Measurement | Runs (ms) | Median | Load |
|---|---|---|---|---|---|
| tailcat | 10,000 | tailcat: a device's node started, first time | 23, 12, 12, 12, 12 | **12** | 2.6 to 3.9 |
| tailcat | 10,000 | tailcat: the other device's | 4.18, 3.52, 2.55, 3.21, 3.44 | **3.44** | 2.6 to 3.9 |
| tailcat | 10,000 | tailcat: host starts to linked | 514, 487, 485, 490 (4 runs) | **488** | 2.6 to 3.9 |
| tailcat | 10,000 | tailcat: host starts to all logins on the other device | 11895, 11784, 11757, 11619 (4 runs) | **11771** | 2.6 to 3.9 |
| tailcat | 10,000 | tailcat: one save to the other device, link open | 1650, 1749, 1675, 1672 (4 runs) | **1673** | 2.6 to 3.9 |

**2 of 25 tailcat runs never linked** (1,000 run 1 above; 10,000 run 3 above): "linked over tailcat: not within 60 s", at a load of about 4 or less. The harness makes one dial round (`AutoSyncDialer.round()`), so one lost dial ends the run; the app repeats its rounds, so this does not show the app failing to link. Why the dial was lost is not known. Ten more runs at 1,000 with verbose logs, made to catch it, all linked:

| Part | Logins | Measurement | Runs (ms) | Median | Load |
|---|---|---|---|---|---|
| tailcat | 1,000 | tailcat: a device's node started, first time | 12, 13, 12, 11, 12, 12, 13, 14, 13, 13 (10 runs) | **13** | 3.2 to 4.0 |
| tailcat | 1,000 | tailcat: the other device's | 3.37, 3.40, 3.14, 3.14, 3.06, 3.53, 4.20, 4.01, 3.59, 3.94 (10 runs) | **3.46** | 3.2 to 4.0 |
| tailcat | 1,000 | tailcat: host starts to linked | 73, 72, 75, 77, 85, 76, 84, 78, 79, 72 (10 runs) | **76** | 3.2 to 4.0 |
| tailcat | 1,000 | tailcat: host starts to all logins on the other device | 2091, 668, 807, 2130, 690, 2103, 837, 819, 697, 795 (10 runs) | **813** | 3.2 to 4.0 |
| tailcat | 1,000 | tailcat: one save to the other device, link open | 322, 315, 321, 321, 298, 298, 299, 303, 324, 298 (10 runs) | **309** | 3.2 to 4.0 |

The first sync at 1,000 falls into two groups, about 0.7 to 0.8 s and about 2.1 s; the cause was not looked into. Compare the groups, not only the medians.

The 10,000 table above is a second batch. The first ran while other builds took the load up to 36, and is kept here for the record:

| Part | Logins | Measurement | Runs (ms) | Median | Load |
|---|---|---|---|---|---|
| tailcat | 10,000 | tailcat: a device's node started, first time | 12, 23, 14, 16, 17 | **16** | 4.0 to 35.9 |
| tailcat | 10,000 | tailcat: the other device's | 3.48, 4.64, 4.12, 3.90, 4.33 | **4.12** | 4.0 to 35.9 |
| tailcat | 10,000 | tailcat: host starts to linked | 513, 571, 491, 538, 633 | **538** | 4.0 to 35.9 |
| tailcat | 10,000 | tailcat: host starts to all logins on the other device | 12168, 15228, 12755, 15881, 22384 | **15228** | 4.0 to 35.9 |
| tailcat | 10,000 | tailcat: one save to the other device, link open | 1752, 1940, 2108, 2670, 3032 | **2108** | 4.0 to 35.9 |

## What each number covers

- **Launch** is from the kernel's start time of the process to the locked home drawn. The program is started directly, not by Finder.
  tailcat, iroh and automatic sync, which the real app starts beside its first screen, are off; keys are software keys, not the keychain and Secure Enclave.
- **Unlock 1** is the name entered until the code shows. **Unlock 2** is the other device answering the code (over loopback, approved at once) until the list shows. No user check and no person is in either.
- **List**: a vault this size shows letter tiles. The rows come when a letter, or All, is opened.
- **Search** is set as the search field's text; no keys are typed.
- **`list` and `search` lines ending "Swift"** are what the Release app runs: `VULTI_RUST` is NO in Release (`apple/Rust.xcconfig`), so the list and search there are Swift. The lines ending "core" are the Rust core's. A Blood core changes only the second kind unless the switch is turned on (`build.sh ... on`).
- **Core search** is a difference of two medians (a blank search first, so nothing is answered from the last question).
- **Sync**: both devices unlocked, no link; one holds all the logins, the other none. "Host starts to linked" includes finding it. Over tailcat the app also waits 1 s before its first dial (`Tailcat.headStart`); that is left out here.
- **tailcat** ran wholly on this Mac: the shipped library, a DERP and STUN relay of our own on 127.0.0.1 (`relay/`), test keys, no account, no public relay. Links went direct, so this is not the speed through a relay. The Blood tailcat must accept the same `derp_map_url` with `InsecureForTests` to be run this way.

## Isolation

The full proof (sources, binary, sandbox tried from inside) was made on build r2 before its first launch. The build measured, r4, uses the same `patch_app.py` and `isolate.sb`, both unchanged since before r2; only the driver, launcher and run script differ. r4's own binary was read only after its runs: none of `/Users/Shared/Vulti`, `org.vulti.shared`, `org.vulti.mac` in it, ad hoc signature, no team. `patch_app.py` stops if a text it replaces is missing.

| The owner's data | In this build | Does scripts/shots/patch.py cover it? |
|---|---|---|
| `~/Library/Application Support/Vulti` | `VaultStore.appSupport()` returns the test folder; the store's folder comes from `VULTI_BENCH_DIR`, and the app stops without it | the store, yes; `appSupport()` itself, no |
| `/Users/Shared/Vulti` | `setUpSharing()` is not called, and `SharedFolder.defaultRoot` is the test folder | the call, yes; the path, no |
| keychain and app groups | making a `KeychainStore` stops the process; app group and keychain group are nil; ad hoc signature, no entitlements, no team | partly: it uses other stores |
| browsers' native-messaging folders | no `BrowserService` is made; its `start()` and `ExtensionInstall.install()` stop the process; its folder is the test folder | the call, yes; the path, no |

Also: own bundle id `com.vulti.baselinetime` and name "Vulti Baseline"; Bonjour type `_vultibench._tcp`, so the owner's running Vulti is neither seen nor reached; no user check, notification, passkey list or login item; `VultiMacApp.init()` is removed, which would have copied the settings of `org.vulti.mac` into this app. 

**For the owner and for "Vulti Blood": `patch.py` does not touch that `init()`.** As read in `Mac/VultiMacApp.swift` (not tried), a build with any other bundle id will, at launch, bring a running `org.vulti.mac` app to the front and quit; otherwise it copies that app's settings and, if the SSH agent is on, sets itself to open at login. A Vulti Blood build should have this removed before its first launch.

Every process also runs under `isolate.sb`, which refuses all four places, `~/.ssh`, the keychain services and any address but this Mac's. Tried from inside: the folders gave "Operation not permitted", an outside address failed, loopback worked.
Built only in the scratch folder. The scripts take the app out of Launch Services after each build and batch; an r2 entry had come back once and was removed by hand. At the end none of mine is registered and no process of mine is alive.

**In the order it happened:** the first trial build (13:22 to 13:25) was launched before the lead's note naming the four places. The shared folder and native-messaging paths were then unpatched but nothing called them, and the sandbox did not yet refuse the native-messaging folders. At the last look, after all runs, the native-messaging folders and manifests still carried 22 Dec and `/Users/Shared/Vulti` 7 Dec. `~/Library/Application Support/Vulti` carried 25 Dec 11:33 then, and 26 Dec 14:01:30 when looked at again at 14:26. The owner's own Vulti was running throughout, and mine is refused that folder; what wrote there was not traced.

## The window that got stuck

Run r2 (trial, 10,000 logins, 13:32) stayed on the owner's screen until the lead killed it. Not a sync fault: its log has every step up to "search: cleared", and the next step was opening **All**. The Mac list draws every row at once (8,000 rows; 1,000 logins make 800 rows and take seconds), and the process was at 100% CPU for minutes. It had not finished when killed. "Syncing with your other device…" showed because the test's other device answers the code and never syncs.
My driver made it worse: the window floated above everything, took no clicks, and had a 15-minute limit.

Now the app ends itself after 40 s (60 s at 10,000) from a second thread, the launcher kills it 5 s later, `run.sh` kills it on any exit and will not start while an earlier one is alive, and the window is an ordinary one. Tested: over the limit, `run.sh` stopped, launcher killed with -9; nothing was left alive in any. All is opened at 1,000 only.

**A finding for the app itself:** opening All in a 10,000-login vault blocks the Mac app for minutes. The baseline has this; it is not a Blood matter.

## To repeat on another build

Run from `reports/handoff/mac/`, full paths for WORKTREE and OUT.

    baseline-time/build.sh WORKTREE OUT [on]     # OUT: a new folder under one named baseline-time
    LIMIT=120 baseline-time/run.sh OUT prepare   # makes the two test vaults, once
    LIMIT=60 baseline-time/run.sh OUT app core bonjour tailcat
    python3 baseline-time/summary.py OUT/results.tsv

For the Blood build: `APP_NAME="Vulti Blood" BUNDLE_ID=org.vulti.blood` before `build.sh`. `WORKTREE/bindings/ios` holds the libraries under the app's own names; without `CVultiNet` iroh is left out (that path is not tried yet). `RUNS`, `SIZES`, `LOADMAX` and `WAIT` are at the top of `run.sh`. Compare only runs made at a like load.
`prepare` has not been run since the time limits came in: r4 used r2's vaults, copied. If 120 s is too short for 10,000 it says so and stops. The raw results are in `baseline-time/results/`.

## Not measured

- iroh, which the shipped app races against tailcat: it needs its public relays. The harness has it off.
- tailcat through a relay, or between two networks: needs a public relay or a second machine.
- The app with keychain, Secure Enclave and user check: that would be the owner's identity.
- Sync as seen on the screen: only the engines were timed.
- All at 10,000 logins: see above.
- The UI with the Rust list and search switched on (`build.sh ... on`): not built, so that option is untried.
- A visible window at 10,000 logins.
