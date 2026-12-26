# The Swift side of the first slice

**WRITTEN AND READ ONLY, NEVER COMPILED.** The machine this was made on has no Swift compiler. An experiment; nothing ships.

| | |
|---|---|
| `Sources/CVbMac/` | the C module: `vb_mac.h` and its module map. Generated |
| `Sources/VultiBlood/` | `VbMac.swift` (the typed calls, generated) and `VBRuntime.swift` (copied from `bindgen/runtime`, which compiled and ran on a Mac on 2026-12-24 in `reports/phase-5/slice.md`; this copy did not) |
| `App/BloodCore.swift` | for the app's own targets: ten of vulti-ffi's functions with their names and types, answered by Blood |
| `App/make-room.py` | gives those ten another name in a copy of `vulti_ffi.swift`. Run here on the real file |
| `Tests/` | a few known answers |
| `generate.sh` | writes the generated files again from `mac/blood-ffi/mac.toml`; `--check` compares |

The generated files are empty unless `VULTI_BLOOD` is defined, as `Package.swift` does. On a Mac: `reports/mac/first-pass.md`, "Needs a Mac".
