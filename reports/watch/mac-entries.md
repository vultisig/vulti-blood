# The watch: text for `reports/handoff/ios/QUEUE.md`

**30 December: the bar is release 26.9 now. Use entry W of `../production/watch-apple.md` in place of A3 to A6.**

Written by the watch session, 2026-12-27, without a Mac: **no command here was run.** The Swift itself was compiled and run on Linux (`linux.md`), not `drop-in.sh` and `speed.sh`; `project.py` was run on a copy of `apple/`. What they do is in `plan.md`. Where one stops, send its output whole and mend nothing in `mac/` or `bindgen/`.

## Entry A. The Blood core in the watch app, on the simulator

No signature, no device, nothing under the released app's names. A watch simulator of your own; the two booted ones are someone else's.

**A1 and A2 are done** by the Mac agent with `vulti/all-0.0.23`: `../handoff/ios/watch-1.md`. A3 to A5 are open. That agent now owns the watch app; the text stays as a list of what is to be shown.

**A1. Build and size.**

```sh
cd vulti-blood-ios && git pull; export PATH=<the first agent's built compiler, vulti/all-0.0.23>:$PATH
W=$PWD; git clone https://github.com/vultisig/vulti ../vulti-watch && git -C ../vulti-watch checkout 3f6bfc16
git clone ../vulti-watch ../vulti-watch-rust && git -C ../vulti-watch-rust checkout 3f6bfc16
(cd ../vulti-watch && scripts/build-ios.sh) && cp -R ../vulti-watch/bindings/ios ../vulti-watch-rust/bindings/    # the Rust core
watch/drop-in.sh ../vulti-watch watchos-sim-arm64
python3 watch/project.py ../vulti-watch-rust --rust
for c in vulti-watch vulti-watch-rust; do (cd ../$c/apple && xcodebuild -project Vulti.xcodeproj -target VultiWatch -configuration Release \
  -sdk watchsimulator SYMROOT=/tmp/$c ARCHS=arm64 VULTI_RUST=YES CODE_SIGN_IDENTITY=- LD_GENERATE_MAP_FILE=YES build | tail -5); done
```

Report: every error whole. For both programs: the bytes as built and after `strip -x`, the bytes of `VultiWatch.app`, and the link map summed by `reports/handoff/mac/baseline-linkmap.py` (core, Swift bindings, Swift app, system). In Blood's program `nm` must find `vb_mac_cosign_unlock` and no `uniffi_vulti` or `rust_`. **Does the map hold functions the watch never calls** (`picture.gallery`, `vb_mac_plan_code_import`)? On Linux it does (`plan.md`, "Size").

**A2. Speed.** Boot your simulator, then, with nothing else running:

```sh
watch/speed.sh ../vulti-watch <UDID> | tee /tmp/watch-speed.txt
```

Report the table. The program also checks that the watch's answer opens the vault; it says `FAILED` if not. On Linux three rows are over 1.00 (`linux.md`): the two constants, `newPqIdentitySeed`, and the share's id, epoch and vault key, which a patch mends. **Another row over 1.00 is a finding, not a failure of the entry.** The simulator runs the Mac's processor: it says which core is faster, not how fast a watch is.

**A3. The engine.** With the first agent's harness that has the Blood core (`first-build-probe-2/harness.sh`; read-only), or one of your own built so: `bench-harness --watch` and `bench-harness --cosigner`, three times each. Report the counts of `ok` and `FAIL`. This is the watch's own Swift against the phone's, both on Blood.

**A4. The screens.** The app's own script takes four pictures of the watch app from a copy. In two more throwaway clones of `vulti` at 3f6bfc16, both with `bindings/ios` from A1; in the second one also:

```sh
rm -rf bindings/ios/VultiFFI.xcframework && cp -R <vulti-watch>/bindings/blood/VultiBloodWatch.xcframework bindings/ios/VultiFFI.xcframework
cp <vulti-watch>/bindings/blood/vulti_ffi.swift bindings/swift/vulti_ffi.swift
```

then `zsh scripts/shots/watch.sh` in each. Report the four pairs, and whether they are the same but for the clock.

**A5. Phone and watch.** Only if the iPhone app of `../vulti-watch` builds for the simulator (it needs the app's tailcat libraries). `simctl pair` an iPhone and a watch of your own, install both. The iPhone has the RUST core, the watch Blood's. On the iPhone make a test vault with an emergency code, add the watch, lock, unlock with it, show a one-time code, then stop on the watch. Report each step, seconds from tap to unlocked (three times), and the same with `../vulti-watch-rust`.

Report: `reports/handoff/ios/watch-1.md`.

**A6. The device's library, with the fork's 0.0.25** (`vulti/all-0.0.25` at f81cf33e, whole on Linux by the fork session's word: `../fork/fork-0.0.25.md`). Build that compiler as `../fork/fork-0.0.25/setup.sh` does. Then, unsigned: `VB_BLOOD=0.0.25 mac/blood-ffi/build.sh --target watchos-arm64 -o <scratch>`, and a trial link against the watchOS SDK as `../handoff/ios/watch-1.md` did for the simulator. The same for `watchos-sim-arm64`, and A2 again on a quiet Mac. Nobody has linked or run either with 0.0.25.

## Entry B. The owner's older watch. NOT YET

Waits for three things: the fork's `watchos-arm64_32`; the watch paired with Xcode; the owner's word for new identifiers.

- Identifiers: `org.vulti.blood` (iPhone app), `org.vulti.blood.autofill`, `org.vulti.blood.share`, `org.vulti.blood.watch`, and the group `group.org.vulti.blood.shared`. Team `243DQ8379V`, in `apple/Local.xcconfig` of the checkout. Never `org.vulti.app`.
- `watch/drop-in.sh ../vulti-watch watchos-sim-arm64 watchos-arm64 watchos-arm64_32`, then the scheme `VultiPhone` for the iPhone, Release, `-allowProvisioningUpdates`.
- Lowest systems: the arm64 slice watchOS 26.0 (Blood takes no lower one, and Apple's arm64 watch apps start there), arm64_32 the app's 10.0. Report what the linker says of a target set to 10.4.
- Look first: `lipo -info` says `arm64_32`; `file` of the installed program too.
- Then `watchSpeed()` on the watch, in a test build of each core, three runs by turns; then A5 on the real pair with a test vault, with UWB and with it off; then far away, and with the wrist down: no answer.
