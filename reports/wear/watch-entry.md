# For the owner: what a real Wear OS watch has to run

Text for `reports/handoff/mac/QUEUE.md`. **Nothing of it has been run on a watch.** It needs a Wear OS 4 watch or later, and adb on it: Settings, System, About, tap the build number seven times; then Developer options, ADB debugging and Wireless debugging; `adb pair`, `adb connect`. The watch stays on its charger.

**1. Which watch it is.** `adb shell getprop ro.product.cpu.abilist`. With `arm64-v8a` in it, go on. With `armeabi-v7a` alone it is a 32-bit watch: only step 2's Rust half can run until the compiler has that target. Either answer is worth having.

**2. The speed, about five minutes.** No app is installed or touched; test vaults only.

```sh
. <the work folder's env>                     # ANDROID_NDK_HOME; V: vultisig/vulti at 3f6bfc16 with scripts/build-android.sh run
mac/blood-ffi/build.sh --with android/core --target android-arm64 -o $W/core
wear/lib.sh $V $W/core $W/libvulti_ffi.so arm64-v8a
checks/wear/play.sh build arm64-v8a $W/play $V
checks/wear/on-watch.sh arm64-v8a $W/play $V/bindings/android/jniLibs/arm64-v8a/libvulti_ffi.so $W/libvulti_ffi.so $W/cosign.rec
```

`cosign.rec` is made on Linux by `checks/wear/engine.sh` with `TWIN_RECORD` (`linux.md`, "Again"); 28 MB, not in the repository. Wanted: 0 other answers, and each call's time beside the Rust's.

**3. The app, only on a watch and phone that do not have the released Vulti,** as the package name is the same and the signature another: installing over it fails, and removing it deletes the watch's share. `wear/app.sh` makes the APK; the phone needs the released phone app from the same commit, signed with the same key. Then: add the watch, unlock with it, a code, far away (no answer), off the wrist (no answer), a key change, stop. The phone stays on the Rust core, so this is one core against the other over real Bluetooth.

**The pauses of the collection** (from the build that has `wear/kept.patch` on). The watch app asks for a garbage collection one second after it has read what it keeps. Seen in an emulator only: pauses of 0.3 to 9 ms. With a test vault that the watch helps, open the app, unlock three times, take a code, then `adb logcat -d | grep "org.vulti.blood.*Explicit concurrent"`: each line gives the pauses and the whole time. Wanted: no pause that is felt, and how many lines one unlock gives. For the battery: `adb shell dumpsys batterystats --reset`, ten minutes with the app in front, `adb shell dumpsys batterystats org.vulti.blood`, once with that build and once with 4455.
