# Android host checks on Linux

The run at app commit `42c305b6` used Android toolkit `4e5b53af`, Blood 0.0.25 from `f81cf33e`, std store `e480e909` and OpenJDK 21.0.13. These are component checks with synthetic input. No signing, installation, vault or device was involved.

## SDK checks

All 17 Java host sources (12 phone, four shared toolkit, one Wear fixture) compiled with Java 17 source and target settings against Android platform 36 revision 2. The compiler reported deprecated API use. The JVM form test returned 45 good and zero bad. The test classes are kept out of the DEX inputs.

| Host | D8 minimum API | Unsigned DEX bytes | Linked resources and manifest bytes |
| --- | ---: | ---: | ---: |
| Phone | 31 | 206,752 | 80,954 |
| Wear preview | 28 | 102,228 | 2,013 |

D8 and AAPT2 used Build Tools 36.0.0. The resource column measures the archive from the resource linker. Do not treat the sum as a download size. These checks omit the native Blood library, word packs, signing and final packaging. The Wear fixture has no paired-device session.

The native source check compiled six arm64 phone objects at API 31 and five Wear objects at API 28 twice, with Clang 19.1.7 and the NDK’s Clang 21.0.0. Both used Android NDK r29 C headers. The phone adds its JNI bridge to the five shared host sources. A relocatable object check cannot prove that the full application links or starts. Check both the phone and the watch on actual hardware, including the watch ABI and renderer support.

## Repeat

Use a JDK with the compiler module, an Android SDK containing platform 36 and Build Tools 36.0.0, and the NDK. The two application workspace directories must be empty beforehand. Set `BLOOD_SRC` and `BLOOD_STD_STORE` as in the phone README, and `ANDROID_HOME` and `ANDROID_NDK_HOME` for the local Android tools. Leave emulator overrides unset.

```sh
sh android/ui_shell/workspace.sh "$PHONE"
sh watch/wear-preview/workspace.sh "$WEAR"
sh android/ui_shell/tests/sdk.sh "$PHONE"
sh android/ui_shell/tests/native-host.sh "$PHONE" "$WEAR"
```

The SDK test uses the phone workspace's toolkit Java sources for both hosts, which matched the Wear preview toolkit in this run. The native test defaults to the NDK's Clang. Set `ANDROID_CLANG` to an absolute compiler path to check another version with the same NDK headers.

## Tool downloads

Fetched from [Google’s Android SDK repository](https://dl.google.com/android/repository/) on 2026-12-29. Archive checksums matched the corresponding entries in Google’s repository index. Only selected SDK and NDK components were extracted. None of the tools is an application dependency.

| File | Version | SHA-256 |
| --- | --- | --- |
| `repository2-3.xml` | Google repository index snapshot | `352f67bfc17d846b95cd794866e6d13ee234ea20a2f4b37370471b78794f5665` |
| `platform-36_r02.zip` | API 36 revision 2 | `37607369a28c5b640b3a7998868d45898ebcb777565a0e85f9acf36f29631d2e` |
| `build-tools_r36_linux.zip` | 36.0.0 | `5d9ac77fb6ff43d9da518a337b4fcf8f9097113df531d99ccefe80ef7ce8250b` |
| `android-ndk-r29-linux.zip` | 29.0.14206865 | `4abbbcdc842f3d4879206e9695d52709603e52dd68d3c1fff04b3b5e7a308ecf` |
