# "locked: only this device's piece": what a locked browser query gives

2026-12-25, Linux x86-64 cloud container, at `align-core` `3f6bfc1`. Files: `locked-code/`. The fix is the branch `harden-locked-code`, as patches. `DesktopLoopbackTest.browserFillsTheCodeOnlyWhileUnlocked` had failed once, and its message did not say whether the 2FA code was missing or whole.

## Answer

**No whole code was ever given while locked, in 4,026 tries under load.** A way for the code to go **missing** was found and forced. It is most likely what the one failure was; that cannot be proved, as its message did not say.

| Run, eight or six at a time, load 14 to 28 | Tries that got to the query | A piece only | No code | Whole code |
|---|---|---|---|---|
| `align-core` `3f6bfc1` | 2,026 | 2,026 | 0 | **0** |
| the tip of `harden-setup-roster` | 2,000 | 2,000 | 0 | **0** |

Each try asks twice, at once after the lock and 0.4 s later, and looks at what the page gets (`BrowserRequests.credential`): never `totp`, always `codeElsewhere`. `CodeProbe.kt` prints the piece's number, its length and whether it equals the whole secret, never a code or a secret. (Six more tries on the base ended in the setup race of `setup-fault.md`; at the tip, none.)

## How the code goes missing

`QuickTier.noteEntries` (`Quick.kt:874`) runs after every sync. It asks once whether the session is locked, and then has the core make this device's piece of each code. If the vault locks in between:

1. `VaultSession.lock` destroys the unlocked session, so `codePieces` throws. Its fallback takes the codes out (`VaultSession.kt:241`): the safe way to fail.
2. `QuickTier.locked()` has already run, so nothing forgets what is noted after it.
3. The rebuild that follows every note then writes a store in which the login has no code.

A locked Get and the browser then find the login with **no 2FA code**, until quick access is next rebuilt. Nothing leaks and the vault itself is not touched.

Forced by `LockDuringNoteTest`, which holds the note at that point while the vault locks: "expected piece 1, whole false, but was: no code", with `vulti.rust` on and off (this code is not switched). It is the engine's code, so Android, Windows and Linux.

**By reading, a whole code cannot get there**: both apps that call `noteEntries` pass the session, so the store gets this device's piece or nothing. The exception is by design: a code the user keeps on one device (`Totp.alone`).

## The branch `harden-locked-code`

Two commits on `3f6bfc1`, as `vulti-admin`; **not pushed**, kept in `locked-code/branch/` (`git am` of the two gives the tested tree, checked).

1. `LockDuringNoteTest`, and `browserFillsTheCodeOnlyWhileUnlocked` now says the piece's number, or "no code". At this commit the forced test fails, `vulti.rust` on and off.
2. The fix, one line in `Quick.kt`: ask again whether the session is locked, inside the lock and before anything is noted. The forced test passes, on and off.

Why that is enough: `VaultSession.lock` marks the session locked before it destroys the unlocked vault, so pieces that could not be made because of a lock are always followed by "locked" here. A lock that comes after the second check calls `QuickTier.locked()` later, which forgets what was noted.

**Suites at the tip `a619da7`**

| Suite | On | Off |
|---|---|---|
| fmt, clippy `-D warnings` | clean | |
| Rust, debug | 743 passed, **2 failed**, 15 ignored | |
| Rust, release | not run again: `crates/`, `Cargo.toml` and `Cargo.lock` are the same objects in git as at `harden-setup-roster`, where it gave 752 passed, 0 failed, 8 ignored | |
| Long convergence test | passed | |
| Desktop | **426 passed, 0 failed** | **426 passed, 0 failed** |
| Android unit (ONNX stand-in, no `checkNativeLibs`) | 39 passed | 39 passed |
| Engine all / retireddecoy / item | **1 of 1494 failed** / 107 / 112 passed | **1 of 1494 failed** / 107 / 112 passed |

Desktop has 426 tests: 424 of `align-core` and the 2 new ones. Each failure also happens at `align-core`, by my own rerun there:

- Rust, debug: the two known tests of `protocol_wipes.rs`.
- Engine: "silent guest", the 3,500 ms limit. The second commit of `harden-setup-roster` widens it; this branch does not have that commit.

Run one at a time, but for two things: the Rust suite ran at the lowest priority beside the second desktop run, and the two engine runs overlapped. A first engine run with the switch on was stopped by mistake at 1,407 checks; the table has the full run after it. The desktop runs had none of the "ChoosePicture" timeouts that `harden-setup-roster` had with three suites side by side.

**Together with `harden-setup-roster`**: the two merge without a conflict. On the merge, `RosterOrderTest`, `LockDuringNoteTest` and `browserFillsTheCodeOnlyWhileUnlocked` pass, on and off, and so does the engine test's `prev` part with "silent guest". The full suites were not run on the merge.

## Swift

**No such gap, by reading.** A Swift lock does not destroy the unlocked vault: `VaultSession.unlocked` is a constant (`VaultSession.swift:30`), `UnlockedDevice.lock` (`UnlockedDevice.swift:329-343`) does not touch it, and a rebuild that is running holds the device, so its pieces can still be made (`UnlockedDevice.swift:762-784`). The fallback that takes the codes out (`UnlockedDevice.swift:161-164`) is there for other errors. Not run.

## Needs a Mac

Nothing is changed in Swift. To check the reading: lock while a rebuild runs, then Get a login with a code; it must still say that the code is on the other device.
