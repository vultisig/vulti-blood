# First Mac build, attempt 1: it builds, links, starts, and stops at the first missing call

2026-12-26, Apple M5 Max, macOS 26.6, Xcode 27.2. App `3f6bfc16`; `mac/` and `blood/` of vulti-blood `bd8049e7`.

- **Built: yes.** The whole Mac app (app, AutoFill, Safari extension, two helpers) compiles and links over the Blood core,
  with no Rust core and no iroh. **One compile error**, in the generated file, fixed in `App/binding.py`. No app Swift had to change for the swap.
- **Launched: yes, as a probe** (a throwaway copy: test folder, software keys, sandbox). The branch's own app was not launched.
- **How far:** as it is, the app stops while loading, before its first screen, at `newPqIdentitySeed`. With a test
  identity handed in and one check passed over, **the first screen draws**. Typing a vault name stops at `normalizeVaultName`.
- **Not reached:** a vault created, locked, unlocked, a login added, the list. The calls they need are not in Blood yet.
- **Size,** `strip -x`: app 57,768,072 to **35,603,808** bytes, main executable 44,261,656 to **26,422,712**.
  Both are too low: the compiler drops app code that follows a missing call. With that code kept: 37,827,824 and 28,450,216.

## Errors and fixes

| # | What | Fix |
|---|---|---|
| 1 | `vulti_ffi.swift:522`: "Keyword 'public' cannot be used as an identifier here" (and `:533`, its result). `GrantLogin` has a field named `public`; `binding.py` drops UniFFI's backticks | `binding.py` quotes names that Swift keeps for itself; `generate.sh` run again (three lines of `DropIn/vulti_ffi.swift` change) |
| 2 | Not an error of the build: `build.sh` puts `~/.blood/bin` first in `PATH`, so the installed 0.0.22 wins over the fork whatever `VB_BLOOD` says | Not changed. `HOME` pointed at a scratch folder whose `.blood/bin/blood` is a link to the fork |
| 3 | `generate.sh` looks for UniFFI's file at `../vultisig/vulti`, which is not there on this Mac | Not changed. `VULTI_FFI_SWIFT` set to the file of `3f6bfc16` |

After fix 1: 0 errors. The compiler's warnings were not compared with the baseline build's. No linker warning (deployment target 14.4 on both sides).

## The drop-in and the library

`drop-in.sh` ran first time, in 22 s (load high). It changed `apple/project.yml` (36 lines), `project.pbxproj` (72) and `bindings/swift/vulti_ffi.swift`,
and put a new `VultiFFI.xcframework` in the ignored `bindings/ios`.

| | |
|---|---|
| Compiler | the fork, `blood 0.0.23 (#a6b7e1c4)`; upstream 0.0.22 was not needed and not tried |
| Library | 5,607,928 bytes, `strip -x` 4,767,776, sha256 `c19c9827de645297...` |
| Exports | **184**, the same as the header |
| Calls | `binding.py` counts **180 of 333** answered. `status.md` says 167 of 294: a different count, not looked into |

## Sizes beside the baseline

Bytes, arm64, Release, unsigned, as `baseline-sizes.md`. Tailcat is the same Go library in all columns. The Blood builds have deployment target 14.4 (baseline 14.0).

| `strip -x` | Baseline, `RUST=NO` | Blood, `NO` | Blood, `YES` | Blood, `YES`, code kept (1) |
|---|---:|---:|---:|---:|
| App, sum of files | 57,768,072 | 35,839,072 | 35,603,808 | **37,827,824** |
| Main executable | 44,261,656 | 26,639,352 | 26,422,712 | **28,450,216** |
| AutoFill executable | 9,229,520 | 4,923,024 | 4,904,400 | 5,100,912 |
| `vulti-mcp` | 96,040 | 96,040 | 96,040 | 96,040 |
| `vulti-native-host` | 76,400 | 76,400 | 76,400 | 76,400 |
| Safari executable | 78,792 | 78,792 | 78,792 | 78,792 |

