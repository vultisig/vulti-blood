# First Mac build, attempt 2: the whole first-vault path works on the Blood core

2026-12-26, Apple M5 Max, Xcode 27.2. App `3f6bfc16`; branch `vulti-wip/first-mac-build-a2` (local, not pushed). Go tailcat, no iroh.

- **The path is walked to its end:** launch, name, create, save, lock, unlock, add a login, the list, a second test device paired over Bonjour, and logins added and changed on each device arriving on the other. **No trap and no wrong result.**
- **It is a probe build that was walked,** not the branch's own app: a copy with software keys in files, a test folder and a sandbox. The branch's own app has not been launched (see "Not done").
- **Two things needed mending:** the fork compiler refuses one function of the library, and one Swift line did not compile.
- **Same as Rust:** six scripts (add items, edit and delete, reopen, Get, decoy, wrong picture) run on both cores show the same screens. A Rust device and a Blood device pair and sync with each other.
- **Speed at 10,000 logins:** unlock 5.4 s with Rust, **2.5 s** with Blood; first sync over Bonjour 11.8 s and **8.2 s**.
- **Size,** `strip -x`: app 57,768,072 to **42,898,197** bytes, main executable 44,261,656 to **31,000,344**.

## For the cloud session

| # | What | State |
|---|---|---|
| 1 | **The fork `0.0.23 (#a6b7e1c4)` refuses `mac/sharing.blood`:** `[access] rejected view_escapes ... (vulti_mac:mac.sharing.status_of) at mac/sharing.blood:480:9`, "1 definition(s) refused". Stock 0.0.22 accepts it. The known regression, `upstream-issues-0.0.23/01` | **Yours to take.** Patched in the build copy only: `first-build-probe-2/sharing-0.0.23.patch`. The committed source is unchanged, so `drop-in.sh` fails with the fork until it is in |
| 2 | **The only Swift compile error,** one place, two messages: `vulti_ffi.swift:217:99: cannot convert value of type '[T]' to expected argument type '[String : String]'` and `217:106: cannot infer contextual base in reference to member 'init'`. The schema's `ranges` became a map | Mended in `mac/swift/App/Core.swift`, `generate.sh` run again. **Uncommitted in vulti-blood** |
| 3 | Traps | None in 44 logged probe runs. `log stream` for `vulti.blood` ran beside the Rust-Blood pairing only and showed nothing; that it would show a trap was not tried |
| 4 | Wrong results | None found |

The patch for 1 moves the loop over `m[0]` into a function of its own. Moving only the loop or its body was still refused.

```diff
-    let members: Vec<Seen> = []
-    if m[0] is .Some(list) {
-        if !list.is_array() { return .None }
-        let it = list.elems()
-        while it.next(list) is .Some(v) { members.push(seen_of(v)?) }
-    }
+    let members = seen_list(m[0])?
...
+fn seen_list(from_doc: Option<key_shares.sjson.Val>) -> Option<Vec<Seen>> {
+    let all: Vec<Seen> = []
+    if from_doc is .Some(list) {
+        if !list.is_array() { return .None }
+        let it = list.elems()
+        while it.next(list) is .Some(v) { all.push(seen_of(v)?) }
+    }
+    .Some(all)
+}
```

The change for 2, in `Core.swift` and the same line of `DropIn/vulti_ffi.swift`:

```diff
-        try VBMac.passwordHealth(entries: entries.map { .init(of: $0) }, now: now, ranges: ranges.map { .init(prefix: $0.key, reply: $0.value) },
+        try VBMac.passwordHealth(entries: entries.map { .init(of: $0) }, now: now, ranges: ranges,
```

**Library:** built in 14.9 s; 329 exports; 8,959,752 bytes, `strip -x` 7,632,896; sha256 `5ea0f8fd942d0152...`. `binding.py` counts 308 of 333 calls as Blood's. Attempt 1: 184 exports, 5,607,928 bytes.

## How far it got

Times are from the press to the next screen, inside the app, one run each. About 0.15 s of each is the driver's own wait.

