# The Mac app on the Blood core: a first pass

2026-12-26. vultisig/vulti `3f6bfc16` (`align-core`), Blood 0.0.22, one Linux x86-64 machine. **There is no Mac: no Swift here was ever compiled.** An experiment. Nothing ships,
and no cryptographer has reviewed the ports.

> **Since this was written** (`status.md` has the state): decision 19 lifted the freeze for the older ports. The three offers are in them, and the slice of 12 functions gives
> **0 wrong** on the ports as they are: 261,219 cases for each of two seeds, both back ends, 13 of 13 broken copies (`mac/differential/results/linux-x64.txt`). `parseOtpauth` is
> answered by Blood in the Swift now. What follows is the first pass as it was.

## Answer

- **The app uses 294 of the core's 333 calls.** Blood has an export for 139 of them, but 77 of those exports were made for tests. For 52 the logic is there without an
  export, for 46 some logic is missing, and 57 hold no logic.
- **The hard part is state, not the count.** I first wrote that Blood cannot keep an object for Swift. **That was wrong**: `std.hot` can, tried from C on 2026-12-26, with limits (`interface-design.md`, "Objects").
- **A first slice works on Linux:** passwords, one-time codes and password health, 12 functions in one library called from C.
- **It found four faults that the ports' own tests could not.** The older ports are compared with older Rust commits. One matters to a user: Blood
  takes a Steam link as an ordinary code and would show wrong digits. With three small patches, not applied, nothing differs.

| Report | |
|---|---|
| `ffi-inventory.md`, `.tsv` | every call the app makes, with its call sites |
| `coverage.md` | what Blood has for each |
| `interface-design.md` | how Swift would call Blood, and what Blood cannot do |

## Before anything else

1. **`VULTI_RUST` does not switch between the Rust core and another.** It chooses whether the site, list and import rules come from the core or from the Swift that was
   there before. The Rust core is linked either way. Release builds have it off.
2. **A Blood slice of this app was built before,** on a Mac on 2026-12-24 (`reports/phase-5/slice.md`), from an older commit, with a switch `VULTI_BLOOD`. This pass uses its generator and its
   names. Its branch `blood-mac-slice` was never pushed.
3. **Coverage says an export does the work, not that it matches this commit.** See "Older ports".

## The first slice

| | |
|---|---|
| `mac/blood-ffi/mac.blood` | 355 lines: 12 exports over the ports `genpass`, `totp`, `usage`, `health`, which are copied and never changed |
| `mac/blood-ffi/mac.toml` | the schema: the C header and the Swift are generated from it |
| `mac/blood-ffi/test.c` | the C test. It prints no input and no answer |
| `mac/differential/` | the cases, answered by vulti-ffi's own functions; `run.sh` runs all of the table below |
| `mac/swift/` | the Swift side. **Written and read only, never compiled** |

vulti-ffi's functions were called from Rust, so UniFFI's own packing is not in the comparison. All crates are the versions in Vulti's lock file. The system's random
source was replaced in both programs, so that generated passwords are compared exactly.

**Results,** two seeds, 1,038,837 cases each. Every line of output: `mac/differential/results/linux-x64.txt`.

| Library | Cases | Wrong | Traps |
|---|---|---|---|
| as it is, Blood's own back end | 2,077,674 | **15,818** in three functions | 0 |
| with the three patches, Blood's own back end | 2,077,674 | 0 | 0 |
| with the three patches, clang | 2,077,674 | 0 | 0 |

- **Broken copies:** 13 of 13 caught, each in the function it breaks.
- **Damaged frames:** 184,620 a library, all refused or answered, no trap.
- **Stack:** 18 KiB at most, on a stack of 512 KiB.
- Each case was also asked, half the time, with one byte too little room: told so, and nothing written. Not for generated passwords.

### What differs, and why

| Function | Wrong | Cause | Offer, in `mac/blood-ffi/offers/` |
|---|---|---|---|
| `parse_otpauth` | 9,939 | **A Steam link (`encoder=steam`) is taken as an ordinary code.** Rust refuses it since `6fa515b`; the port is of `5c9db35` | `steam-link.patch`, 3 lines |
| `change_password_url` | 5,832 | A host whose last part is a number past 32 bits (`a.0xfffffffff`) gets a link; Rust and browsers refuse it | `host-number.patch`, 2 lines |
| `password_health` | 47 | Says "60 seconds" where Rust says "1 minute": `blood/health` has its own older copy of the wording that `blood/genpass` has right | `health-duration.patch` |
| `password_health` | 0 now | `blood/health` also has an older reader of use records, which drops a record with any damage. The new layer uses `blood/usage` instead | none needed |

