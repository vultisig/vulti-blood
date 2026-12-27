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
| `reconcile`, `mirror`: two versions of one entry with one date | either's change time, by chance: two runs can differ | always the one read last |
| `mirror` | a code with an empty secret and no piece number is copied | copied without the code. No call gives out such a code |
| `reconcile` | opens records as it goes | opens them all first, then asks for room. Same answer |
| `EntryIndex`, two threads at once | the second waits | it waits half a second at most, then the call fails |
| `entryIndex` while its session is being ended | an index that is empty | none |
| `sealSharePackage`, `sealLoginGrant` | leave the plain JSON in freed memory | wipe it |
| `ownIdentity`, `SessionResponder.init` | stops when `publicKey` is no point | asks the identity for `pqSeed` as well, then gives the same error (the seed's own if that is refused too) |
| `SessionInitiator.init` | draws, then asks for the public key | asks first |
| `sealEmergencyKey`, `sealEmergencyCode`, the decoy's two, `isEmergencyKey`, `EmergencyKey.open` | the whole text of the code is left in freed memory, made or scanned, and so are the passphrases given (`String`s that are dropped, `lib.rs:2567`, `2742`, `2763`; read, not measured) | wiped. **For the owner:** the text is sealed under its passphrase, but it is the key's carrier, and the passphrase can lie beside it |
| `newLogin`, `totpFromSecret`, the vault's name in four calls, what is typed for Get | freed as they are | wiped, a short one on the stack too; 32 calls with sites, labels, folders or files' names leave copies as the Rust does (`mac/blood-ffi/residue_calls_allowed.h`) |
| `SessionInitiator`, when it ends | the QR's text is left in memory | wiped |
| `keepDecoyActivity` with one log twice | waits for itself for ever | an error. The app never does it |
| `keepDecoyActivity`, two versions of one entry with one date | any of the two gives the change time | the one read last |
| `openActivityBox` | a cell is done at the first mark that fits | all marks are looked at: same answer |
| `addActivity`, `keepDecoyActivity`, `createDecoy`, seals: no random bytes from the system | a panic | an error, or the end of the app where the call cannot throw |
| `QuickStore` calls that save or rebuild | the store is locked while the device's key answers | the store is free while the key is asked, and the save is done after. Of two saves at once the order is that in which the key answered |
| `QuickKeyMemo.count` during a rebuild | grows with each answer | grows at the end. The app asks it once, for "more than none" |
| `QuickKeyMemo.clear` during a rebuild | asks again for the sites that were cleared | the memo keeps the new answers only |
| `QuickKeyMemo.seal` | points in the order of a hash map | in their own order; each opens the other's |
| `upsert` on a slot that is damaged | the device's key is asked once, then the error | asked twice for one point (one approval), then the same error |

"The same" holds for size too: in the locked store, the decoy's box and the name slots each answer has the Rust's length, bytes and draws. Time was not made equal: `step6/activity.md`, OWNER.

No call is known to be worse than the Rust. Short passwords that stayed in freed memory after a lock are mended (`../crypto/short-texts.md`).
