# Where the Blood core is not the Rust core

Every call of the Mac app whose behaviour differs from vulti-ffi at `3f6bfc16`, however slightly. **Read and tested on Linux; the Swift side only read.** What is not in this list was compared and gave the same bytes, the same errors
with the same words, and took the same random bytes in the same order (`status.md`).

## All calls

| What | Rust | Blood | Can a user see it |
|---|---|---|---|
| Words when a stored or received JSON does not read | serde_json's, with a line and a column | "the JSON does not read" | in an error's text only; the kind (`Malformed`) is the same |
| Two calls on one object at once | both run (`&self`), or wait where the Rust has a mutex | the second waits: the Swift class has a lock | a call that takes long holds the others on that object: `HiddenPicture.hide` (seconds), sealing an emergency key (0.1 s), a big `reconcile`. Calls on other objects run |
| The library fails inside (a trap) | a panic: the app ends, or the call throws an error UniFFI has no case for | a call that can throw throws `Other("Vulti stopped a step that went wrong. ...")`; one that cannot ends the app | never seen in any test. The object lent to that call is lost, unwiped, and answers nothing more |
| When an object's secrets are wiped | when the last reference goes | the same, or at `close` | no |
| An object is 1 of at most 65,536 | no limit but memory | past them a call that makes one throws | no |

## Single calls

| Call | Rust | Blood |
|---|---|---|
| `idFromText` | reads the clock | Swift gives the time, whole seconds |
| `VaultContents.list`, `entryIndex` | lists are numbered 1, 2, 3 | the number is a handle: as before the same for an unchanged list, but large |
| `openEnrollPart`, `sshOpenShare`, and every call that asks a device's key | one call, which calls the key back | two calls of the library with the key asked between; the same checks before and after. If the key refuses, Swift makes the error (`DeviceKey("device key: ...")`), as the Rust writes it |

Six groups are still being compared; what they find is added here (`step6/`).