The ports are frozen (decision 15), so the patches are applied only to a scratch copy by the test. My first cases missed the second one: it was found by comparing the Rust at the
two commits.

**In the Swift, `parseOtpauth` stays with the Rust** until the first patch is in.

### Older ports

The harnesses of the older ports name other Rust commits than `3f6bfc16`. What changed in the Rust since, tests and comments left out:

| Port | Harness compares with | Code lines changed since | What it means |
|---|---|---|---|
| `health` | `d623a180` | 47, and 82 in its part of `usage` | shown above |
| `login_page` | `c9d8299b` | 37 | the same host rule, and a login's site by the newer rule. Read, not run |
| `totp` | `5c9db351` | 6 | shown above |
| `code_import` | `6fa515bb` | 4 | a login's site by the newer rule. Read, not run |
| `password_import`, `list_model` | `336499a3` | not in the Rust then | written from the apps; `coverage.md` has the differences read |
| `item`, `csv`, `merge` | `778e8406`, `3a7e3be2`, `f20e784a` | 20, 18, 2 | by reading: wipes and visibility only |
| `usage`, `genpass`, `idscan`, `blob`, `device`, `share`, `vaults`, `picture_gallery` | various | 0 | |

`picture` and `picture_key` were not checked: no commit was found in their Cargo files. So `CLOSING.md`'s sentence that every final run was against `3f6bfc16` does not hold for the older modules.

## The Swift side

Written and read only, never compiled. `VbMac.swift` and the C module are generated. `VBRuntime.swift` is the runtime that ran on a Mac in the earlier slice.
`App/BloodCore.swift` gives ten functions under vulti-ffi's names and types. When a call traps, or the library has another version, it logs the function's name and asks the Rust.

## How the app would be pointed at it

**A described patch, not applied. vultisig/vulti was only read.** The switch gets a third value, `VULTI_RUST=BLOOD`: the core's rules, and Blood for the ten functions. iPhone and watch builds
stay as with `YES`.

| File, at `3f6bfc16` | Change |
|---|---|
| `apple/Rust.xcconfig`, after line 7 | four lines, below |
| `apple/project.yml`, after 46, 451 and 578 | `- path: ../bindings/blood` (`group: Bindings`), in `Vulti`, `VultiMacAutoFill`, `VultiHarness` |
| the same, lines 129 and 595 | `LIBRARY_SEARCH_PATHS`: add `$(PROJECT_DIR)/../bindings/ios/CVultiBlood/macos` |
| the same, lines 130 and 596 | `SWIFT_INCLUDE_PATHS`: add `$(PROJECT_DIR)/../bindings/ios/CVultiBlood/macos/Headers` |
| the same, lines 131 and 597 | `OTHER_LDFLAGS`: add `$(VULTI_BLOOD_LINK)` |
| the same, after 483 | those three settings, new, for `VultiMacAutoFill` |
| `apple/Vulti.xcodeproj` | `xcodegen generate` |
| `scripts/make-room.py`, new | `mac/swift/App/make-room.py` |
| `scripts/build-bindings.sh`, after 17 | run it over `bindings/swift/vulti_ffi.swift` |
| `bindings/swift/vulti_ffi.swift` | ten functions renamed, 13 lines added at the end. Tried here on a copy: ten renamed, nothing else touched |
| `bindings/blood/`, new | `VbMac.swift`, `VBRuntime.swift`, `BloodCore.swift` |
| `apple/Harness/BloodTest.swift`, new, and `main.swift` | `--blood`: the ten functions beside `rustTotpCode` and the rest on seeded cases. Not written |

```
VULTI_RUST_CONDITION_BLOOD = VULTI_RUST
VULTI_RUST_CONDITION_BLOOD[sdk=macosx*] = VULTI_RUST VULTI_BLOOD
VULTI_BLOOD_LINK_BLOOD = -lvulti_blood
VULTI_BLOOD_LINK = $(VULTI_BLOOD_LINK_$(VULTI_RUST))
```

With `YES` or `NO` the three new files are empty and nothing more is linked; the ten functions then go through one more Swift call. No call site changes.

## Plan

Sizes: the slice took 30 lines of Blood and 16 of adapter a function. "Logic" is the missing Rust lines, estimated by reading. Both are rough. Tests are not in them: the slice's
are larger than the slice.

