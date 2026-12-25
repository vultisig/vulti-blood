# "locked: only this device's piece": what a locked browser query gives

2026-12-25, Linux x86-64 cloud container, at `align-core` `3f6bfc1`. Files: `locked-code/`. No branch was changed. `DesktopLoopbackTest.browserFillsTheCodeOnlyWhileUnlocked` had failed once, and its message did not say whether the 2FA code was missing or whole.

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

Forced by `1-failing-test.patch`, which holds the note at that point while the vault locks: "expected piece 1, whole false, but was: no code", with `vulti.rust` on and off (this code is not switched). It is the engine's code, so Android, Windows and Linux.

**By reading, a whole code cannot get there**: both apps that call `noteEntries` pass the session, so the store gets this device's piece or nothing. The exception is by design: a code the user keeps on one device (`Totp.alone`).

## Proposed fix

`2-fix.patch`, one line: ask again whether the session is locked, inside the lock and before anything is noted. The forced test then passes (run with the switch on). Not run with it: the suites. Whoever takes it should also have the original assertion say the piece's number.

**Swift, by reading**: the same fallback, codes taken out (`UnlockedDevice.swift:161`), so it cannot give a whole one either. Whether a rebuild can fall into the same gap was not followed to the end.

## Needs a Mac

- Whether the Swift app can write a store without codes when it locks during a rebuild (`UnlockedDevice.staleEntries`, `quickEntries`).
