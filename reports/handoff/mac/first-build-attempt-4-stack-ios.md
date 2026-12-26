# Attempt 4, steps 4 and 5: the Rust stack, and iOS

2026-12-26, Apple silicon, macOS (Darwin 25.6), rustc 1.100.0, Xcode 27.2 (27B52). `vulti-blood` at `0c288452`, Rust core at `3f6bfc16`, Blood `0.0.23 (#a6b7e1c4)` (the fork).
Test keys made in each run; offsets, lengths and counts only. No cryptography changed on any branch. Patches were applied with `git apply` in one scratch worktree, removed since.

- **Row 4 of `blood-core-mac.md` was the scanner's own copy.** With the mended scanner nothing is left; with the old one, on the same core, the same two pieces come back at the same places.
- **Row 4 was also measured on the core WITHOUT the patch**, though it says "with the patch". Its text needs a correction.
- **Both patches do on the Mac what sections 7 to 9 say**, in dev and in release.
- **iOS has no system roots for Blood, as draft 11 says.** The error, seen: `Error.Io { fault: macos keychain: Function not implemented }`.
- **`ChainJudge.swift` compiles unchanged** for macOS, the simulator and iPhone, and Apple's judge gives all seven expected answers on the Mac. `judge-mac.swift` needs one line mended first.

## Decide or mend

| # | What | Where |
|---|---|---|
| 1 | `judge-mac.sh` stops at a compile error. Line 9: `Int32(TC_OK.rawValue)` becomes `Int32(TC_OK)` | `checks/net/libtailcat/judge-mac.swift` |
| 2 | Row 4 and the last lines of section 4: "with the patch" is wrong, and it was the scanner | `reports/handoff/mac/blood-core-mac.md` |
| 3 | The floor of 17.4 is set in five places, two of them outside `apple/` (list below) | experiment branch |
| 4 | Draft 11 can take the observed error. It was seen with the fork, not with upstream's binary, and `dev` was not tried | `reports/fork/upstream-issues-0.0.23/` |

## 4. The Rust stack

### Row 4: the scanner

`harness-nonce-residue/core`, release (LTO), 20 keys, its `vulti-core` pointed at the scratch tree by path. "Old" is the scanner of `5452d5b2`, which the first Mac run used; "mended" is today's (`5c8e3db0`), which makes the key on another thread and reads it after the run.

Left after `Passkey::assert` and a 16 KiB `zeroize_stack` (the last two blocks):

| core | old scanner | mended scanner |
|---|---|---|
| no patch | key, 8 bytes at 135 below the call and 8 bytes at 127, 20 of 20 | **nothing** |
| `vulti-stack.patch` | the same two places, 19 or 20 of 20 | **nothing** |
| both patches | nothing | **nothing** |

After `Passkey::assert` alone, passkey dropped:

| core | old scanner | mended scanner |
|---|---|---|
| no patch | whole nonce at 1,103 and 1,439; whole 1/nonce at 2,279; generator K and V whole; 8-byte pieces of the key in 8 places | the same nonce, 1/nonce, K and V; **no piece of the key** |
| `vulti-stack.patch` | 8-byte pieces of the key in 8 places, 127 to 711 below; no nonce | **nothing** |
| both patches | 8-byte pieces of the key in 5 places, 607 to 695 below; no nonce | **nothing** |

- So the key pieces follow the scanner, not the core. In one key of 20 a run was 9 bytes long; I did not look into it (a neighbouring byte that happens to match would do it).
- **Why "with the patch" was wrong:** that run's `Cargo.lock` and `cargo-src.toml` took `vulti-core` from git at `3f6bfc16`, unpatched. Its output still has the whole nonce, and its offsets are those of my "no patch" row. The other statement there, that `nonce_wipe` passes with the patch, was made on a patched tree and holds.
- Row 4 names one piece (135). There were two (127 as well).
- `reconcile` and `resolve`, 12 rows and the control: nothing, in all six runs.
- The search works in these programs: a bare P-384 `SigningKey::sign` leaves the whole nonce, 20 of 20.

### `nonce_wipe` and `key_wipe`

`cargo test --offline --locked -p vulti-core --test ...`, five runs each; every run of a cell gave the same result.

