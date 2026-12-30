# The Wear OS app built from source

2026-12-30, for decision 73. `wear/release.sh`, one command; `wear/release.gradle` gives Gradle what is otherwise than in the released app. **An unsigned package for tests until the points under "For the owner" are settled.** No cryptographer has reviewed the core, no real watch has run the app.

**What it is:** the released app 26.9 (`fd40ba83`: its Kotlin, words and resources, compiled here, no file changed), the Blood core as its only native library but JNA and one of AndroidX, an application id of its own.

```sh
mac/blood-ffi/build.sh --with android/core --target android-arm64 -o CORE            # the fork's compiler, android NDK 29.0.14206865
wear/release.sh --app VULTI_AT_v26.9 --pin VULTI_AT_3f6bfc16 --core arm64-v8a=CORE --id ID --label NAME --version NAME --code N -o OUT
```

**It ends with 3** when all is built but must not be given to people, and says why; with 1 or 2 when nothing is built. The app's commit is `VULTI_SRC` of `release/pins`, once that file is there. `wear/verification-metadata.xml` has the SHA-256 of the 356 libraries and plugins Gradle takes, as they came from Google's and Maven's servers on 30 December (not compared with another source): another file stops the build, tried with one number changed. After a change of versions: `--write-verification-metadata sha256`, and look at what is new.

**What built the core decides the machine code:** the same source gave another arm64 file with clang as the back end than with the pinned libLLVM 20.1. So the core's folder has a file `built-with` (compiler, libLLVM, clang, source, with SHA-256), which goes into `built.txt`; without it the script ends with 3.

**For an emulator:** `WEAR_FOR_EMULATOR=yes` makes the package debuggable. An emulator has no wrist sensor, and the released app helps no vault without one but in a debuggable build. Never for people: it ends with 3.

It leaves `watch-unsigned.apk`, `watch-unsigned.aab`, R8's `mapping.txt` and `built.txt` with sizes and SHA-256. It signs nothing, reads no key, uploads nothing. It looks into what came out and stops when: the id, version or ABIs are others; it asks for a permission more than Bluetooth's two; it is debuggable or signed; the library is not the one just made or exports a name that the app's Kotlin does not have; a network library or a test part is in it. It refuses a checkout with changes and any other commit. The released app's id it takes only with `REPLACES_RELEASED=yes` in the environment (decision 74) and a version code above the released 26.9's.

**Tried** with the core on 0.0.27 and a made-up id: APK 4,121,108 bytes, bundle 4,670,882; the same under the released id for decision 74: 4,121,092 and 4,670,834. The three refusals (released id unasked, code 9, a name with a quote) were seen. On 0.0.25 **two builds in two folders gave the same bytes**, both files. Both were signed with a test key, installed and started in an emulator (`../production/watch-wear.md`, "Upgrade and back"). Not tried: another machine; Gradle without its cache.

## For the owner

- **The application id.** Google Play lets a watch app share a listing with the phone app only under one id, as the released two do: so it is the id of the Blood phone app. The watch's version code is a billion over the number given, also as released.
- **The name.** `--label`: a store takes no second app named Vulti. The app's own sentences still say "Open Vulti on …" for the phone app.
- **The key**, the listing, Play's forms.
- **32-bit watches** get nothing until armeabi-v7a is built.

## Beside the released app on one watch

The Bluetooth service is the released one's, without the app's id. A watch app offers it only while it is in front, so of two watch apps the one on the screen answers, to either phone app. Nothing else is shared: files and Keystore belong to the id. The two apps taking turns with one phone are run in `checks/wear/moves`, over pipes and not Bluetooth.

## Still owed

- `THIRD-PARTY-NOTICES.md` is on main and in the app's assets; the app has no page that shows it. With it and `built-with`, `wear/release.sh` ends 0: its own checks pass. That says nothing of the rows in `../production/watch-wear.md`.