| Stage | Reached | Time | What was checked |
|---|---|---|---|
| Launch | yes | 0.15 s to the first screen | Scan, Add vault |
| Name | yes | 0.16 s | typed twice in the app's fields |
| Create (one device) | yes | code 0.28 s; key hidden in a picture 5.8 s (1) | QR code under a passphrase, then a picture key |
| Save | yes | 0.33 s | the vault is saved only after both keys are read back |
| Lock | yes | 0.18 s | entries gone from memory's list, locked home shown |
| Unlock with the picture key | yes | 0.3 s | also after relaunch |
| Add a login | yes | 0.16 s | site, user name, password and notes as typed, also after relaunch |
| The list | yes | at once | Recent, letters, `www.` dropped |
| Pair a second device | yes | 1.0 s from the code read to both done | the second device holds both logins |
| Unlock with the second device | yes | 1.2 s | name typed as "Blood  Test ONE" still opens it |
| Sync | yes | an edit arrives in about 1 s | login added on each, password changed on B: right on both |

(1) Varies as much with Rust. Five runs each, load 1.7 to 2.4: Blood 2.4, 2.4, 2.6, 3.3, 4.8 s; Rust 1.7, 3.0, 4.0, 4.4, 5.6 s.

**Through the screens:** every button press and all typing, by the app's own accessibility tree from inside the process.

**Called directly:**
- Pictures of codes and keys went in through `scanImage`, which is what dropping an image calls. No camera.
- Saving a key image wrote the file without the Save dialog.
- Opening an entry, Settings, the add forms, search and sort were set by a hook after the first use of the + menu.
- No Touch ID, keychain or Secure Enclave. The relay was cut off, so pairing was local only.

## Sizes

Bytes, arm64, Release, unsigned, as in attempt 1. **The "code kept" build is no longer needed:** no call is missing, so no app code is dropped. `VULTI_RUST=YES` for Blood; the baseline is `NO`, and a `YES` baseline has not been built.

| `strip -x` | Baseline | Attempt 1, code kept | **Attempt 2** |
|---|---:|---:|---:|
| App, sum of files | 57,768,072 | 37,827,824 | **42,898,197** |
| Main executable | 44,261,656 | 28,450,216 | **31,000,344** |
| AutoFill executable | 9,229,520 | 5,100,912 | 7,621,152 |
| `vulti-mcp` | 96,040 | 96,040 | 96,040 |
| `vulti-native-host` | 76,400 | 76,400 | 76,400 |
| Safari executable | 78,792 | 78,792 | 78,792 |

| As built | Baseline | Attempt 1, code kept | **Attempt 2** |
|---|---:|---:|---:|
| App | 77,776,280 | 53,646,448 | 59,515,877 |
| Main executable | 60,966,216 | 42,352,856 | 45,302,888 |

| Main executable, link map (2) | Baseline | Attempt 1, code kept | **Attempt 2** |
|---|---:|---:|---:|
| tailcat (Go) | 15,205,868 | 15,205,868 | 15,205,868 |
| App's Swift | 8,590,875 | 8,265,613 | 8,337,868 |
| iroh | 6,994,527 | 0 | 0 |
| Core: Rust, or Blood | 6,198,003 | 2,714,005 | 4,446,488 |
| `vulti_ffi.swift` | 659,869 | 1,013,236 | 1,663,948 |
| All file-backed sections | 38,176,798 | 27,472,296 | 29,956,074 |

(2) Read before commit `4cbc952d`, which took 80 bytes off the stripped main executable. The Go tailcat is now half of it.

## Timings

`baseline-time/`'s scripts and vaults, five runs each. The 1-minute load was 1.4 to 3.0 before every run.

- **Rust** is the timing agent's own r4 build and vaults, copied and run again today so the load matches. Its published numbers (`baseline-times.md`, load 3 to 4) are close.
- **Blood** is the app's source at `3f6bfc16` with this branch's library and drop-in, on the same vaults, **which the Rust core wrote.**
- **Switch** is `VULTI_RUST`. Off: list and search in Swift, as the Release app today. On: in the core, as Vulti Blood is built.

Medians in ms:

