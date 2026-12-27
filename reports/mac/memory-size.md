# Memory and size of the library, Blood beside the Rust

2026-12-27, Linux x86-64, Blood 0.0.22's own back end. An experiment: nothing ships. macOS's allocator is another: these figures say where to look, not what a Mac shows.

## Memory, a vault of 10,000 logins (a log of 30 MB)

MB more than the process had with the slot's bytes read. Each side in a process of its own, two runs within 1 MB. The core alone: Swift's own copies are the same on both sides and are not in it.
`speed memory make <file> 10000`, then `speed memory rust|blood <file>` (`mac/differential/examples/speed.rs`). "Peak" is the most within that step.

| | Rust | Blood | Blood, with both patches |
|---|--:|--:|--:|
| the log read | 31 (peak 60) | 36 (peak 36) | 36 |
| the first reconcile, its answer held | 117 | 151 | 112 (peak 151) |
| at rest: the list and its index | 119 | 151 | 114 |
| after a reconcile again (each save makes one) | 152 (peak 152) | 185 (peak 208) | 129 (peak 191) |
| locked | 152 | 128 | **91** |
| locked, the log and the vault ended too | 152 | 128 | 91 |

**Blood holds a quarter more at rest than the Rust, and that is mostly not in use.** With what is freed given back to the system (`malloc_trim`, `TRIM=1`): 112 against 107 at rest, 113 against 121 after a reconcile again. After a lock and with all ended: 13 against 5.
Opening the records on all cores is 5 MB of the 151.

Two patches, neither on main:

- `step7/trim-opened.patch`, the port `blood/vault`. `trim_opened` copies every entry the session keeps at each reconcile, also when none goes, as is the rule; the Rust's `retain` moves none. With it nothing is copied then: a reconcile again 116 ms instead of 143 at 10,000 logins, and 12 MB less at the peak. The answers are the same: `reconcile`, `activity`, `log`, `list`, `hold`, `sharing`, two seeds, both back ends, 0 wrong. Its broken copies and the harness are the port's session's.
- `step7/give-back.patch`, this library. After an answer of over 1 MB, and at the end of a session that has read 4,000 records or more, it gives free memory back (`std.mem.trim_heap`; on macOS `malloc_zone_pressure_relief`). On Linux Blood then holds less than the Rust at rest, after a save and locked; the peak within a reconcile stays higher (191 against 152).
  It costs 15 to 27 ms a reconcile: one with a login changed 0.65 of the Rust's time at 10,000 logins, not 0.55; a lock 0.62, not 0.54. **Not proposed for main until a Mac has measured it**: it may gain nothing there. With both patches: `reconcile`, `activity`, `log`, `hold`, one seed, both back ends, 0 wrong in 177,016 cases; the search of memory clean; the app's calls as they were.

Tried and dropped: opening the records 1,024 at a time. No less memory, and the first reconcile was slower (0.18 of the Rust's time, not 0.14).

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
