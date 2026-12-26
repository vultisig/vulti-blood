# The vault's list: `EntryIndex`, `IndexPick`, `entryIndex` and what a session keeps

EXPERIMENT; no cryptographer has reviewed it. Reference: vulti-ffi and vulti-core `list_model.rs` at 3f6bfc16. `mac/blood-ffi/list.blood`, schema `22-list.toml`.

**13 calls:** entryIndex, EntryIndex.init (`entryIndexNew`), count, pick, passkeys, view, factors, site, folders, filesIn, countIn, filesFound, moved. `only` is a pick's number, 0 for none.
`mac.list.Rows.of` and `mac.list.Lists` (a field of `mac.session.Unlocked`) are for `reconcile`. An index keeps what the Rust's keeps, the last search too: no question reads an entry again.

| | |
|---|---|
| calls, seeds 1 and 2 (part `list`) | 407,987 cases on each back end: 0 wrong, 0 traps |
| a session's lists, seeds 1 and 2 (part `hold`) | 97,836 on each: 0 wrong, 0 traps |
| damaged arguments | 94,898 on each: 0 traps |
| broken copies | 31 of 31 (`list`), 7 of 7 (`hold`) caught, on Blood's own back end |
| deepest stack | 131 KiB (107 without making a vault) |
| `opening`, as the session changed | 24,837 on each: 0 wrong |

- **Part `hold`** gets the entries of the Rust's own `reconcile` through an export of the tests' (`for-tests/list_hold`): it is not in the app's library. Blood's own `reconcile` came later and has cases of its own.
- **Every line of the core's `Rows` and `Index` was reached** (callgrind's line counts of the case program), but `is_empty` and line 1064, which cannot be. The case program also counts what it met. Lines, not every combination of conditions.
- Texts are of some 20 scripts, look-alikes, invisible characters, both sides of U+FFFF, NUL and any character at all. Up to 500 entries a vault, several with one id; 10,000 only in the speed table, where each view was compared too.
- The 31 were run in two goes: 3 of the first set changed nothing that can be seen or never ended, and were replaced; 1 was missed till the cases had a host with two dots at its end.

## Speed
Processor time in microseconds, middle of 101 (1,000) and 31 (10,000) runs, Blood's own back end, Linux x86-64, other programs running. Rust without UniFFI's packing; Blood with reading the frame and writing the answer.

| | Rust 1,000 | Blood | Rust 10,000 | Blood | |
|---|---|---|---|---|---|
| EntryIndex.init | 1917 | 1735 | 25598 | 26546 | 1.0 |
| entryIndex | 1393 | 1458 | 17448 | 19330 | 1.1 |
| view: letters and sites | 29 | 27 | 530 | 347 | 0.7 |
| view: newest first | 28 | 70 | 528 | 1153 | **2.2** |
| view: by label | 21 | 48 | 338 | 744 | **2.2** |
| view: by username | 63 | 89 | 584 | 1003 | **1.7** |
| search "a", most found | 64 | 38 | 1078 | 538 | 0.5 |
| search "bank" | 26 | 19 | 512 | 234 | 0.5 |
| search "bank1" after "bank" | 17 | 21 | 272 | 246 | 0.9 |
| search, nothing found | 22 | 17 | 301 | 187 | 0.6 |
| search "é.mar" | 33 | 27 | 672 | 420 | 0.6 |

Slower where rows are sorted again by a time or a group: the sort calls back for each pair. Of `entryIndex` nearly half is the Public Suffix List, once for each different host. Two earlier runs, with the machine busier, had `entryIndex` at 1.8 to 5 times the Rust; views were as here. Not measured: a Mac, clang, Swift's side.

## Differs from the Rust
- `VaultContents.list` is an object's number, not 1, 2, 3. It stays the same while nothing the list reads changed, as there. 0 when all 65,536 slots are taken: `entryIndex` then gives nil.
- An index has its own copy of the rows; the Rust shares one.
- One index asked by two threads: the second waits, half a second at most, then `CLOSED`. An index that a trap lost makes each call wait that long.
- A session that ends while `entryIndex` is making its index: nil, where the Rust gives an emptied index.
- An index whose session ended answers as an empty vault's, as in the Rust, also when it was being asked: 400 sessions ended while 4 threads asked. With the check for that taken out the test fails.

## Left in memory
`residue_list` finds 0 of 21 texts (as typed and folded) after the end, on the stack or off it, on both back ends, after a refused frame and after a session's end with its indexes still there; two wipes taken out were seen. While an index lives it has no password, code, card number, key or login's notes. By 16 bytes in one piece: shorter texts are not looked for.
Not wiped by name, as in the Rust: 2FA addresses and folder paths while an answer is made, the ids and words an app sends.

## For a cryptographer
- An index holds ids, sites, usernames, labels, 2FA addresses, titles and **the text of secure notes**, till it is ended or its session is. A session holds the last two lists of each vault.
- A trap while a session is lent loses it: its lists stay, unwiped, and its indexes go on answering. The app must end its indexes itself then.
- Nothing cryptographic is here and no random byte is drawn.

## OWNER
- Nothing new in the Rust. `passkey::folds` compares every passkey with every login, in both.
