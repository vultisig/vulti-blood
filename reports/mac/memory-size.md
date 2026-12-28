# Memory and size of the library, Blood beside the Rust

2026-12-27, Linux x86-64, Blood 0.0.22's own back end. An experiment: nothing ships. macOS's allocator is another: these figures say where to look, not what a Mac shows.

## Memory, a vault of 10,000 logins (a log of 30 MB)

MB more than the process had with the slot's bytes read. Each side in a process of its own, two runs within 1 MB. The core alone: Swift's own copies are the same on both sides and are not in it.
`speed memory make <file> 10000`, then `speed memory rust|blood <file>` (`mac/differential/examples/speed.rs`). "Peak" is the most within that step.

| | Rust | Blood, main at `7cd5c25b` | Blood, on main since `f8f9e39b` |
|---|--:|--:|--:|
| the log read | 31 (peak 60) | 36 | **21** |
| the first reconcile, its answer held | 117 | 151 | 131 |
| at rest: the list and its index | 119 | 151 | 129 |
| after a reconcile again (each save makes one) | 151 (peak 151) | 185 (peak 208) | 154 (peak 154) |
| locked | 151 | 128 | 152 |

That is what the process holds. What is in use is less: glibc keeps what is freed. With that given back to the system (`TRIM=1`):

| In use | Rust | Blood, main | Blood, the branch |
|---|--:|--:|--:|
| at rest | 107 | 112 | **82** |
| after a reconcile again | 121 | 113 | **82** |
| locked, the log still open | 81 | not measured | **61** |
| all ended | 5 | 13 | 13 |

On Linux the branch holds 10 MB more than the Rust at rest and is level with it after a save and locked, while it uses a quarter to a third less. **On a Mac it is under the Rust in all four columns** (MB of footprint, Rust / before / now): at rest 122 / 139 / **109**, after a save 180 / 214 / **162**, locked 180 / 212 / **160**, the most in the first reconcile 193 / 212 / **155**. In use it is still over it at rest (63, Rust 56) and locked (42, Rust 34), of which 17 are the pool's threads.

What the branch changes; the answers and the bytes written are the same:

- `blood/sync/held.blood`: a log holds each record as its bytes and not as their hex text: 15 MB for 30. A text that is no lowercase hex of whole bytes, which only a damaged log has, is kept as it is. **It costs time beside the version before it, on a Mac:** `VaultLog.fromBytes` 4.7 ms (3.3), `toBytes` 4.6 (4.0), the end of a session 1.29 (1.13). All stay under the Rust: 0.96, 0.36, 0.75 (`reports/handoff/mac/speed-mac-6.md`).
- `blood/sync/reconcile.blood`: the lists of all entries are made at their size. An entry is 1.2 KB before its texts, so a list that doubles took 19.5 MB where 11.5 do, and left as many behind on its way.
- `blood/vault/session.blood`, `trim_opened`: nothing is done when no record goes, and those that stay are moved, not copied, when some do; a list that was more than twice as long is made anew. This is in the place of `trim-opened.patch`.
- `mac/blood-ffi`: a first reconcile opens 1,024 records at a time, read where the log has them.

The first reconcile of this file is of 10,000 logins that a locked device saved (each is sealed anew), not of a vault as it lies on a disk: the worse case of the two for memory.

Dropped (decision 56, speed a person feels before memory): giving free memory back after a large answer. It did nothing on a Mac and cost 15 to 27 ms a save.

On a Mac about 17 MB more counts as in use: a block of 1 MB for each worker thread of Blood's pool, taken when the thread starts and mostly never touched (`reports/handoff/mac/speed-mac-5.md`). A mend belongs in Blood's runtime.

## Size

A shared library with the library's 330 calls and what they reach, stripped (`--gc-sections`), against vulti-ffi built the same way (release, LTO; 720 names of UniFFI's in it):

| | Rust | Blood, own back end | Blood, clang |
|---|--:|--:|--:|
| stripped, bytes | 8,447,976 | 6,184,760 (**0.73**) | 6,233,912 (0.74) |
| of it code | 7,249,177 | 4,798,256 | 4,857,840 |

Not quite the same: 24 of UniFFI's 333 calls have no Blood export (nobody in the app makes them), and UniFFI's own scaffolding is in the Rust's.
579 KB of Blood's is `.blood_blame`, the runtime's table for reports of a trap: whether it can be left out was not looked at.

By part, KB of code and tables, own back end (names in the linked library, 5.5 MB of the 6.2):

| Part | KB | Part | KB |
|---|--:|---|--:|
| Blood's std, all that is used | 1,556 | `quick` | 118 |
| drops, copies and the runtime, of all parts | 1,064 | `idscan` | 63 |
| `mac.*`, this library's layer | 1,075 | `code_import` | 60 |
| `vault` | 283 | `actlog` | 39 |
| `picture` (the hidden picture) | 253 | `health`, `usage`, `password_import`, each | 29 |
| the exports themselves | 223 | `sshroot`, `pairing`, each | 27 |
| `key_shares` (the curves, sharing, JSON) | 199 | `sites`, `behind`, `item`, `csv`, `passkey`, each | 22 |
| `sync` | 177 | `login_page`, `emergency`, `totp`, each | under 21 |

In the layer the largest are grants 110, pairing 99, sharing 91, list 78, activity 76, log 62, quick 60.
