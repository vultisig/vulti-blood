# Android arm64: the Rust core and Go's tailcat against the Blood ports

2026-12-27, for decision 48. A size comparison, an experiment: nothing ships, no Kotlin was changed, no cryptographer has read the ports. App: vultisig/vulti `3f6bfc16`. Blood: this repository at `b422349a`, the fork `ee537182` (0.0.23).

**The two libraries that Blood replaces go from 24.4 MB to 6.6 MB on the phone (73 % less), and from 9.2 MB to 3.6 MB compressed (61 % less).** Nearly all of it is tailcat; the core alone saves 0.56 MB compressed. The Blood libraries were run: on Android 12's own linker and C library, under qemu on Linux. Never on a phone, never in the app.

MB is 1,000,000 bytes. "Stripped" is `llvm-strip --strip-unneeded` of the NDK, which is also what the Android Gradle plugin does. "Compressed" is raw deflate, level 9 (level 6 gives 0.2 to 0.5 % more).

## 1. The app today, arm64-v8a

Built here on Linux with the app's own scripts and its NDK, 29.0.14206865. **The release AAB was not built**: it needs the app's own ONNX Runtime build, whose C++ sources come from a Microsoft host that this session's network refuses. So these are the native libraries alone.

| Library | Stripped | Compressed | Holds |
|---|---:|---:|---|
| `libvulti_ffi.so` | 7,211,384 | 3,096,847 | the Rust core with its UniFFI interface |
| `libtailcat.so` | 17,235,496 | 6,075,958 | Go's tailcat v0.8.0 and Go's runtime |
| `libvulti_net.so` | 8,522,032 | 3,518,412 | iroh (Rust, built for size) |
| `libjnidispatch.so` | 165,992 | 40,044 | JNA 5.17.0, from its published package |
| camera-core 1.4.2, two libraries | 33,840 | 16,435 | from its published package |
| ONNX Runtime | *not built* | *not built* | text reading; the app's `docs/DEPENDENCIES.md` says 3.1 MB |
| **Sum of what was measured** | **33,168,744** | **12,747,696** | |

Other AndroidX packages may bring small libraries of their own; not looked into.

## 2. With Blood

| Library | Stripped | Compressed | Holds |
|---|---:|---:|---|
| `libvulti_blood.so` | 4,714,992 | 2,533,917 | the core: the 330 functions of `mac/blood-ffi`, and Blood's runtime |
| `libtailcat.so` | 1,875,768 | 1,054,252 | tailcat: the 24 functions of `tailcat.h` and two of ours, and Blood's runtime again |

| Difference | Stripped | | Compressed | |
|---|---:|---:|---:|---:|
| core | -2,496,392 | -34.6 % | -562,930 | -18.2 % |
| tailcat | -15,359,728 | -89.1 % | -5,021,706 | -82.6 % |
| **both** | **-17,856,120** | **-73.0 %** | **-5,584,636** | **-60.9 %** |
| the slice as measured, 33.2 and 12.7 MB before | 15,312,624 left | -53.8 % | 7,163,060 left | -43.8 % |

- Then iroh is the largest library left: 8.5 of 15.3 MB. Blood has no port of it (decision 26).
- Both ports in one library: 6,537,304 and 3,570,283, so only 53 kB less. Each keeps its own runtime under its own prefix.
- Only the functions the Android app calls: core 4,632,960 and 2,494,752 (290 functions), tailcat 1,875,336 and 1,053,967 (17). It hardly matters.
- **Not like for like.** The core lacks 10 of the calls the app makes, and the UniFFI interface (part 4). Blood's tailcat has no direct paths by IPv6, no port mapping on the router and no UDP (`reports/net/libtailcat.md`).

**Upstream has the target.** `android-arm64` (`aarch64-unknown-linux-android28`: Bionic, API 28 and later, the NDK's linker) is in upstream's 0.0.23, and its current 0.0.25 built a one-function library for it here. The ports were built with the fork, for `@scrub`; upstream's 0.0.25 was not tried on them. Nothing in the compiler or the ports had to change. Upstream calls the target cross-compile only: its CI does not run it.

## 3. Does it run

Yes, as far as qemu can say. qemu-user 8.2.2, with the dynamic linker and `libc.so` out of Google's arm64 system image for Android 12 (API 31, the app's lowest). The core that ran is the stripped file measured above, unless a row says otherwise; so is tailcat.

