# The first Mac build (decision 27)

Goal: the Mac app's Swift screens over the Blood core and the Blood
tailcat, iroh removed, built and run on a Mac with a test vault, and
measured. An experiment; nothing ships.

## Who does what

| Part | Where | Source of truth |
|---|---|---|
| Blood core, every call the app makes | cloud, Mac interface session | `reports/mac/status.md` |
| Blood tailcat behind libtailcat's C interface | cloud, networking session | `reports/net/status.md` |
| Build for Apple arm64, compile the Swift, run | the Mac session | this file, `reports/handoff/mac/` |

## For the Mac session, now (do not wait for the cloud parts)

1. **Baseline, from `vultisig/vulti` at 3f6bfc16, release build of the Mac
   app as it is today.** Record in `reports/handoff/mac/baseline.md`:
   - sizes in bytes: the app bundle, the main executable, the Rust core
     library, the tailcat library, anything of iroh's; stripped, arm64;
   - launch to first screen, unlock of a test vault, a list of 1,000 and
     10,000 logins, a search, a sync of two test devices on this Mac over
     Bonjour and over tailcat: times, five runs each, how measured;
   - the feature list: every screen and action the app has, as rows
     (this becomes the parity table).
2. **Build the Blood compiler fork** (`vultisig/blood`,
   `vulti/all-0.0.23`) from source for arm64 macOS.
3. **Build what exists of the Blood core** (`mac/blood-ffi`; see `reports/mac/status.md`, section for the Mac session, for the compiler version it wants) as a
   static library for Apple arm64 and compile the Swift wrapper against
   it. Fix compile errors in the wrapper; report anything in the library.
4. As the cloud parts land, swap them in, in a worktree of
   `vultisig/vulti` at 3f6bfc16 on a private branch
   `vulti-wip/first-mac-build` (pushed to vulti-blood only): the Rust core
   library out, the Blood one in; the Go tailcat out, the Blood one in;
   iroh out. Then the same three measurements, beside the baseline.

Test vaults only. The private branch never goes to `vultisig/vulti`.

## Update, 09:30 UTC: the drop-in is ready to compile (main 92f6d8b4)

- `mac/swift/drop-in.sh <worktree of vulti at 3f6bfc16>` builds the Blood
  library for arm64, puts it in the place of `VultiFFI.xcframework`, puts
  `mac/swift/DropIn/vulti_ffi.swift` in the place of UniFFI's file, and
  unlinks vulti-net (iroh). No other Swift file changes. **Never run or
  compiled by its author**: expect errors. Mend
  `mac/swift/App/{Core.swift,binding.py}` and run `generate.sh`, and push.
- 167 of the app's 294 calls answer today; the other 127 stop the app
  with the call's name. So a first run will stop where it reaches one:
  record which call and on which screen. The rest land group by group.
- Build with `ARCHS=arm64 VULTI_RUST=YES`. In Release that switch is NO
  and the app answers sites, the list and imports with its own Swift, so
  **measure the baseline both ways (YES and NO)** and say which each row
  is. The fair comparison with the Blood build is YES against YES.
- Another Blood than 0.0.22: `VB_BLOOD=<version>`. `vbgen` needs
  Python 3.11.
- iroh: nothing to stub; its Swift is behind `canImport(CVultiNet)`. What
  the app loses is in `reports/mac/status.md`, "For the Mac session".
- The compiler fork's macOS build notes: `reports/fork/build-macos.md`
  (being written).

## Update, 09:35 UTC: building the compiler fork on macOS (main 20ac0c20)

- `reports/fork/build-macos.md` and `reports/fork/build-macos/build.sh`:
  written on Linux, **never run on a Mac**.
