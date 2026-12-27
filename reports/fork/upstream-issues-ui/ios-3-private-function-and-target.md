<!-- DRAFT, not posted. Not searched for duplicates. Needs the coordinator. -->
**Title:** std on iOS: `__getdirentries64` is private there; and no `@target(os: "ios")`

**Problem**
1. `std.os.FdAtSys.getdirentries` and `std.sys.FsSys.getdirentries` are `__getdirentries64` on every Apple target. On iOS it is no public function, and App Review refuses programs that name such ones. Any program that lists a folder has it.
2. `@target(os: "macos")` is true for iOS, watchOS and the others too. A package with a macOS part (IOKit, `SecCode`) compiles for iOS and fails when the app is linked; its source cannot say otherwise.

**Proposed behavior**
1. `fdopendir` and `readdir` on the Apple app targets.
2. A word for them, for example `os: "ios"`, or `"macos"` for the Mac alone with a word for all of Apple's.

**Alternatives**
A build script that leaves files out, as we do.