| As built | Baseline | Blood, `NO` | Blood, `YES` | Code kept (1) |
|---|---:|---:|---:|---:|
| App | 77,776,280 | 50,542,880 | 50,161,120 | 53,646,448 |
| Main executable | 60,966,216 | 39,517,816 | 39,159,416 | 42,352,856 |

| Main executable, link map | Baseline | Blood, `NO` | Blood, `YES` | Code kept (1) |
|---|---:|---:|---:|---:|
| tailcat (Go) | 15,205,868 | 15,205,868 | 15,205,868 | 15,205,868 |
| App's Swift | 8,590,875 | 6,507,324 | 6,298,011 | 8,265,613 |
| iroh | 6,994,527 | 0 | 0 | 0 |
| Core: Rust, or Blood | 6,198,003 | 2,714,021 | 2,714,021 | 2,714,005 |
| `vulti_ffi.swift` | 659,869 | 1,007,650 | 1,003,847 | 1,013,236 |
| All file-backed sections | 38,176,798 | 25,687,290 | 25,472,756 | 27,472,296 |

(1) A scratch build for the measurement only: a missing call is hidden from the optimizer, so the code after it stays. **The fairest column today.**

- **The core's row is not a comparison yet.** Blood's has 180 of 333 calls. It will grow.
- The Rust core alone is 6,545,180 (`baseline-sizes.md`: its standard library is counted under iroh in the main app).
- No baseline with `YES` was at hand, so the like-for-like settings are the two `NO` columns.
- `baseline-linkmap.py` got one line, the Blood library's group.

## How far it runs

The probe is the app's source at `3f6bfc16` with the timing agent's cuts (`baseline-time/patch_app.py`), the branch's Blood library and
drop-in, id `org.vulti.blood`, and a short driver. It ran under `baseline-time/isolate.sb`. Eight launches, each ended within its limit; none left running.
A trap is caught and ends the process, so no crash report or dialog appears.

| Run | Reached | Stopped at |
|---|---|---|
| as the app is | window up, loading | **`newPqIdentitySeed`** |
| test identity (2) | **first screen drawn**: Scan, Add vault | - |
| Add vault, a name typed | name screen drawn | **`normalizeVaultName`** |
| Add vault, submitted | - | **`normalizeVaultName`** |
| the name's check passed over | creating | **`VaultSlot.derive`** |
| the list's index asked for | - | **`entryIndex`** |
| an unlocked device's key memo made | - | **`QuickKeyMemo.init`** |
| calls that are there | 5 of 5 passwords made; title letter and site right | - |

(2) The seed is random test bytes, and the launch check that calls `ownIdentity` is skipped. In the app as it is, `ownIdentity` is the second stop.

### Missing calls in the order the app needs them

In bold: hit in a run (`entryIndex` and `QuickKeyMemo.init` called by the driver directly, as no vault can be opened). The rest is **read from the source, not run**.

| Step | Calls |
|---|---|
| Launch | **`newPqIdentitySeed`**, `ownIdentity` |
| Type a name | **`normalizeVaultName`** |
| Look for the vault | **`VaultSlot.derive`**, `VaultSlot.decoy`, `VaultSlot.tag` (`VaultSlot.open` when one is there) |
| Create, one device | `UnlockedVault.createDecoy`, `VaultLog.init`, `decoyEntry`, `UnlockedVault.sealEntry`, `VaultLog.add` |
| Save it | `decoyVaultSlot`, `VaultLog.toBytes`, `VaultSlot.seal` |
| Open it | `VaultLog.fromBytes`, `UnlockedVault.reconcile`, **`QuickKeyMemo.init`**, `VaultLog.summary`, `activityEvent`, `QuickStore.rebuild...` |
| Show the list | **`entryIndex`**, or `EntryIndex.init` and `EntryIndex.view` |
| Unlock with a second device | `qrWithVault`, `splitQr`, `SessionInitiator`, `SessionResponder`, `SecureSession` |