| UI, state drawn | Rust, off | Blood, off | Blood, on |
|---|---:|---:|---:|
| 1,000: launch to home | 179 | 179 | 191 |
| 1,000: name to code | 65 | 48 | 50 |
| 1,000: code answered to list | 680 | 403 | 396 |
| **1,000: unlock, both parts** | 745 | 448 | **447** |
| 1,000: open one letter | 91 | 90 | 85 |
| 1,000: open All | 2978 | 3108 | 2992 |
| 1,000: search "a" / "amber" / "mail" | 112 / 127 / 129 | 111 / 115 / 136 | 111 / 112 / 129 |
| 1,000: lock | 190 | 401 | 409 |
| 10,000: launch to home | 177 | 181 | 179 |
| 10,000: name to code | 265 | 133 | 132 |
| 10,000: code answered to list | 5121 | 2398 | 2366 |
| **10,000: unlock, both parts** | 5378 | 2536 | **2496** |
| 10,000: open one letter (3) | 695 | 730 | 1365 |
| 10,000: search "a" / "amber" / "mail" | 129 / 147 / 154 | 143 / 135 / 155 | 126 / 133 / 138 |
| 10,000: lock | 96 | 68 | 83 |

(3) Unsteady: Blood off 629 to 2253, on 615 to 2265, Rust 628 to 703. The published Rust runs also reach 1.9 s when "settled". **Worth a look:** no Rust run today was slow to draw. Lock at 1,000 is unsteady too (Rust 190 to 435, Blood 234 to 485). All was not opened at 10,000.

| Engines only, no screens | Rust | Blood |
|---|---:|---:|
| 1,000: save all / unlock, both devices / read all | 1114 / 1010 / 40 | 516 / 425 / 4.8 |
| 10,000: save all / unlock, both devices / read all | 9739 / 9998 / 309 | 4474 / 4253 / 113 |
| 10,000: list built and shown, in the core | 9.5 | 8.2 |
| 10,000: search "a" / "amber" / "mail", in the core | 0.35 / 0.14 / 0.34 | **0.54** / 0.11 / **0.72** |
| Bonjour, 1,000: linked / all logins across / one save | 1050 / 1656 / 320 | 987 / 1432 / 165 |
| Bonjour, 10,000: linked / all logins across / one save | 1063 / 11779 / 1642 | 1053 / 8161 / 807 |
| tailcat (Go), 1,000: linked / all across / one save | 84 / 2106 / 308 (4) | 43 / 2078 / 164 |
| tailcat (Go), 10,000: linked / all across / one save | 488 / 11771 / 1673 (4) | 246 / 7450 / 804 |

(4) From `baseline-times.md`, at load 2.6 to 4.0; not run again today. It linked in 4 of 5 runs, Blood in 5 of 5. All on this Mac, direct, through a relay of our own.

Two searches in the core are slower than Rust, by under half a millisecond. Raw numbers: `first-build-probe-2/results/`.

## Parity: the 221 rows of `baseline-features.md`

| Result | Rows | Which |
|---|---:|---|
| Works | 35 | 3, 4, 8, 13, 14, 17, 22, 28, 29, 41, 44, 45, 50, 55, 58 to 61, 63, 68, 72, 75, 77, 96, 126, 128, 133, 135, 139, 140, 156, 161 to 163, 166 |
| Part of it tried, and that part is right | 24 | see below |
| Does nothing, the same with Rust | 1 | 5 |
| Trap | 0 | |
| Wrong | 0 | |
| Not tried | 161 | all others |

8, 14, 17, 128 and 133 were given a dropped image, not the camera. 28 ran without its device check.

| Row | What was tried | Left |
|---|---|---|
| 2 | the choices; one device picked | two and three devices |
| 12 | the mark shows | the probe forces software keys |
| 15 | the picture key | the QR and passphrase, at unlock |
| 19 | the other device goes to Scan by itself | the camera |
| 35 | Get "Test Bank" (a card): "None found", with Rust too | a card found |
| 38 | a found login's code says "Open the vault with your key to see it" | the code itself |
| 42 | one vault by its name, typed another way | two vaults |
| 47 | recently changed | the other orders |
| 54 | the pill shows | its other parts |
| 57 | "Linked to Test Mac B (local)" | direct, relay |
| 62 | Retire | restore |
| 67 | "Password history (1)" after an edit | opened |
| 89, 93 | added by hand, shown right | edit; from a code |
| 107 | an empty note goes | a note with text |
| 125 | picture, and QR with a passphrase, one device | two devices |
| 132, 134 | the pages and the banner show; "Not now" | the rest |
| 164 | two locked devices exchange records (log) | Get finding them |
| 165 | tailcat by the engines, on this Mac | the app, two networks |
| 208 | reused: 2 logins, 1 password | a weak password |
| 212 | opens, says "Nothing yet", with Rust too | an event shown |
| 213, 217 | the page and its rows show | the switches and links |

