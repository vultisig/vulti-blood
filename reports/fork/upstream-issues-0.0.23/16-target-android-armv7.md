Title: [compiler] Android: a static library for 32-bit ARM (`armeabi-v7a`)
Labels: enhancement

**Problem**
`android-arm64` is the only Android target. Many Wear OS watches run 32-bit apps only, and an app for them is published with an `armeabi-v7a` library beside the `arm64-v8a` one. `--target armv7a-linux-androideabi` is an unrecognized target. Read on 0.0.25 (427981f4) and dev (fa9bf527).

**Proposed behavior**
`blood build PKG --release --emit staticlib --target android-armv7 -o libfoo.a` (triple `armv7a-linux-androideabi28`), and `cdylib` if it comes at no great cost. As far as I can see from the sources it needs:
- a new `TargetArch`, with 32-bit pointers on a native system;
- the soft-float AAPCS of `armeabi-v7a`;
- Bionic's 32-bit structures and system call numbers;
- 64-bit atomics through `ldrexd` and `strexd`.

`u64` and `u128` arithmetic should not be in the way: LLVM 18 turns a `u64 * u64 -> u128` product into 14 instructions with `umull` and `umlal`, without a library call.

**Alternatives**
Ship that library from another language, which is what apps with a Blood core have to do now.

Is this something you would want, or is 32-bit ARM out of scope? Either answer helps.