**Shortest way to a vault on screen:** the first seven rows, with one device and no pairing.

`missing` writes the call's name to standard error only, so `log stream --predicate 'subsystem == "vulti.blood"'` does not show it, against what `status.md` says.

## Identity

All in commit `88edc7db`, before the first build. `project.yml` and the Xcode project were edited together; a run of xcodegen in a copy gives the same project but for generated ids and the folder's name.
Paths are under `apple/` unless they start with `extension/`.

| What | Where (file:line) | Now |
|---|---|---|
| Product name | `project.yml` 35, 128; `project.pbxproj`; `Vulti.xcscheme` | `Vulti Blood` (module still `Vulti`) |
| Display name | `project.yml` 84, 463, 503; `Info.plist` 8 of `Mac`, `MacAutoFill`, `SafariExtension` | `Vulti Blood` |
| Bundle ids | `project.yml` 117, 480, 522, 542, 561; `project.pbxproj` | `org.vulti.blood`, `.autofill`, `.safari`, `.native-host`, `.mcp` |
| App group, keychain group | `project.yml` 113, 114, 464, 465, 504; the three `Info.plist`; `Mac/Vulti.entitlements` 11, 15; `MacAutoFill.entitlements` 11, 15; `SafariExtension.entitlements` 9 | `...org.vulti.blood.shared` |
| Keychain service names | `Shared/Core/MacShared.swift` 34, 35 | `org.vulti.blood`, `org.vulti.blood.shared` |
| Earlier app's id, whose settings are carried over and whose running copy takes the front | `Shared/Core/MacShared.swift` 15 | `org.vulti.blood.none`, nobody's |
| Application Support folder, with the browser, agent and SSH sockets and the extension copies | `Shared/Core/Storage.swift` 267; `Helpers/Relay.swift` 143 | `Vulti Blood` |
| `/Users/Shared/Vulti` | `Shared/Core/SharedFolder.swift` 34 | `/Users/Shared/Vulti Blood` |
| Browser registration | `Mac/BrowserService.swift` 55, 111 | **off**; were it called, it writes in the app's own folder |
| Native host's name | `Mac/BrowserService.swift` 13; `extension/background.js` 31 | `com.vulti.blood.host` |
| Helper and Safari ids checked by signature | `Mac/BrowserService.swift` 25, 27; `Mac/AgentService.swift` 11; `Shared/UI/BrowserExtensionViews.swift` 59 | `org.vulti.blood...` |
| `otpauth:` links | `project.yml`; `Mac/Info.plist` | **removed**: they stay the real app's |
| Folder of decrypted previews in the shared temporary folder, emptied at start | `Shared/UI/AppModel.swift` 3122 | `vulti-blood-preview` |
| Cached help page | `Shared/UI/HelpViews.swift` 854 | `vulti-blood-help.json` |
| Window, menu-bar item, list title | `Mac/VultiMacApp.swift` 36, 66; `Shared/UI/VaultViews.swift` 521 | `Vulti Blood` |
| Name in the agents' setup text | `Shared/Core/AgentMCP.swift` 270, 272, 276 | `vulti-blood` |
| Deployment target | `project.yml` 5; `project.pbxproj` | 14.4 |

Left as they are:

| What | Why it is safe, or not |
|---|---|
| Bonjour type `_vulti._tcp` (`Shared/Core/Wire.swift` 10, `project.yml` 91) | Told to leave it. **Not isolated:** on one network the experiment and the real app see each other's announcements. The probe used another type and had no network |
| Log subsystem `org.vulti.net` (`Shared/Core/Connection.swift` 450) | Log lines only |
| `PhoneShared` names (`Shared/Core/SharedContainer.swift` 18 to 22) | Used on the iPhone only; the Mac's notification name comes from its own app group (430) |
| Document types, credential-exchange activity (`project.yml` 94, 101) | "Open With" shows it under its own name, never as the default |
| The browser extension's fixed id (`extension/manifest.json` 13) | Nothing loads it by itself. Loaded by hand it would take the real extension's place: **do not load it** |
| Translated texts ("Quit Vulti"), the logo's name | Text only |
| iPhone, Watch and harness targets | Not built. `Harness/RenamedAppTest.swift` checks the old names and would fail |