The one-time code was checked against a separate calculation: same six digits. 214 (iroh) is gone by decision.

**Row 5, a finding for the app, not for Blood:** after a second device joins a one-device vault, both devices offer "Make an emergency key". On the device that showed the code, **"Make key" (Picture) does nothing and says nothing,** with either core. In `makeSetupKey` (`Shared/UI/EmergencyModel.swift`) the picture case returns silently when no setup picture and no link is held. That this is the path taken was read, not traced; the QR form was not tried.

## Identity and isolation

The table of attempt 1 still holds, but for these:

| What | Where | Now |
|---|---|---|
| **Start-up looks for a running copy, brings it to the front and quits** | `Mac/VultiMacApp.swift`, `init()` | only for `org.vulti.blood`; the real app's id is not looked for (`4cbc952d`) |
| **Settings copied from the earlier app** | same | **removed** (`4cbc952d`) |
| **Opens at login** | `Mac/SshAgentService.swift`, `openAtLogin` | **does nothing**, ServiceManagement not linked (`4cbc952d`) |
| Bonjour type | `Shared/Core/Wire.swift`, `project.yml` | `_vultiblood._tcp` (`8e47a4c4`) |

- Before `4cbc952d` the branch looked for `org.vulti.blood.none`, nobody's id, so it would not have reached the real app; turning the SSH agent on would have registered a login item.
- **Checked in the built app:** no `SMAppService`, no `persistentDomain`, and neither `org.vulti.mac` nor `org.vulti.app` as text or as an inline constant. `EarlierMacApp` is left in the source, used only by the harness test.
- **`init()` was bypassed in every probe.** Attempt 1's `patch_app.py` removed it and `Baseline.guardRun()` took its place; attempt 2's has `Probe.guardRun()`.
- **Still shared with the real app: port 47823** (`Shared/Core/Tailnet.swift` 12). A running Vulti Blood could hold it and be reached in the real app's place. The probe used 47923. **Needs its own port before the branch's app runs beside the real one.** Not changed: not asked for.

## Commands

`first-build-probe-2/` holds everything below; its paths point at the scratch folder `S`, `/private/tmp/claude-501/s/599319929471/scratchpad/mac3/a2`.

```sh
. env.sh; mac/swift/drop-in.sh "$A2" --patch sharing-0.0.23.patch
regen.sh                         # generate.sh with VULTI_FFI_SWIFT, and the file copied into A2
build-app.sh LOG                 # the branch's app: Release, arm64, VULTI_RUST=YES, link map
sizes.sh "$S/dd/Build/Products/Release" "$S/sz3"
build.sh "$A2" "$S/pr"           # the probe; RUST=<baseline worktree> for the same probe on the Rust core
run.sh NAME VAULT SCRIPT A 60    # one device; pair.sh for two (PA=prr or PB=prr: that one on Rust)
bt.sh; harness.sh; timings.sh    # timing builds and runs; cmp.py for the medians
```

`baseline-time/build.sh` does not finish for a Blood build as it stands: it wants `libvulti_ffi.a`, the UniFFI header, and `IrohTest` without iroh. A link, the Blood header and a stub, all in scratch, got past it.

## State left behind

- **A2, not pushed:** `3c3aa203` the whole core dropped in, `4cbc952d` start-up and login item. No other app Swift changed. Worktree clean.
- **vulti-blood, uncommitted:** `mac/swift/App/Core.swift`, `mac/swift/DropIn/vulti_ffi.swift`, this file, `first-build-probe-2/`. `target/mac-arm64` is ignored build output.
- No process of mine is running and no build of mine is in Launch Services. Two settings files are left: `~/Library/Preferences/org.vulti.blood.plist` and `org.vulti.blood.second.plist`.

## Not done

- **The branch's own app was not launched.** Unsigned, it would write to the login keychain. It needs signing, or the owner's word.
- Keychain, Secure Enclave, Touch ID, camera, AutoFill, browsers, the agent helper, sharing with members, files, backup and restore, imports.
- Creating a vault with two or three devices at once; pairing through a relay or between two machines.
- A baseline build with `VULTI_RUST=YES`, for sizes and timings; an Intel build.
- The library's own tests on this build.
- The Blood tailcat: another agent's task, not in this build.
