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