Shown in the built app: its five ids and three app groups are the new ones, and no `org.vulti.app`, `org.vulti.mac` or `org.vulti.shared` string is in the main executable.

**Before the branch's own app is launched:** it is unsigned here, so it has no groups, and it would use the login keychain (under its own service name).
Its Bonjour type also needs an answer. The probe avoids both.

## Commands

`B` vulti-blood, `W` the worktree, `S` `/private/tmp/claude-501/s/599319929471/scratchpad/mac3/first`.

```sh
git -C /Users/dev/Dev/Vulti/vulti worktree add -b vulti-wip/first-mac-build "$W" 3f6bfc16e1a3f8523e2858d2e237a0acfd4f8ab8
cp -R .../worktrees/mac/baseline/bindings/ios/CTailcat.xcframework "$W/bindings/ios/"
cp -R .../mac3/blood-core/std-store "$S/std-store"      # built with this same compiler by the library agent
ln -s /Users/dev/Dev/Vulti/blood-out/all-0.0.23/blood "$S/home/.blood/bin/blood"
export VB_BLOOD=0.0.23 BLOOD_STD_STORE="$S/std-store" BLOOD_CACHE_DIR="$S/cache" BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 \
  BLOOD_LIBLLVM=/opt/homebrew/opt/llvm@22/lib/libLLVM-22.dylib MACOSX_DEPLOYMENT_TARGET=14.4; unset BLOOD_DB
HOME="$S/home" "$B/mac/swift/drop-in.sh" "$W"
python3 "$S/identity.py"
VULTI_FFI_SWIFT="$S/uniffi.swift" sh "$B/mac/swift/generate.sh"; cp "$B/mac/swift/DropIn/vulti_ffi.swift" "$W/bindings/swift/"
xcodebuild -project "$W/apple/Vulti.xcodeproj" -scheme Vulti -configuration Release -destination 'generic/platform=macOS' \
  -derivedDataPath "$S/dd" -jobs 6 -disableAutomaticPackageResolution ARCHS=arm64 ONLY_ACTIVE_ARCH=NO VULTI_RUST=YES \
  CODE_SIGNING_ALLOWED=NO LD_GENERATE_MAP_FILE=YES build
"$S/sizes.sh" "$S/dd/Build/Products/Release" "$S/sz-yes"
python3 "$B/reports/handoff/mac/baseline-linkmap.py" "<...>/Vulti Blood-LinkMap-normal-arm64.txt"
"$S/probe/build.sh"; "$S/probe/run.sh" pure look type create find list device settings
```

The probe's driver, scripts, logs and pictures are in `$S/probe`, `$S/runs` and `$S/shots`: scratch, not kept in git.

## State left behind

- Branch `vulti-wip/first-mac-build`, three local commits, **not pushed**: `504bf6a1` drop-in, `88edc7db` identity, `d21779db` the quoted name and `productName`.
- vulti-blood, uncommitted: `mac/swift/App/binding.py`, `mac/swift/DropIn/vulti_ffi.swift`, `reports/handoff/mac/baseline-linkmap.py`, this file. `target/mac-arm64` is ignored build output.
- All builds are out of Launch Services. The probe left one settings file, `~/Library/Preferences/org.vulti.blood.plist`.

## Not done

- No vault created, locked or unlocked, no login saved, no list shown: see above.
- No timings. No signed build. No launch of the branch's own app. No Intel build. No upstream 0.0.22 build.
- The library's own tests (`mac/blood-ffi/test.c`, the differential, the residue check) were not run on this build.
- The Blood tailcat is not in; the Go one is.
- "NEVER COMPILED" in the headers of `Core.swift`, `binding.py`, `drop-in.sh` and `README.md` is out of date; left for their author.