| Check | Result |
|---|---|
| the core against the Rust's answers (`mac/differential`, seed 1), 20 parts | 1,645,718 cases and 330,782 damaged arguments: 0 traps, 0 wrong |
| sharing and hold, in a build with the four exports that only tests call | 73,609 cases and 17,385 damaged arguments: 0 traps, 0 wrong |
| emergency and pictures | **NOT FINISHED**: stopped after 15 minutes each, as qemu is slow; no result yet, running again with more time |
| the core again on a Cortex-A53, the oldest common processor: passkeys, pairing, codes, seed 2 | 78,016 cases, 0 traps, 0 wrong; so no instruction that only newer ones have, in those parts |
| tailcat (`live.sh`): server and client through Tailscale's own relay on 127.0.0.1, over TLS with Android's root folder; ping, then 1 B, 1 kB, 100 kB and 1 MiB there and back | Blood-Blood, Go-Blood, Blood-Go, Go-Go: all pass. Blood-Blood on a Cortex-A53 too. After the first exchange it may have gone directly: not told apart |

Deepest stack in the core: 194 of 512 KiB.

Three things went wrong on the way, none of them the ports': Go's library crashed once (SIGSEGV, Go with Go, while the relay refused everybody) and not in the run that counts, looked into no further; and the test at first took this machine's own `/etc/ssl` and `SSL_CERT_FILE` for the phone's.

**Not run:** a phone or an emulator with Android itself (no `/dev/kvm` here); loading through JNA; the app; a second seed; broken copies of the Android build; Android's filter of system calls, its memory pressure, changing networks; speed (times under qemu say nothing). Pages of 16 KiB: both files are aligned for them, not run.

## 4. What a real drop-in still needs

**tailcat: no function is missing.** The 17 that `Tailcat.kt` binds by JNA are all there under their names.

**The core: the binding is another one.** The generated `vulti_ffi.kt` declares 773 symbols of UniFFI's own calling convention: 337 calls, 337 checksums of them, 44 to copy and free objects, 53 of its runtime, 2 to register callbacks. The Blood library exports none of them. Its functions take bytes and numbers, as `mac/blood-ffi/schema` says; the Mac app got a Swift layer over that, Android would need the same in Kotlin (`bindgen/vbgen` writes Kotlin for JNA, not tried on these schemas).

By name (`surface.py`, every call in `surface.tsv`; not compiled, so "called" may count too many):

| | In the binding | Same name in Blood | Called by the app | Of them, same name in Blood |
|---|---:|---:|---:|---:|
| functions | 190 | 169 | 152 | 142 |
| constructors | 28 | 21 | 28 | 21 |
| methods | 119 | 101 | 104 | 90 |
| **all** | **337** | **291** | **284** | **253** |

The 31 called and not there under that name:

- **17 are there in steps** (`..._begin`, `..._finish`), as the device's key is used by the caller in between: three rebuilds of the quick store, and its find, find with files, get, passkeys, upsert and upsert edit; opening a device package, a share package, an enrolment part and an unsynced note; a slot's decoy and derive; the session's new responder and finish.
- **4 are callbacks** that Kotlin provides itself: `ecdh`, `sign`, `public_key`, `pq_seed`.
- **10 have no such export**: `code_from_link`, `passkey_client_data_json`, `quick_find_in_entries`, `site_from_text`, `site_query`, `site_typed_host`, `QuickKeyMemo.copy`, `QuickStore.count`, `QuickStore.put`, `Vault.create`. Several look like small ones over ported logic, and `create_vault_unlocked` may do the last; none was looked at closely.

## 5. The whole bundle: ESTIMATES

The 64.3 MB is the owner's figure; nothing here could check it.

| | Change | The .aab, estimated |
|---|---:|---:|
| arm64 alone, by the libraries | -5.6 MB | **about 58.7 MB** |
| the same, if the bundle also takes the Blood libraries' symbol tables | -4.7 MB | about 59.6 MB |
| x86_64 as well, if it shrank by the same share | about -6 MB more | about 52.7 MB (53.6) |

- The bundle has **two** slices, not all processor types: arm64-v8a and x86_64 (`android/vault/build.gradle.kts`). The watch's bundle is another file, with armeabi-v7a, and neither tailcat nor iroh.
- x86_64 today, built and measured here, compressed: core 3,397,160, tailcat 6,524,639, iroh 3,805,676. **Blood has no Android target for x86_64 or armeabi-v7a.** Until it has, both keep the Rust and the Go.
- The release build asks for symbol tables of the native code in the bundle (`debugSymbolLevel`). By `llvm-objcopy --strip-debug` and deflate that is 3.5 MB for the Rust core on arm64, 3.7 MB on x86_64, and 4.3 MB for the two Blood libraries. No phone downloads them.
- **What a phone gains:** it gets one slice, so about 5.6 MB less to download and, as the libraries lie unpacked from API 31 on, about 17.9 MB less on its disk.