- Deployment target: use **14.4** for the experiment app and the Blood
  library (coordinator's choice). Blood ignores a target below 14.4
  without a message and builds for 15.0; upstream's locks need a call
  that came with 14.4. The real app's floor of 14.0 is not changed.
- `@scrub`'s arm64 code and the trap wipe have never run on a Mac, and
  the warning for a forgotten `@scrub` mark exists on Linux only: record
  what the residue and trap-wipe tests do there.

## Update, 10:00 UTC: the Blood tailcat as a drop-in (main ddb30aa2)

- `checks/net/libtailcat/build.sh FOLDER_OF_TAILCAT_H OUT` makes a static
  library with all 24 functions of `tailcat.h`; the Swift does not change.
  **Never run on a Mac.** Exact commands and what to look at first if it
  fails: `reports/net/status.md`, "For the Mac session". `mac.sh` builds,
  compares with Go's library and makes one small run through a public
  relay (tc301a.ipn.dev; test keys). Deployment target 14.4.
- Known differences from Go's library (`reports/net/libtailcat.md`), for
  the parity table: no direct paths yet, so every session stays on the
  relay; UDP fails; `disco_ping` never names a direct path, and a Go
  client's ping to a Blood server gets no answer (the link itself works).
- Size on Linux x86-64, added to a stripped program: Go 19.4 MB, Blood
  2.0 MB. Measure the same on arm64 with the link map script.

## Update, 11:00 UTC

- **The Blood core is complete: all 294 calls** (main, "mac: the vault's
  log and reconcile"). Run `drop-in.sh` again and rebuild (attempt 2):
  walk launch, name, create, save, lock, unlock, add a login, the list,
  then pairing a second test device. Reconcile's proof on the merged
  library is still running; its broken copies are owed.
- **Direct paths are in the Blood tailcat drop-in** (`reports/net/direct.md`).
  Never run on a Mac. macOS 15 may ask for local network access.
  `TS_DEBUG_NEVER_DIRECT_UDP=1` turns direct paths off.
- **Row 4 of `blood-core-mac.md`** (8 bytes of the passkey signing key on
  the stack on arm64 after `Passkey::assert`, in the Rust) is a finding of
  its own, medium, not part of the nonce item. A cloud session is
  locating it under aarch64 emulation. Wanted from the Mac: the same
  residue scan on the **Blood** passkey port on arm64 (both back ends),
  with the same test: offsets, lengths, yes or no; never the bytes.

## Update, 11:15 UTC: iOS (decision 29); after attempt 2, not before

`reports/net/ios-roots.md` has the commands. Nothing of it has run on a
Mac, a simulator or a phone.

1. **For the upstream issue (draft 11):** `checks/net/tls/roots-probe/run.sh
   SCRATCH` in an iOS simulator, with upstream's 0.0.23, and with `host`
   as the second argument as the control. Record the exact error text
   (expected: ENOSYS "macos keychain") in
   `reports/handoff/mac/ios-roots-probe.md`. Also look in the iOS SDK
   headers: `SecTrustSettingsCopyCertificates` absent,
   `SecTrustEvaluateWithError` present; quote the availability lines.
2. **The shim on macOS:** `judge-mac.sh` puts Apple's verdict beside
   Blood's roots on the same relay. Compile
   `blood/net/libtailcat/apple/ChainJudge.swift` (never compiled).
3. **Decision 30: the app's iOS floor becomes 17.4** (the wait primitive
   needs it). `deploymentTarget: iOS: "17.4"` in `apple/project.yml`, on
   the private experiment branch only; make the project again.

## Update, 11:47 UTC: row 4 of `blood-core-mac.md` is probably the scanner

The cloud session reproduced it under emulation with code built for
Apple's CPU: the 8-byte pieces found are two limbs of the **scanner's own
copy** of the key, held in registers before the call; the core's key is
gone. Mended in `harness/nonce-residue/core` (5c8e3db0). On the Mac this
is still an inference: **re-run** as `reports/crypto/rust-nonce-residue.md`
section 8 says (expect "nothing" in the last three blocks; `nonce_wipe`
in dev and release) and write the result beside row 4. New and real, from
the same work: `Passkey::create`, `Passkey::register` (ARM) and
`frost::commit` leave pieces of long-term keys; a second patch is being
written, for the owner and a cryptographer.

## Update, 13:05 UTC: the Rust stack patches

`reports/crypto/rust-nonce-residue.md` sections 8 and 9 have the Mac
commands. On a scratch worktree of vulti at 3f6bfc16 (never a branch that
is pushed): apply `vulti-stack.patch`, then `vulti-stack-keys.patch`, and
run `nonce_wipe` and `key_wipe` in dev and release, with and without the
second patch; and `harness/nonce-residue/core` again (row 4). Offsets,
lengths and yes or no only; never the bytes.

## Update, 15:55 UTC: decision 31, the branch's own app may be launched

The owner: "yes you can". Sign `Vulti Blood` (its own bundle id) and
launch it; it may use the login keychain under its own service names.
Before the first launch check once more, in the built app, that no
keychain service, access group, bundle id or folder of the real app is
named (`APP-IDENTITY.md`), and say what it wrote to the keychain. Test
vaults only. Then the rows the probe could not reach: keychain, Secure
Enclave, Touch ID, camera, AutoFill, browsers, the agent helper, SSH.

## Update 2026-12-26 17:15 UTC: Xcode is signed in (the owner)

The owner signed in to Xcode with the Apple account, so profiles can be made.
Still the experiment's own ids, name and team only; the real app untouched;
test vaults only. In this order:

1. Signed app with profiles: build "Vulti Blood" again so that Xcode makes
   profiles for `org.vulti.blood` and its extensions. Report what was
   registered with Apple (ids, app group, keychain group), since that is new.
   Then the rows the profile was missing: the AutoFill extension (fill a
   test login in Safari and in one app), the shared keychain group, and the
   rest of "Not yet" in `first-build-signed.md` (unlock by name, edit, a
   second device with `partner.sh`, SSH key and agent, camera, browsers).
2. Tailcat at main `b67752bb` or later through the public relay, twice at
   most, Go's library beside it: (a) code read until `tc_client_new`,
   (b) `tc_client_dial` alone, (c) the first message there and back,
   (d) the app's own 1 s wait; does "fingerprints differ when quiet" return?
3. iroh back: `reports/handoff/mac/iroh-shim.md` (apply
   `mac/iroh-shim/link.patch` after each `drop-in.sh`). iroh contacts its
   public relays at every launch: a few test connections only.
4. Blood shell probes: `reports/handoff/mac/ui/shell.md`. First the five
   caller checks (one let in, four refused; a wrong yes is serious: stop and
   report). Then the link, keychain, Touch ID, Secure Enclave probe (does
   each side open the other's TEST key; does Security's route need the
   profile), camera, login item, `bundle.sh`, and the two test extensions in
   `mac/ui-shell/extensions` (expect compiler errors first: the Objective-C
   was checked against stand-in headers only; mend and report the diffs).
5. Instruments samples for lock at 1,000 logins and open-one-letter at
   10,000 (the two rows slower than the Rust app).

Reports under `reports/handoff/mac/`, pushed as you go.
