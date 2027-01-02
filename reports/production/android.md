# The Android release build

2026-12-30, by a worker of the release session; branch `vulti-wip/release-android-2` (00f2cc17, on `release-2`), not on main. Since this page was written, on that branch: a separate app no longer claims `https://vulti.org/c` as a verified link (it does with `REPLACES_RELEASED=yes`), and both packages carry `NOTICE` and `THIRD-PARTY-NOTICES.md` in `assets/`; after those two changes only `android/ui_shell/tests/release.sh` was rerun (21 refusals, same bytes from two folders), not the real library. What `sh release/build.sh android OUT` makes, what was run and what was only read. **A rehearsal:** the compiler here was
the patched 0.0.25, not `release/pins`' 0.0.27, on which main does not build yet, so the packages are named `REHEARSAL-…` and are for
nobody. Nothing was signed for distribution, installed, uploaded or run on a phone. Test vaults only; no cryptographer has read any of it.

## What comes out

    VULTI_ANDROID_ID=<application id> VULTI_APP_NAME=<name> sh release/build.sh android /somewhere/new

`<name>-android-<VERSION>-<BUILD>-arm64-v8a-unsigned.apk` (aligned to 4 bytes, the library stored on 16 KiB pages, ready for `apksigner`)
and `….aab` (one module `base`, ready for `jarsigner` and Play), with `SHA256SUMS`. Both hold the same files: the manifest and resources
(`aapt2`), `classes.dex` (`javac`, `d8 --release`), `lib/arm64-v8a/libapp.so` (Blood, stripped) and the translators' words of
`vultisig/vulti` at the pinned commit. `versionCode` is `BUILD`, `versionName` is `VERSION` of `release/version`, in test builds too
(the manifest's own `1` and `0` are replaced). Not debuggable, no `testOnly`; minimum API 31, target 36.

The tools are `release/pins`': platform 36 revision 2, build tools 36.0.0, NDK r29, bundletool 1.18.3, each fetched by
`release/tools.sh` and refused with another SHA-256; the environment's `ANDROID_HOME` is not used. The JDK is not downloaded: any
JDK 17 (17.0.21 here). bundletool's sum is of the file its release URL gave; I had no second source for it.

## The switch on Android

| A test's | In a test build | In a release build |
|---|---|---|
| the file `local-only` in the app's folder, which moves the phone to the tests' network (`_vbuitest._tcp`, no tailcat) | `android/ui_shell/tests_road.blood` | `in_release/tests_road.blood` in its place: nothing is asked of the folder. Neither string is in the library (read back) |
| the text of a trap, written to logcat by `phone.c` | as it was | `-DVB_RELEASE`: the trap's number alone |
| `TEST_KEYS` (keys in a file), `TEST_BROWSER`, `EMULATOR`, `UI_TREE`, `APP_ID`, another `ABI` | taken | refused by `workspace.sh` and `apk.sh` |
| `aapt2 --debug-mode` (`android:debuggable`) | set | not set; the package is read back and refused if it can be debugged or is marked a test's |
| the key made here (`CN=test`) and `apksigner` | signs | no key is made or read (`VULTI_KEYSTORE…` are refused); a signed package is refused |
| the id `com.vulti.blood`, the labels `Vulti Blood` and `Vulti` | the tree's | `VULTI_ANDROID_ID`, `VULTI_APP_NAME`, no default; a lab's, the test builds' or the released app's is refused |
| `VULTI_WORDS`, `VULTI_LANGUAGE`, `VULTI_DARK`, the driver | not reached on a phone | `blood/ui_app/in_release/` (as on every platform) |

`sh android/ui_shell/tests/release.sh` checks the packaging half of this with a stand-in library: 21 refusals, unsigned, the same bytes
from two folders, and a test build beside it that the check finds.

## Doors and names left, and why

1. **The network identity lies in a plain file** (`app.net_identity.Paper`, store `org.vulti.blood.test`, `entry.blood`). It needs the
   Android Keystore, which is not this work. `release/check.py` finds it in every release build and the build ends with
   `NOT A RELEASE`: that is meant.
2. **The toolkit's own host writes a trap's text into the crash record** (`pkg/ui/android/host/view_jni.inc`, `view_check_trap`:
   `__android_log_assert` with the trap's message), and `native_activity.c` logs four failures with a `%s` of their cause. It is the
   pinned toolkit's C, not this repository's. Read, not changed.
3. **Names that do not come from the environment**, all in code shared with other platforms or in Java: the list's title `Vulti Blood`
   (`blood/ui_app/screens/list.blood`), the local network service `_vultiblood._tcp` (`core/way_out.blood`), the Java package
   `com.vulti.blood` (class names in the dex and in `phone.c`; the application id is another), `"Vulti"` as the passkey account's name
   and as the User-Agent (`Passkeys.java`, `Phone.java`), and the words' own "Vulti: …".
4. **The manifest claims `https://vulti.org/c` with `autoVerify`**: the released app's domain. A separate app (decision 73) is verified
   for it only if that site's `assetlinks.json` names this app's id and signing certificate. The owner's to decide.
5. `Main` takes the extra `handed` from any app: by design ("nothing waits"), it carries nothing. `FillActivity` and `PasskeyActivity`
   read extras and are not exported.
6. `android.permission.CAMERA` implies `android.hardware.camera` as required (aapt2's badging says so): Play would hide the app from
   devices without a back camera although the manifest marks `camera.any` as not required. Not changed.

## Same commit, same bytes

Run: `release/build.sh android` twice at `fb0b7099`, from two clones in two folders (`/opt/rel/wt-android` and
`/opt/rel/andr/elsewhere/deeper/second-checkout`), to two folders, each with an empty compiler cache of its own.

| | SHA-256, both builds |
|---|---|
| `.apk`, 14,587,135 bytes | `bc18da0d8c425543d5488be54329e9b7e0be21effd3bcd5435465abc3a6baf0c` |
| `.aab`, 8,225,011 bytes | `c1a7171b183a72af396f9296f6d66aa62f2c1feac4716cef507747bc6a7fb5a2` |
| `libapp.so` as Blood made it, 14,164,344 bytes | `c2c1f16639791aa8fb9b79818ce0cc34ef214e1ec7ad3d528ba413297090018c` |

Nothing differed. What made that so: sorted lists for `javac` and `d8`; `aapt2 compile` run from the resources' folder (a bundle's
resource table otherwise names the folder it was built in); every zip entry written by `android/ui_shell/pack.py` in name order at the
commit's time; bundletool's own zip written once more the same way. Not compared: another machine, another JDK 17 update, the 0.0.27
compiler.

**The compiler is not the bytes the reports name.** `reports/fork/fork-0.0.25/setup.sh fork` at `f81cf33e` gave SHA-256
`1b2eafdb69a2595da299b2b5850f9a6194a252d7ce94e447ff24f9889ac35e82` here, twice from nothing (2 and 3 jobs), not `901550667b71c4a2…`.
The seed is the one the script checks. Cause not found. Its std store is of `f29d7ce1` (`vulti/cloud-ui-0.0.25`): the Android toolkit
`70cbb1b1` calls `std.crypto.reserve_wiping` and `wipe_spare`, which the std of `f81cf33e` does not have (`reports/review-2026-12-30/fork.md`, 2).

## The check

| Build | `python3 release/check.py android APK AAB` |
|---|---|
| release (both) | 349 files, 43 needles: **1 found**, `org.vulti.blood.test` in `libapp.so` of each package (door 1); 0 other faults |
| test, same commit (`workspace.sh`, `blood build`, `apk.sh` with the lab's names) | 352 files: **5 found** (`local-only`, `_vbuitest._tcp`, `org.vulti.blood.screens`, `org.vulti.blood.test`, the key `CN=test`) and 4 other faults (APK and bundle each: can be debugged; the id `com.vulti.blood` is a test build's). `--must-find 5` passes on it and fails on the release |

New needles in `release/forbidden.tsv`: the name of the key `apk.sh` makes, the SDK's debug key, the preview's label. New in
`check.py`: a bundle's manifest is read (through bundletool), and an application id that is a test build's is a fault.

## For the owner: signing

Neither file is signed. With the SDK's build tools 36 and a JDK, and keys that never come near the repository:

```sh
# the APK, for a phone or a store that takes APKs: v2 and v3 signatures; the alignment stays
apksigner sign --ks <keystore.jks> --ks-key-alias <alias> --out <name>.apk <name>-unsigned.apk      # asks for the password
apksigner verify --verbose --print-certs <name>.apk && zipalign -c -P 16 4 <name>.apk

# the bundle, for Play: the upload key (Play signs what phones get with the app signing key it keeps)
jarsigner -keystore <upload.jks> -signedjar <name>.aab <name>-unsigned.aab <upload-alias>            # asks for the password
jarsigner -verify <name>.aab
```

Tried here on copies with a key made outside the repository and deleted after: `apksigner verify` said v3, the alignment held,
`jarsigner -verify` and `bundletool validate` passed. `jarsigner` warns that the zip records file permissions; they are not used.
From the bundle, `bundletool build-apks --mode=universal` cut an APK with the library in it (the build does this each time).

## Not done

- **x86-64 for the phone: for the store's bundle alone, asked for by name.** The released phone's bundle has `arm64-v8a` and `x86_64` (some Chromebooks). `VB_ANDROID_X64=yes sh
  release/build.sh android OUT` puts that half into the `.aab`, by the pinned compiler's `android-x64` and the NDK's clang; the `.apk` stays arm64 alone, and the phone's library is the
  same to the byte with the half and without. What a device fetches, 27.15: a phone 8.3 MB as before, an x86-64 one 8.6 MB; the bundle 16.4 MB in place of 8.3.
  What it rests on: the security session's reading of its cryptography's machine code, for this compiler and source (a change there needs a new listing:
  `reports/crypto/listing-android-x64` on `vulti-wip/listing-android-x64`); the 15 memory searches on the core, static, on x86-64 Linux, not on Android; start, vault, lock, unlock
  and Get on an emulator of Android 14. Not tried: a real Chromebook.
  Hiding the key in a picture is long work on a slow machine: 103 s there against 88 s for the plain Linux build on the same one, 31 s on a Pixel, under 6 s on a Mac. So the build
  refuses this half until the app says "This can take a few minutes" at that step.
- **Wear OS.** Read, nothing built. There is no source of a Wear app here: `wear/lib.sh` makes `libvulti_ffi.so` (UniFFI's symbols over
  the Blood core) and `wear/app.sh` puts it into the *released* watch APK, built elsewhere by Gradle from `vultisig/vulti`, and signs it
  with a key made there. A release package would need: (1) the watch app's Kotlin and Gradle build, or the released unsigned APK as a
  pinned input; (2) `armeabi-v7a`, which the released watch ships beside `arm64-v8a` because many watches take 32-bit apps alone: the compiler
  has no such target yet (`android-armv7` is a patch not merged, `reports/fork/armv7.md`); (3) the release form of `app.sh`:
  no key made, unsigned out, an id from `VULTI_ANDROID_ID` (the released watch is `org.vulti.app`, which decision 73 forbids),
  `versionCode` 1,000,000,000 + `BUILD` as the released watch counts, and a bundle; (4) a watch: none has run any of it.
  The standalone Blood preview (`watch/wear-preview`) draws screens and is not the paired app.
- The Keystore for the network identity; the pinned 0.0.27 compiler; a phone.
