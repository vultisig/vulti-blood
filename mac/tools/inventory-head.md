# What the Mac app calls in the Rust core

`vulti-ffi` at vultisig/vulti `3f6bfc16` (`align-core`), 2026-12-26. Read, not run: there is no Swift compiler here. An
experiment; nothing ships.

**How it was made.** `mac/tools/inventory.py` takes the surface from the generated `vulti_ffi.swift` and finds the calls in the
Swift by name and argument labels, with `#if` evaluated for macOS and comments and texts left out. The callable counts equal
those of the generated C header. Where two types have a method alike, the receivers were read and written down in
`mac/tools/receivers.json`. Features, secrets and state were read from the Rust, by hand (`mac/tools/coverage.tsv`).

**"The Mac app"** is the `Vulti` target and its AutoFill extension (`VultiMacAutoFill`). The AutoFill extension compiles the same `Shared/Core`
and calls nothing the app does not. The Safari extension, the native host and the MCP helper do not link the core at all.

**Reading the tables.** Secrets: whether secret bytes go in, come out, or both; an object that holds one counts as in. State: the
call makes, reads or changes an object that lives between calls. † is reached only with `VULTI_RUST` on. Paths are under
`apple/`, `Shared/` left out. Every call site, with signatures: `ffi-inventory.tsv`.

**All the calls are synchronous.** None is `async`: the app runs the slow ones in its own `Task.detached`.