## For the owner

- Nothing in the cryptography looked wrong, and nothing of it was changed. No code of it was read for this.
- On Android, Blood's tailcat reads `SSL_CERT_FILE` as on Linux (`in_c.blood:35`, `Os.Linux` includes Android). Go does too. An app's environment is normally its own; to be decided if this ever ships.
- Go also trusts root certificates a user has added to the phone (`/data/misc/keychain/certs-added`), Blood does not (both READ). Blood is the stricter.

## Commands

`$W` a work folder with this repository in `$W/vb`; the app at `3f6bfc16` in `$V`; `ANDROID_NDK_HOME` set; `$T` = `$V/target/tailcat/src/cmd/libtailcat`.

```sh
# the app's libraries, in $V
cargo install cargo-ndk --locked
sh scripts/build-tailcat.sh android
cargo ndk -t arm64-v8a -o bindings/android/jniLibs build --release --locked -p vulti-ffi           # CARGO_TARGET_DIR=$V/target
(cd crates/vulti-net && cargo ndk -t arm64-v8a -o $V/bindings/android/jniLibs build --release --lib --locked)
# the fork, then the ports
reports/fork/build-macos/build.sh SEED/blood BLOOD_CHECKOUT $W/fork && . $W/fork/env.sh            # its own tests: 54 of 54
mac/blood-ffi/build.sh --target android-arm64 -o $W/core                                           # 330 functions, 4.5 minutes
B=$ANDROID_NDK_HOME/toolchains/llvm/prebuilt/linux-x86_64/bin
BLOOD_OFFLINE=0 BLOOD_CACHE_DIR=$W/cache-tc CC=$B/aarch64-linux-android31-clang AR=$B/llvm-ar checks/net/libtailcat/build.sh $T $W/tc --target android-arm64
android-blood/link.sh libvulti_blood.so "$(cat $W/core/exported) vulti_blood_thread_enter vulti_blood_thread_leave vulti_blood_last_trap_code" $W/core/libvulti_blood.a
android-blood/link.sh libtailcat.so "$(cat $W/tc/exported)" $W/tc/libtailcat.a
android-blood/size.sh *.so $V/bindings/android/jniLibs/arm64-v8a/*.so
python3 android-blood/surface.py $V $W/core/exported surface.tsv
# running them: ROOT/system/{bin/linker64,lib64/lib{c,m,dl,log,c++}.so} from the image's /system/{bin,lib64}/bootstrap and lib64, with debugfs
python3 -I android-blood/super.py system.img system.ext4
(cd mac/differential && cargo build --release --locked)                                            # vb-mac-cases: the Rust's answers
$B/aarch64-linux-android31-clang -O2 -I$W/core mac/blood-ffi/test.c -Llib -lvulti_blood -rdynamic -o test
vb-mac-cases 1 1 PART | qemu-aarch64 -L ROOT -E LD_LIBRARY_PATH=lib:/system/lib64 ./test
$B/aarch64-linux-android31-clang -O2 -I$T android-blood/tc_live.c -Llib -ltailcat -o tc_live
checks/net/tailcat-peer/loopback.sh android-blood/live.sh qemu-aarch64 ROOT tailcat-peer tc_live BLOOD_LIB_DIR GO_LIB_DIR SCRATCH
```

## Downloaded

| What | From | SHA-256 |
|---|---|---|
| NDK r29 | dl.google.com | `4abbbcdc842f3d48...` (SHA-1 `87e2bb7e...`, as Google's index) |
| Android 12 arm64 system image, r03 | dl.google.com | `75e18261311189a6...` (SHA-1 `1052df2d...`, as Google's index) |
| Blood 0.0.23, 0.0.25, linux-x86_64 | upstream's releases | `22bc7b4896607dfc...`, `0c5e90877eda2a17...`, as its SHA256SUMS |
| qemu-user 8.2.2 | Ubuntu's archive | `f55e603fcebde493...` |
| JNA 5.17.0, camera-core 1.4.2 (packages the app declares) | Maven Central, dl.google.com | `4dbeffffa665d97a...`, `bbca13760ce15875...` |

By their own tools, checked by those: Rust's Android standard libraries for arm64 and x86_64, cargo-ndk (the app's README asks for it), the crates of the app's lock files, tailcat v0.8.0 (`b9491c13`) with its Go modules and those of `checks/net/tailcat-peer`, upstream's `cbor`. For the ONNX Runtime build that then failed: its source (`fab30a46`) and the four Python packages its script pins; it was told that it may run as root, in a copy of the script.