| Step | Calls | New Blood, lines | Needs first |
|---|---|---|---|
| 0. Bring the older ports to `3f6bfc16` | | about 200 | **the owner: the freeze** |
| 1. This slice on a Mac | 12 | none | a Mac |
| 2. No state: items, files, import and export, pictures | 67 | 2,000, and 140 of logic | 0. The backup calls wait for 7 |
| 3. Sites, passkeys | 13 | 400 | the Public Suffix List: from the Rust, or a copy as data |
| 4. Small objects: unlock, setup and reshare, emergency, co-signers, SSH | 84 | 2,500, and 40 of logic | way 1 for state; `@scrub` or a decision on what is left behind; stack measured |
| 5. Locked quick access, vault names | 25 | 750, and 115 of logic | way 1; callbacks into the Secure Enclave key |
| 6. Pairing, sync, the vault session, the list | 71 | 2,100, and 870 of logic | way 2; the hardware identity as a callback. `reconcile` alone is some 450 lines that exist only in vulti-ffi |
| 7. Sharing, ask-first grants | 22 | 660, and 1,300 of logic | 6 |
| 8. Agent tools | | not sized | in no commit of `align-core` yet |
| Not planned | | | iroh and tailcat: Blood has nothing, and the app links them beside the core |

These are the 294: 12 + 67 + 13 + 84 + 25 + 71 + 22. **The Rust core cannot leave the app before step 7,** nor while an Intel Mac is supported.

## Needs a Mac

Apple silicon, Xcode, Blood 0.0.22 and `xcodegen`. **In a macOS account with no Vulti in it:** the app has no setting for a test folder and uses the real vault and keychain (`slice.md`). Test data only.

```sh
# 1. The library for macOS 14 and later, and what is in it
mac/blood-ffi/build.sh --target macos-arm64
lipo -archs target/mac/libvulti_blood.a && otool -l target/mac/libvulti_blood.a | grep -m1 minos

# 2. The C test there: the same counts as on Linux. getentropy is given by the test on macOS too; check that it is the one used
(cd mac/differential && CARGO_TARGET_DIR=$PWD/../../target/mac-cases cargo build --release --locked)
mac/differential/run.sh 4

# 3. The Swift package: its first compile
mac/swift/generate.sh --check
(cd mac/swift && swift build && swift test)

# 4. The app: a branch of its own in a clone of vulti, with the table above applied by hand
scripts/build-ios.sh; (cd apple && xcodegen generate)
cd apple && xcodebuild -project Vulti.xcodeproj -scheme VultiHarness -configuration Debug -derivedDataPath build ARCHS=arm64 VULTI_RUST=BLOOD build
build/Build/Products/Debug/VultiHarness --health && build/Build/Products/Debug/VultiHarness --fitted && build/Build/Products/Debug/VultiHarness

# 5. The app itself, and once more with VULTI_RUST=YES to compare
xcodebuild -project Vulti.xcodeproj -scheme Vulti -configuration Debug -derivedDataPath build ARCHS=arm64 VULTI_RUST=BLOOD build
```

Then by hand: Password health, a code counting down, the generator; and no `blood:` line on stderr. `run.sh` and `build.sh` were written to work on macOS and have not run there. `build-ios.sh`,
`xcodegen` and the harness's needs (tailcat, vulti-net) are in `apple/README.md`.

## For the owner

**Decisions**

1. **May the older ports be reopened** to match `3f6bfc16`? Recommended: yes, for the six named, the three patches first.
2. **State by way 1 and way 2?** Way 1 moves key shares into Swift's memory, wiped by us. A cryptographer should see that before step 4.
3. **An arm64-only experiment?** Recommended: yes.

**In the Rust, found by reading. Nothing was changed.**

- **A decoy can fall behind.** `UnlockedVault::mirror` compares a login without its 2FA code and passkey. If only one of those changed, the decoy keeps the old one.
- **Unwiped copies:** the JSON of a login grant, which holds passwords, after `seal_login_grant`; the converted entries in `QuickStore::rebuild`, `rebuild_with`, `rebuild_ranked` and `logins_csv`. The importer
  and the list wipe theirs.
- **`QuickStore::upsert` and `upsert_edit` hold the store's lock while the user is asked for a fingerprint.** `get` copies the store first, and its comment says that is to avoid this.

## Run, read, not done

- **Run:** the slice as above; the probes of Blood; `make-room.py` on the real file; builds of the slice for Linux arm64 (not run there) and macOS arm64 (stops at Apple's linker).
- **By script and reading:** the inventory. **By reading only:** the coverage map, by three assistants of this session. Every place it cites in Blood was looked up; what a function does was
  rechecked for a few only.
- **Never compiled:** all Swift.
- **Not done:** speed against the Rust (decision 13 is open for this layer); what is left in memory after these calls; constant time; `BloodTest.swift`; the arm64 library under emulation.