| | no patch, dev | no patch, release | one patch, dev | one patch, release | both, dev | both, release |
|---|---|---|---|---|---|---|
| `nonce_wipe`, 3 tests | 2 fail | 2 fail | 3 pass | 3 pass | 3 pass | 3 pass |
| `key_wipe`, 6 tests | 4 fail | 3 fail | 4 fail | 3 fail | **6 pass** | **6 pass** |

- The controls (`it_would_be_seen`) pass everywhere, so the dev control that failed on the Mac before is mended.
- Failing in `key_wipe` without the second patch: `a_registration_leaves_no_key`, `a_signature_share_leaves_no_share`, `a_co_signature_leaves_no_share`; in dev also `a_new_passkey_leaves_no_key`.
  `a_commitment_leaves_no_share` never fails, as section 9 says of its machines.
- Places found, without the second patch: 50 for each of the two share tests; for the others 11 (release), 125 and 8 (dev). `nonce_wipe` without a patch: 62 and 25 in release, 9 and 0 in dev (as bytes, as limbs).

### The whole of vulti-core, both patches

`cargo test --no-fail-fast`, once each, passed / failed / ignored:

| | Mac | Linux (section 9) |
|---|---|---|
| release | 653 / 0 / 8 | 649 / 0 / 8 |
| dev | 645 / 1 / 15 | 640 / 2 / 15 |

The dev failure is `protocol_wipes`: `the_allocator_sees_a_secret_that_is_freed_and_one_that_is_wiped`. It fails the same way here without any patch, 3 of 3. The other one that fails on Linux passes here.

**Not run:** `fix`, by `tools/fix.sh` (only asked for if key bytes were still there); timings (the load was 6 to 44); iPhone.

## 5. iOS

### What upstream's roots say

`checks/net/tls/roots-probe/run.sh` is there. As the control it ran as it is; for the simulator I ran its own commands by hand, because it spawns in `booted` and another simulator that is not mine was already on. Mine: iPhone 17e, iOS 27.2 (24B8117), shut down after. The Claude app's simulator panel booted that device again at 20:24:39; I left it on, as that is not mine.

| Where | Says |
|---|---|
| this Mac (`host`) | `156 roots` |
| simulator, `ios-sim-arm64`, minimum 17.4, twice | `Error.Io { fault: macos keychain: Function not implemented }` |

- "Function not implemented" is the text of `ENOSYS`. The word "ENOSYS" itself does not appear.
- `darwin_system_trust_roots` can fail so in two places. It is the second, by inference: `std.os.target() is .MacOs` is **true** in the simulator (RAN), so the first check lets it through, and `dlsym` lacks two of the names it needs (RAN, below).
- Compiler: the fork. `std/sys/tls_roots.blood`, `std/sys/darwin_tls_roots.blood` and `pkg/tls` are the same there as at upstream's `f3fc22cb` (v0.0.23), by `git diff`. **Not tried:** upstream's own binary, `dev`, a phone.
- No network: the locked `tls` package (`blake3:0fc3519b…`) was in an earlier agent's cache.

### The two header checks (iPhoneOS 27.2 and iPhoneSimulator 27.2 SDKs, the same in both)

| | In the headers | `dlsym` in the simulator |
|---|---|---|
| `SecTrustSettingsCopyCertificates` | **absent**: there is no `SecTrustSettings.h`. `error: use of undeclared identifier 'SecTrustSettingsCopyCertificates'` | absent |
| `SecTrustSettingsCopyTrustSettings` | absent, the same missing header | absent |
| `SecTrustEvaluateWithError` | **present**, `SecTrust.h:426-427`: `API_AVAILABLE(macos(10.14), ios(12.0), tvos(12.0), watchos(5.0));` | present |

For draft 11's "iOS has no public call that lists the system's roots", Apple says it in `SecTrust.h`, at `SecTrustCopyAnchorCertificates` (`__OSX_AVAILABLE_STARTING(__MAC_10_3, __IPHONE_NA)`): "This function is not available on iOS".

### `ChainJudge.swift`

`swiftc -typecheck` with the app's `tailcat.h` and `tailcat_judge.h` in one module, no change to the file:

| Target | Swift 5 mode | Swift 6 mode |
|---|---|---|
| `arm64-apple-macos14.4` | 0 errors, 0 warnings | 0 errors, 1 warning |
| `arm64-apple-ios17.4-simulator` | 0, 0 | 0, 1 |
| `arm64-apple-ios17.4` | 0, 0 | 0, 1 |

The warning, line 15: `'init(validatingUTF8:)' is deprecated: replaced by 'String.init(validatingCString:)'`.

