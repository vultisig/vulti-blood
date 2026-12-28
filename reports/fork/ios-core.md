# The core on iOS and its simulator

For the coordinator's queue on the Mac (the iOS agent), and what the fork changed for iOS. Nothing ships; no cryptographer has read it.

## What the fork adds: branch `vulti/targets` of `vultisig/blood`, commit 2e45687f78ba71d94ec27d5ae3c7dc69da8b1393, over `vulti/all-0.0.25`

1. **std lists a folder on iOS and watchOS with `getattrlistbulk`,** which Apple publishes, not with `__getdirentries64`, which it does not and App Review refuses. macOS keeps `__getdirentries64`. The core itself lists no folder; the app may.
2. **std knows the processor it was built for** at compile time. Before, it asked the running system, and an Android that translates arm64 answers x86-64: the wrong record for `stat` and `epoll`. This serves `android-arm64`.
3. `std.os.apple_app()`: true for iOS, watchOS and their simulators, false on a Mac.

Checked here on Linux: the compiler builds, and the core built with it for Linux x86-64 answers all 24 parts of the cases (one seed, built-in back end, 0 wrong; a broken copy caught). A program that lists a folder, compiled for iOS, names `getattrlistbulk` and not `__getdirentries64`; for macOS the other way round. `on-simulator.sh` ran here from end to end with a stand-in for `xcrun`, never on a Mac.

**Not checked: 1 has never listed a folder.** Linux has no such call, so only the rewriting of its records is tested, on records made by hand.

## For the Mac

About half an hour, most of it building. Nothing signed for a device, no id, no vault. Boot a simulator of your own first.

```sh
git -C <checkout of vultisig/blood> fetch origin vulti/targets && git -C <it> checkout 2e45687f78ba71d94ec27d5ae3c7dc69da8b1393
reports/fork/build-macos/build.sh <upstream's blood 0.0.23> <the checkout> <output folder>
export PATH=<output folder>:$PATH BLOOD_STD_STORE=<output folder>/std-store VB_BLOOD=0.0.25
```

**A. The core's cases in the simulator.** `mac/blood-ffi/on-simulator.sh ios-sim-arm64 <UDID> <work folder>` builds the core, makes the cases with the Rust on the Mac, and runs all 24 parts in the simulator; then a copy with a fault, which must be caught. Wanted: `result.txt` whole and the line of the broken copy. If a part stops, its `.out`.

**B. A folder listed.** The program `reports/fork/ios-core/lsdir`, built twice, must print the same list from the Mac and from the simulator, for a folder of your making with 3,000 files, a folder, a link, a pipe, and names of 1, 255 bytes and with an umlaut:

```sh
cd reports/fork/ios-core && blood build lsdir --release -o /tmp/ls-mac && blood build lsdir --release --target ios-sim-arm64 -o /tmp/ls-sim
/tmp/ls-mac <folder> > mac.txt; xcrun simctl spawn <UDID> /tmp/ls-sim <folder> > sim.txt; diff mac.txt sim.txt
nm -u /tmp/ls-sim | grep -E 'getdirentries|getattrlistbulk'
```

Wanted: only the last line differs (`app false`, `app true`), and `nm` names `getattrlistbulk` alone.

**C. For the device, built and not run.** `mac/blood-ffi/build.sh --target ios-arm64 -o <folder>`: its size, `vtool -show-build` of one object, and the names `nm -u` asks for that the library does not define itself.

**D. The same for the watch,** if its simulator is installed: A with `watchos-sim-arm64`.
