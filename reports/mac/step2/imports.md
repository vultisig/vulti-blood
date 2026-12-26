# Step 2: importing logins, and the first object on a handle

12 exports over `blood/password_import`, `blood/login_page`, `blood/totp` and `blood/sites`: `mac/blood-ffi/imports.blood`, `held.blood`, `schema/7-imports.toml`.
vulti-ffi's `planPasswordImport`, `planImportRows`, `importNotIn`, `maxPasswordImport`, `newLogin`, `normalizeLoginUrl`, `openSiteUrl` and the four methods of
`LoginImport`; `object_end` is ours. **An experiment. No cryptographer has read it, no Swift was compiled.**

## The object

`LoginImport` holds the planned logins, passwords included. It stays in Blood, in a slot of `std.hot`; Swift has its number. `held.blood` is what every later object uses:

- **`hold`** gives the number, or refuses when the 65,536 slots are taken, and wipes what it was given.
- **`end`** takes the object out, wipes what it points to and then its slot.
- **`CLOSED`, -3,** for a number that names no object of the kind. It is not `VB_NONE`, which can be an answer ("nil"); the Swift throws at it.
- Arguments are read and room is asked for **before** the object is borrowed, so that as little as can be may trap while it is lent.
- In the test an argument or answer can name an object by a place; up to 16 plans are open at once, each checked again after others were made, and every call is
  asked again after the end.

In Swift `BloodLoginImport` is a subclass of the core's own `LoginImport`, made with its `noHandle`, so the app's types stay. **Such an object must not be given to a function
the Rust still answers: there is nothing behind it and the binding stops the app.** For key shares this means that all functions which take one move together.

## Results

`mac/differential/run.sh 1 imports`, on the ports as committed:

| Seed | Cases | Damaged arguments | Wrong | Traps |
|---|---|---|---|---|
| 1, both back ends | 124,674 | 18,347 | 0 | 0 |
| 2, both back ends | 124,161 | 18,268 | 0 | 0 |

17 of 17 broken copies caught, at least one a call, one of them an `end` that does not end. Deepest stack 20 KiB of 512. Random bytes are replayed: an id is drawn for each
login that is kept and for no other row, as in the Rust.

## What is left in memory

`mac/blood-ffi/residue.c` looks for 16 bytes in a row of made-up passwords, and of the key of a one-time code, in all writable memory. With `blood/password_import` as it is since `af567f2f`, which
wipes what the core wipes, both back ends:

| | off the stack | on it |
|---|---|---|
| a plan, alive | 2 (one text, its two halves) | 0 |
| **ended, or wiped** | **0** | 0 |
| **a file that is refused; rows whose frame is cut short; a new login** | **0** | 0 |

- Before that a plan from rows left 1 copy after its end and a refused file 2: the port freed the keys it tells duplicates by, and a file's cells, as they were.
- Two leaks were in `imports.blood` and are mended: rows whose frame is cut short, and the keys of one-time codes on the way to the plan. The second was found by reading; the search looks for it now.
- Not seen: copies in pieces, registers, the kernel. After a trap nothing is wiped.

## For the owner

Nothing new in the Rust. `VultiError.notFound` was added to the errors these calls can give.

## Not checked

arm64, macOS, speed, more than one thread on an object (refused as busy by `std.hot`; the Swift class has a lock).
