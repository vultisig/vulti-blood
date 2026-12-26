# The Swift side of the Mac app's Blood library

**WRITTEN AND READ ONLY, NEVER COMPILED.** The machine this was made on has no Swift compiler. An experiment; nothing ships.

| | |
|---|---|
| `Sources/CVbMac/` | the C module: `vb_mac.h` and its module map. Generated |
| `Sources/VultiBlood/` | `VbMac.swift` (the typed calls, generated) and `VBRuntime.swift` (copied from `bindgen/runtime`, which compiled and ran on a Mac on 2026-12-24 in `reports/phase-5/slice.md`; this copy did not) |
| `App/BloodCore.swift` | for the app's own targets: what happens when a call fails, and the functions whose parameters differ, by hand |
| `App/BloodObjects.swift` | the core's objects held by Blood: a number, a lock, and a wipe at the end. By hand |
| `App/BloodBridge.swift` | vulti-ffi's other functions with their names and types, answered by Blood. Written by `App/bridge.py`, which stops when a field or a parameter of the two sides differs |
| `App/BloodKeys.swift` | the core's seven classes that hold key shares (KeyShare, SetupSession, ReshareSession, SshShare, SshSignSession, HiddenPicture, EmergencyKey) and the functions that take or give one. Written by `App/keys.py`, which stops when a method or a parameter differs. Only with `VULTI_BLOOD_KEYS`, which no build can set yet: `Vault`, `createVaultUnlocked` and `restoreUnlock` take a key share or an emergency key too and are the Rust's |
| `App/check-calls.py` | holds the labels of every library call in these files against `VbMac.swift`; labels only, no types |
| `App/make-room.py` | gives the core's own functions another name in a copy of `vulti_ffi.swift`; with `--keys` also those seven classes. Run here on the real file, both ways |
| `Tests/` | a few known answers |
| `generate.sh` | writes the generated files again from `mac/blood-ffi/schema`; `--check` compares |

The generated files are empty unless `VULTI_BLOOD` is defined, as `Package.swift` does. On a Mac: `reports/mac/first-pass.md`, "Needs a Mac".
