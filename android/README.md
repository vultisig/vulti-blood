# The Blood core behind the Android app's own Kotlin

An experiment (decision 53): nothing ships, no cryptographer has read any of it. Plan: `reports/android/bindings-plan.md`.

| | |
|---|---|
| `core/` | the 24 calls of vulti-ffi that `mac/blood-ffi` lacks, and their schema: `mac/blood-ffi/build.sh --with android/core` |
| `bindings/` | `libvulti_ffi.so` with UniFFI's symbols over that core, so that the app's generated `vulti_ffi.kt` is used as it is. `generate.py` writes the C from that Kotlin and the schemas, and stops where they differ; `vu.c` buffers, formats, objects; `calls.c` the calls that are not one to one; `build.sh` |
| `checks/` | `twin.c`: a `libvulti_ffi.so` for tests that asks the Rust and Blood the same, with the same random bytes and the same answers of the app's keys, and compares what they say byte for byte. The app's suites, run with it, are the differential |
| `link/` | `link.sh`: Blood archives into one arm64 library that exports only the names given; `size.sh`, `surface.py`, `super.py`: what the size report measures (`reports/android/size-arm64.md`); `live.sh`, `tc_live.c`: the tailcat library against a live peer |