### `judge-mac.sh`

The library: `build.sh`, unmodified, 25 functions, 3,389,120 bytes. `mac.sh` was not run (step 2, the other agent's); `region.json` is the one an earlier `mac.sh` left (region 301).

1. As it is, it stops before any network: `main.swift:9:29: error: value of type 'Int' has no member 'rawValue'`.
2. With that one line mended in a scratch copy, **run once**, against one public relay:

| | Wanted | Got |
|---|---|---|
| roots read by Blood | true | true |
| a judge that says no | false | false |
| Apple's judge | true | true |
| the relay's chain, its own host | yes | yes |
| the same, another host | no | no |
| signed by itself, for the relay's name | no | no |
| the relay's chain and one that is no certificate | no | no |

During the second row the library says twice: `tailcat: the app's judge did not say yes to the relay's certificate`.

### The library for iOS (built and linked, never run)

| | |
|---|---|
| `build.sh ... --target ios-arm64` | 25 functions, 3,417,824 bytes |
| `build.sh ... --target ios-sim-arm64` | 25 functions, 3,386,248 bytes |
| linked with `ChainJudge.swift` and the mended `judge-mac.swift`, 17.4, both | no error, no warning |
| the same with 17.0 | links, with `was built for newer 'iOS' version (17.4) than being linked (17.0)`: another reason for the floor |

**Not run:** Apple's judge or tailcat on iOS, in a simulator or on a phone.

### The floor of 17.4: edits for the lead (nothing was edited)

At `8e3283f7`:

| File, line | Old | New |
|---|---|---|
| `apple/project.yml:6` | `    iOS: "17.0"` | `    iOS: "17.4"` |
| `apple/Vulti.xcodeproj/project.pbxproj:2846` | `IPHONEOS_DEPLOYMENT_TARGET = 17.0;` | `IPHONEOS_DEPLOYMENT_TARGET = 17.4;` |
| `apple/Vulti.xcodeproj/project.pbxproj:3053` | the same | the same |
| `scripts/build-vulti-net.sh:29` | `IPHONEOS_DEPLOYMENT_TARGET=17.0` | `IPHONEOS_DEPLOYMENT_TARGET=17.4` |
| `scripts/shots/project.yml:6` | `    iOS: "17.0"` | `    iOS: "17.4"` |

- The two in `project.pbxproj` come from `project.yml`: `cd apple && xcodegen generate` writes them.
- The last two are outside `apple/`. `build-vulti-net.sh` is not needed for 17.4 to work (a library for 17.0 links into 17.4), but its comment says it follows `project.yml`. The same line still has `MACOSX_DEPLOYMENT_TARGET=14.0`, while `project.yml` says 14.4.
- Texts that say "iOS 17+", if the floor ever leaves the experiment: `README.md:19`, `apple/README.md:4, 16-18`, `docs/PQ-HYBRID.md:82`, `site/docs.html:466`, `site/help.json:961`, `site/index.html:589`.

## Commands

```sh
N=<scratch worktree of 3f6bfc16, both patches by git apply>
cargo test --manifest-path $N/Cargo.toml --offline --locked -j 6 -p vulti-core --test nonce_wipe [--release]    # and key_wipe
git -C $N apply --include='crates/vulti-core/src/*' vulti-stack.patch       # one patch: sources of 3f6bfc16 put back first, tests kept
(cd core && cargo run --offline --release)                                  # a copy, vulti-core = { path = "$N/crates/vulti-core" }
BLOOD_OFFLINE=1 checks/net/tls/roots-probe/run.sh SCRATCH host
xcrun simctl spawn <udid> SCRATCH/probe
BLOOD_OFFLINE=1 checks/net/libtailcat/build.sh $H OUT && checks/net/libtailcat/judge-mac.sh $H OUT    # region.json in OUT; line 9 mended
```

Scripts and logs: `/private/tmp/claude-501/s/599319929471/scratchpad/mac3/a4b/` (`step4.sh`, `step4.log`, `out/`, `judge.log`).

## Draft 11 again, with upstream's compilers (2026-12-26, 21:01 +04)

**The error is upstream's, not the fork's.** Upstream's v0.0.23 and today's `dev` both say, in the simulator, character for character what the fork says. This settles item 4 of "Decide or mend"
and "Not tried: upstream's own binary, `dev`" in section 5, with one limit: **both compilers are upstream's sources built on this Mac, not upstream's released binary**, which was not downloaded.

| Compiler | How obtained | `blood --version` | Simulator, twice each | This Mac (`host`), once |
|---|---|---|---|---|
| upstream v0.0.23, `f3fc22cb0beab5bef698feaf274a7d472deb61af` | tag built here, seed: upstream's installed 0.0.22 | `blood 0.0.23 (#219fa5d2, store vintage #ce5d0f30)` | `Error.Io { fault: macos keychain: Function not implemented }` | `156 roots` |
| upstream `dev`, `47d6856c32a088c94782e2d887c578ad8e3791b3` (2026-12-26 16:06 UTC) | branch tip built here, seed: the v0.0.23 above | `blood 0.0.23 (store vintage #ce5d0f30)` | `Error.Io { fault: macos keychain: Function not implemented }` | `156 roots` |
| the fork, for comparison: attempt 4's probe, not rebuilt | above | `blood 0.0.23 (#a6b7e1c4, store vintage #ce5d0f30)` | the same text, once | not run again (`156 roots` above) |

- Simulator: iPhone 17, iOS 27.2 (24B8117), `ios-sim-arm64`, minimum 17.4. I booted it and shut it down; the two already on were left alone. As before, `run.sh`'s own commands by hand, with a device id in place of `booted`. The Mac control is `run.sh` as it is.
- `dev` still calls itself 0.0.23 and prints no `#` hash, so the commit is what names it.
- `std/sys/darwin_tls_roots.blood` is the same in `dev` as in v0.0.23, by `git diff`. `std/sys/tls_roots.blood` differs only for POSIX bundle files (an empty one is now skipped) and in comments.
- With `dev`, the compiler and `std` are `dev`'s, but the `tls` package is the one `package.lock` pins, v0.0.23's. In `dev` that package differs only in `test_caps` and tests.
- The packages came from attempt 4's cache; no `blood pkg fetch`. A first try stopped at `run blood pkg fetch`, because my copy of that cache lacked its dot-files.
- Release builds, back end Apple's clang (`BLOOD_RELEASE_CC=clang`). sha256 of the compilers: v0.0.23 `44e727f0ca0e577af845b03cf3e4588a09996bd953fff8ca28cf323d2d3ed7e4`, `dev` `8799851126bb19647fd17b21ada5045f986f9e21c6d79019154d7ea0ffe41aea`.
- Not run: upstream's released binary, a phone, the compilers' own tests.

```sh
git -C blood-fork fetch upstream --tags && git -C blood-fork fetch upstream dev
git -C blood-fork worktree add --detach ../blood-fork-wt/upstream-0.0.23 v0.0.23          # and upstream-dev at upstream/dev
# in each worktree; BLOOD_STD_STORE and BLOOD_DB unset, BLOOD_OFFLINE=1, BLOOD_TOOLCHAIN_AUTO=0, BLOOD_RELEASE_CC=clang, a cache for each compiler
BLOOD_CACHE_DIR=<seed cache> <seed>/blood build --release blood.drive.main -o <blood-out/NAME>/blood
BLOOD_CACHE_DIR=<cache> <blood-out/NAME>/blood build --std-store <blood-out/NAME>/std-store
# the probe, with that blood first in the PATH, its BLOOD_STD_STORE and its cache
checks/net/tls/roots-probe/run.sh SCRATCH host
blood build rootsprobe --release --emit staticlib --target ios-sim-arm64 -o probe.a       # in a copy of roots-probe
xcrun --sdk iphonesimulator clang -target arm64-apple-ios17.4-simulator probe.c probe.a -o probe && codesign -s - -f probe
xcrun simctl boot 1DD99B5D-71C6-44BC-997F-CEED0B49A9C5 && xcrun simctl bootstatus 1DD99B5D-71C6-44BC-997F-CEED0B49A9C5
xcrun simctl spawn 1DD99B5D-71C6-44BC-997F-CEED0B49A9C5 probe                             # twice for each compiler
xcrun simctl shutdown 1DD99B5D-71C6-44BC-997F-CEED0B49A9C5
```

Compilers: `/Users/dev/Dev/Vulti/blood-out/upstream-0.0.23/` and `upstream-dev/`. Scripts and logs: `/private/tmp/claude-501/s/599319929471/scratchpad/mac3/d11/` (`build.sh`, `build-*.log`, `probe.sh`, `probe-*.log`, `sim.log`).
