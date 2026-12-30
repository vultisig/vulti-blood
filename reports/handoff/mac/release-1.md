# The first release build of the Mac app (rehearsal), queue 112

2026-12-30, 16:24 to 16:55 +04, the Mac session. Apple silicon, 18 cores, macOS 26.6, Xcode 27.2, node 24.22.1, the fork's Blood 0.0.23, toolkit `e83a66ea`. Branch `vulti-wip/release-apple` from `8a4197db`, seven commits more, last `67961c11`, in a scratch clone (SCRATCH/mac4/e112/vb), not pushed. This file is not committed.

**A rehearsal, for nobody.** The pinned compiler (`f26e8fb6`) and toolkit (`c17aed84`; entry 113's `63b83b6f`) are not in the clone on this Mac, so nothing was built with 0.0.27. **No built app was started**; nothing registered, signed with a certificate, notarized, uploaded, installed or pushed.

## Size

| Bytes | Release | Test build, same form | Test build, one program |
|---|--:|--:|--:|
| **.app, sum of files** | **18,734,908** (37 files) | 18,622,639 (34) | 16,525,060 (33) |
| Program `vulti-blood` | **51,952** | 52,240 | 13,943,728 |
| Library with the app and AutoFill's rules | **15,988,816** | 15,988,832 | none |
| `vulti-mcp`, `vulti-native-host` | 185,808, 169,200 | the same | the same |
| Safari extension | 366,777 | 366,865 | 366,865 |
| AutoFill extension | 112,317 | none: it needs a profile | none |
| .dmg | 11,767,091 | not made | not made |

- **The form is my choice, to be confirmed.** AutoFill needs the app as a library, so app and AutoFill share one library, and the core is in the bundle once.
- Without AutoFill, one program would be 2.1 MB smaller: as a release build it is 13,926,848 bytes, stripped and signed.

## (a) The test build, nothing set

Four things ended well at once: `helpers.sh`, `one/build.sh mac`, `plugins.sh`, `bundle.sh` in both forms. Two did not, and a third fault showed no error. All three are mended.

| What | Said | Cause, and mend |
|---|---|---|
| `app.sh --driver`, exit 1 | `NOT THE SAME no_driver.o +[VBAwake vbPairingDisplay:] 1 bodies, 0 in the one with the driver` | The class that keeps the display on while pairing is only in what ships. `same.py` now names that one method and does not count it: **no walk runs it**. The other 18,110 functions are the same |
| `screens-test.sh`, exit 1 | `KeyError: 'VultiAppGroup'` | `bundle.sh` writes the group only with a profile; the test was older |
| `one/build.sh`, no error | | The library lacked `VBAwake`, so the display could sleep while two devices pair. `link/clang` now takes it in |

After all changes the test build was made again. `links-test`, `exports-test`, `files-test` and `screens-test` pass (6 of 6 lines in the last). Walks and `blood test app` were not run.

## (b) `release/mac.sh`, by `sh release/build.sh mac OUT`

It gives `OUT/Vulti Blood.app`, `OUT/REHEARSAL-vulti-blood-27.0.1-mac-arm64-local.dmg`, `OUT/SHA256SUMS` and `OUT/sign/` (three files of entitlements, and `ORDER`: library, two helpers, Safari, AutoFill, the app).

- **As it lies in OUT the app cannot start**, by design: macOS loads the library only into a program of the same team, and `-` is no team. **So entry 114 cannot use this build**; it needs one signed with a team and two profiles.
- Info.plist is final. The owner's step adds two profiles and signatures, nothing else.
- **The entry's variables were not enough**: `VULTI_CHROME_ID=-` and `VULTI_EDGE_ID=-` are needed too.

What stood in the way, all mended:

| Found | Mend |
|---|---|
| `lib.sh` refuses the lab's team, which the entry asks for | allowed with `VB_REHEARSAL=1` alone |
| `build.sh` used `realpath -m`, which a Mac does not have | python3 |
| **`own.py` gave the browser extension the lab's host, not `VULTI_HOST_NAME`** | it asks `own-name.sh` |
| `plugins.sh` left AutoFill out without a profile | a release build has it, signed `-`, with its whole entitlements in `OUT/sign/` |
| The library's identifier got a number of codesign's own (first run, exit 64) | it is said: `org.vulti.blood.vulti-blood` |

Not claimed: `otpauth:` links and other apps' exports. Both wait for the owner's word.

## (c) The check

| | Needles | Exit |
|---|--:|--:|
| Release .app and .dmg, with `VB_REHEARSAL=1` | **0 of 47**, 0 faults | **0** |
| The same without `VB_REHEARSAL` | 1: the team `243DQ8379V`, in 5 files | 1 |
| `--must-find 10`, test bundle with the driver | 27 | 0 |
| `--must-find 10`, test bundle as it ships, library form | 11 | 0 |

- **The team is excused in a rehearsal only, and I wrote that exception.** Look at it before it lands: `lib.sh`, `check.py`.
- The first whole run ended 1: in the image's raw blocks the helpers' two allowed names have no file name. `check.py` now puts the image together without mounting it, wants each file of the .app (of 64 bytes or more) in it byte for byte, and searches the rest. An image with another build's .app beside it is refused (4 faults).
- **Two test doors of the toolkit were open in the release build.** `BLOOD_UI_TEST_PASTEBOARD=<name>` sends what a person copies to another pasteboard; `BLOOD_UI_HEADLESS_SCRIPT` plays made-up events in a run without a window. `workspace.sh` takes both out of a release build's copy. The better place is the toolkit.
- Added to `forbidden.tsv`: these two, `VULTI_NAME`, `VULTI_PORT`, `window FOLDER`, `/private/tmp/`; `drop.png` now for the Mac too.
- **The Lab ids**: there is no `AutoFillStatus.m` on this branch, and nothing in the Mac build compiles `TestGroup.h`. It has the guard all the same: compiled alone with `-DVB_RELEASE`, Lab id and team are gone (1 and 1 before, 0 and 0 after). The iPhone still compiles its half, with the team in it: the iOS agent's.
- **How the flag reaches the C**: `lib.sh`'s `vb_cflags` gives `-DVB_RELEASE` to each clang that the Mac's scripts start for `Awake.m`, `mac/ext/one/main.c`, `AutoFill.m`, `Safari.m`. Blood compiles the toolkit's C and gets no flag.

Still in the release build, and not needles:
- the toolkit's `BLOOD_UI_FRAMES` (adds frame times to a file it names), `_METAL_TRACE`, `_METAL_EARLY`, `_START`, `_CLIP_GUARD`, and the runtime's `BLOOD_…` variables;
- "an experiment" in the library and "Blood experiment" in both helpers, until `VULTI_REVIEWED=yes`;
- a "Test Pay" rule for `provider.vultipay.test` in the browser files, from the released extension.

## (d) Twice, from two clean checkouts

Commit `67961c11`, two clones, two folders with names of different length, an empty Blood cache each.

| SHA-256 | First | Second |
|---|---|---|
| **Program**, before signing | `7dc0854062c58ed30fac3b74d87ca6e0d1d661f57708f03cdda4052a61d930f9` | **the same** |
| Program, signed | `00f2a1a5cac9df96e66bf55553753712167a22df8625238d529c23e08bc3d00a` | `f6844c28d3b588f3cf8e9dfa843239c42169daa3dd2f86c9179aa0970992b641` |
| **Library**, before signing | `5c84369428394c9256a0c179597dab64f82a94f7ae687c35e953e1d5c37dd531` | `c551d735396c103c1eda65c0bbc38a3adec3aa4bcc08d924e7b9bed2d5bd5cb3` |
| Library, signed | `e2fe3806a06f67067a78b49cdae9939e484c5c1bfc9df2e9e2aa6bc6c65a4e3c` | `041577957951dc401d8ddb292a0622bbf148574d2d72f9afee621839744ad5ad` |
| **`vulti-mcp`**, signed | `3973c0b6293d07b1845efa8cec3b1cf21baee7265c6672c25208f52da397aaaa` | **the same** |
| **`vulti-native-host`**, signed | `ded13863f1fbd3639d5d4c12f6df6df64cfd810891f073c7a2d18162960fa25f` | **the same** |
| **Safari's program**, signed | `87a42424afa7322c39d6185e84521978a7f6be48c19820a0d794f5d6866f622d` | **the same** |
| **AutoFill's program**, signed | `2099dda8c7b264562bc52ac996fb2d8bdf3714e53b964c0de0fd65fdbe2efc65` | **the same** |
| .app as a tar, sorted, no times or owners | `53bad62cae6884483e5ef26302ea51edf1f3d583fdcc209f9f32e125c371f1f4` | `6fcb8c42fe83de8db0f9bbe1b7455eb0ea2dd6e2a7136462f91ebd7380a91a58` |
| .dmg | `551b9cf864e376be69f52d420ee1187c157445dba7a1da5994789e9504de82f9` | `61e3a0e87f4c6e6b6269733057f3d3392f783ff6453cba357f8bc38278a214f0` |

4 of the 37 files in the .app differ:

- **The library: Apple's linker, not our code.** The very same link command on the same kept files, 8 times, gave 4 different files. `_objc_msgSend` and `___objc_personality_v0` each have two slots in the table of outside addresses, both leading to the same function, and the linker picks one or the other. 1,050 bytes differ: the calls through those slots, the build's UUID and the signature. No switch of the linker that I tried stops it (`-flto=full`, `-u _objc_msgSend`).
- **`Assets.car`**: `actool` writes a new random name for each icon picture.
- **`CodeResources` and the signed program**: they hold the sums of the two above. Without its signature the program is the same.

The app as one program (`app.sh`, release kind) came out the same in both checkouts: `7d707274d474b9d492981f0510d12f8d337c9ba298a892bc47f7299cd54af66e`.

## Times

`nice -n 19`, `BLOOD_JOBS=4` (Apple's linker takes its own threads), beside other agents' heavy work. The standard library (7 s) was made once, before.

| | Seconds | Load, start to end |
|---|--:|---|
| Release, first checkout, empty cache | **123** (app 96, helpers 10, extensions 5, bundle 4, image 6) | 29 to 54 |
| Release, second checkout, empty cache | **102** (66, 12, 8, 5, 9) | 54 to 89 |
| Test: `app.sh --driver`, the first build of all | 84 | 12 to 14 |
| Test: library form | 65 | 25 to 45 |
| Test: helpers, extensions, bundle | 6, 5, 3 | 21 to 38 |

## (e) The owner's command. Written; run by nobody

After a real release build (pinned compiler, the owner's team, no `VB_REHEARSAL`) in OUT:

    sh release/owner/mac-sign.sh OUT "Developer ID Application: <name> (<team>)" vulti-notary <app>.provisionprofile <autofill>.provisionprofile

- It builds nothing. It copies the app to `OUT/signed/`, lays in the two profiles, signs in `ORDER` with Apple's time, makes the .dmg, sends it to Apple, waits and staples: `OUT/vulti-blood-27.0.1.dmg`.
- It refuses a rehearsal's folder, another team, and a profile for another id. **Only its shell syntax was checked.**
- Needed first: a Developer ID certificate; Developer ID profiles for `<id>` and `<id>.autofill` with the group `<team>.<id>.shared`; `xcrun notarytool store-credentials vulti-notary`.
- The .dmg is stapled, the .app in it is not: a first start with no network is not covered.

## To decide

1. The library form (AutoFill; 2.1 MB more; a library that differs from build to build) or one program and AutoFill another way.
2. Pin Xcode, node and LLVM's library (`BLOOD_LIBLLVM`), which `release/pins` does not name.
3. **On a Mac the compiler is checked by its version alone**: upstream's own 0.0.27 would pass as the pinned one.
4. `helpers.sh` takes only names that begin with "Vulti Blood".

## Not done, and what stays

- Not done: 0.0.27; any start of the app; walks and `blood test app`; `slow.sh` and `release/gate.sh`; the release scripts on Linux after these changes to `lib.sh`, `build.sh`, `check.py` and `workspace.sh`. Whether macOS noticed the new bundles was not asked, since that needs `lsregister`.
- **The installed Vulti Blood was running at 16:24 (pid 32932) and no longer at 16:53.** I sent it no signal, started none of my builds; its program file still has its time of 13:44. macOS wrote no crash report today, and the system log I searched does not say why it ended.
- Stays: SCRATCH/mac4/e112 (`d1` and `d2-another-folder` are the two builds, `logs/` the outputs).
