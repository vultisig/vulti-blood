# Password import: one importer, in the Rust core

2026-12-25. Branch `align-import` from `6bf6508e0c89b8612d4f04b6509dc084c312478d`, not pushed. The code is
`crates/vulti-core/src/password_import.rs`, exported by `crates/vulti-ffi/src/password_import.rs`; the comparison is
`harness/import-rust/` here.

## State

- The core reads the file, plans the import and makes new logins. Both app families call it through the names they had
  (`PasswordImport.plan`, `notIn`, `newEntry` / `EntryList.new`), behind the switch of the sites step.
- **Release builds still run the old Swift and Kotlin.** The switch (`VULTI_RUST`, `-Pvulti.rust=on`) is on in Apple Debug builds,
  Android debug builds and the desktop's tests. It is one switch: sites and import turn on together.
- `align-import-delete` removes the old importers. The site rules' old code and the switch stay there; `align-sites-delete`
  removes those.

## What is read

A CSV of at most 32 MiB, UTF-8, any number of byte-order marks, CRLF, LF or CR, quoted fields with commas, quotes and line breaks.
Both apps had that one limit and none on rows or fields; so has the core. Columns are found by name, whatever the capitals and
the spaces round them; the first name in the list wins, and of two columns with one name the first.

| | names |
|---|---|
| title | `title`, `name` |
| site | `url`, `website`, `login_uri`, `web site`, `login url` |
| username | `username`, `user name`, `login`, `login_username`, `email` |
| password | `password`, `login_password`, `pwd` |
| notes | `notes`, `note`, `comments`, `extra` |
| one-time code | `otpauth`, `otp`, `totp`, `login_totp`, `otpsecret`, `otpurl` |
| added to the notes | every `username2`, `username3` |

That reads Apple Passwords and Safari, Chrome (and browsers with its layout), Firefox, 1Password, Bitwarden, LastPass, Dashlane
(old and new), RoboForm, KeePassXC and NordPass. Keeper's export has no header; it is known by its shape. Credential exchange
(iOS and macOS 26) hands over rows, planned by the same code.

## Decided differences

**None. The two apps agree with each other, and the core with both, on every file compared.** So there was nothing to decide, and
these things both apps do are kept; each is worth a decision of its own:

1. **Folders are not read.** `folder`, `grouping`, `Group`, Keeper's first column and the like are dropped, and no line says so.
2. Any other unknown column is dropped too: NordPass's cards and addresses, Bitwarden's `fields`, KeePassXC's dates.
3. A row with only a username (no site, title, password, note or code) counts as "Empty rows skipped".
4. Two logins are the same if site, username (but for capitals) and password are; the second one's different notes or code are not
   imported. It is counted, as "Repeated in the file" or "Already in Vulti".
5. A NUL character inside a username or password could make two different logins look the same, since NUL separates the parts
   that are compared. No export I know of holds one.

The switch does bring the site differences decided in `sites.md`, as an import cleans addresses.

## Compared four ways

`importways 400000 11` before the apps were changed, and `importways 400000 23 690cd38…` after. Each is 1,200,710 files: random
exports in the 13 layouts (columns moved, missing, short and long rows, quotes, all line ends), letters whose case is hard, and
new here: headers with a name twice, the odd addresses of `harness/sites` as URL and as title, usernames that only look alike (ς/σ/Σ,
Ǆ/ǅ/ǆ, é composed or not, the Kelvin sign), quotes in odd places; and the Blood port's 710 vectors. Every file is also planned
against a vault, and its plan against a second one (`notIn`). Compared: counts, order, every field, the code, the login page.

Second run:

| files | | refused | new logins | already there | repeated | empty rows |
|---|---|---|---|---|---|---|
| casing | 400,000 | 19,501 | 839,955 | 228,167 | 269,663 | 5,493 |
| odd | 400,000 | 80,940 | 983,996 | 27,780 | 151,688 | 53,687 |
| random | 400,000 | 57,729 | 2,036,955 | 1,946 | 51,361 | 35,998 |
| vectors | 710 | 82 | 3,324 | 9 | 50,059 | 41 |

| against the core's answer | differences |
|---|---|
| Kotlin of the base, unmodified, site rule in use: the core's | 0 (both runs) |
| Swift of the base, the same | 0 (both runs) |
| the new Kotlin and Swift, switch on, through the binding | 0 |
| the new apps with the switch off, against the base with it off | 0 |
| Kotlin of the base with the **old site rule** (what is released) | 104,649 files |
| Swift of the base with the old site rule | 104,649 files |
| the Blood port's vectors | 253 of 710 |

- The 104,649 come from the site rule alone: the same importer code with only that rule changed gives 0. By what differs first: the
  host 100,461, the counts 3,850, `notIn` 201, "quick" 62, whether the file is refused 52, notes 23. The rate is high because two of
  the three kinds are made of nasty addresses.
- The Blood vectors were recorded from older apps with an older core; the port still answers all 710 as recorded. The base's own
  Kotlin and Swift differ from them in the same 253: 194 one-time codes (the core now reads short setup keys such as `123456`), 53
  hosts, 6 counts. **The Blood port is behind the hardened apps here** and needs new vectors when that work resumes.

## Secrets

In the core and its side of the binding:

- The file is taken apart in the one buffer it came in; a field is a range of it. Only the logins and the keys they are told apart by are
  copies. All are wiped when dropped, also when a file is refused.
- `LoginImport` holds the logins. An app gets the counts, the first 200 (Apple) or 500 sites and usernames, and the entries only
  from `to_save`. The apps call `wipe` after a save and when the sheet closes, a replaced plan and a lock included; after that
  `to_save` fails. A failed save keeps the plan, so Import can be pressed again.
- `Wiped` wipes the buffers arguments arrive in and writes the answer into one buffer of the right size. Nothing with a secret
  has `Debug`.
- Two tests with an allocator that looks at every block it gets back: **0 blocks with a secret left**, in the core
  (`password_import_wipe.rs`: plan, refuse, drop, `not_in`, `new_login`) and across the binding (`vulti-ffi`, the same name).
  Both first show that the allocator does see an unwiped copy.
- Found on the way: `sites::clean` left its copy of an address, which may hold a password (`https://me:pw@…`). Fixed.

What stays on the app's side, and why:

| copy | why |
|---|---|
| the file's bytes | read by the app. Now overwritten after planning (Swift `Data`, Kotlin `ByteArray`); on Android the stream buffers it was gathered in are not |
| the buffer a file or an entry is sent in | made by UniFFI's generated code; wiped by the core once read |
| the buffer `to_save` and `new_login` answer in | freed, not wiped, by the generated Swift and Kotlin; not to be changed by hand |
| the saved entries' strings | Swift and Kotlin strings cannot be wiped. They are needed: `saveAll` / `addAll` take entries, and an open vault holds every login that way anyway |
| the vault's logins, sent as `existing` | the same |
| rows of a credential exchange | Apple hands them over as Swift strings |

To shrink this further, `LoginImport` would have to be saved inside the core, without entries coming out. That fits the list step or
later, when the open vault itself lives in the core.

## Robustness

- `VULTI_FUZZ=2000000`: 2,000,000 seeded inputs, 620,014 planned, 1,012,718 refused, no panic.
- 1,000,000 rows: planned in 2.2 to 2.9 s, `not_in` 0.6 to 1.0 s.
- 16 hostile shapes at the full 32 MiB (unclosed quotes, only quotes, only commas, 16.7 million rows, 524,288 `username2` columns,
  Keeper pairs, sites of only dots, …): none takes more than 10 times as long as a quarter of it does (4 would be linear, 16
  a square). The slowest is 8.0 s, for the 16.7 million rows.

## Suites

The Mac was locked, so the Apple harness ran from a scratch copy with only the file-protection write option removed (7 files), as in the
sites step. **Run it once more, unmodified, on an unlocked Mac.**

| suite | switch on (core) | switch off (old code) |
|---|---|---|
| desktop `./gradlew test` | 412 tests, 0 failed | 412 tests, 0 failed |
| Android `:vault:testDebugUnitTest` | 39 tests, 0 failed | 39 tests, 0 failed |
| engine-test `list` | all 89 checks passed | all 89 checks passed |
| typecheck Mac / Phone / AutoFill / Share / MacAutoFill / Watch | 0 errors; 36 / 40 / 12 / 10 / 14 / 0 warnings, as the base | the same |
| Apple `--import` | 116 ok, all checks passed | the same |
| Apple `--sites`, `--list`, `--fitted` | 8, 121, 7 ok, all passed | the same |
| Apple `--auto-lock`, `--auto`, `--health` | 4, 474, 31 ok, all passed | the same |

- `cargo test --offline --release --workspace`: 723 passed, 0 failed, 8 ignored (702 before). The known chance failure did not come up.
- Bindings regenerated with `scripts/build-bindings.sh`; both smoke tests passed.
- New: `PasswordImportBeforeTest` (desktop; 10,000 files both ways), `ImportTest.before` (Apple; 4,000), and in both what a plan lists,
  saves and forgets. The apps' older parser tests now go through `plan`, so they also run on the delete branch. With the switch
  off the both-ways tests compare the app with the old code only, as the old site rule gives some odd cells another site.
- The extension was not touched and its tests were not run.

`align-import-delete`: desktop 409 tests, 0 failed (the 3 both-ways tests are gone); Android 39, 0 failed; engine-test `list` all 89
checks passed; six typechecks 0 errors, same warnings; Apple `--import` 114 ok, the other modes as above, all passed. All with the
switch on. The Rust is the same as on `align-import`, so the cargo tests were not run again.

## Cost

Import into a vault of 1,000 logins, from the file's bytes to the entries to save. Median of 9 runs in a warm process, release
core, Swift `-O`, Java 17. Other suites were running (load about 10), so read these as sizes. Peak memory is of a process that does it
once; in brackets, one that imports a single row.

| app | rows | released today | base with the core's sites | the core's importer |
|---|---|---|---|---|
| desktop JVM | 1,000 | 10.0 ms | 25.4 ms | **5.2 ms** |
| desktop JVM | 100,000 | 2,042 ms | 3,248 ms | **370 ms** |
| Mac | 1,000 | 20.4 ms | 15.5 ms | **8.6 ms** |
| Mac | 100,000 | 1,933 ms | 1,907 ms | **829 ms** |

| peak memory, 100,000 rows | released today | the core's importer |
|---|---|---|
| desktop JVM | 1,146 MB (108) | 527 MB (88) |
| Mac | 285 MB (10) | 334 MB (10) |

The Mac takes 17% more: the logins are in the core and in Swift at once while they are saved. With 1,000 rows it is 13 MB against 12.

Library (release dylib, stripped): 6,705,336 to 6,791,112 bytes, +85,776 (1.3%). Unstripped 8,270,496 to 8,381,728.

## What a user can notice, with the switch on

- Large imports open sooner. The same rows, counts and words otherwise.
- Addresses are read as in `sites.md`: `bank.com/?next=https://evil.com` is imported for bank.com, `www.gov.uk` stays that.

## For the next steps

- **List model, small rules: nothing here blocks them.** On Apple the + form makes its logins with `new_login` now, through
  `EntryList.new`. On Android and the desktop only the imports do; `VaultSession.add` and `Quick.kt` still build theirs, for a later
  step. `sites::key(host)` (the group key) is public in the core for the list.
- `Wiped` in `vulti-ffi/src/password_import.rs` can carry entries for the other steps. Move it to a file of its own when a second
  one uses it.
- Merging `align-import` with `align-list` will conflict in the generated bindings: regenerate, do not merge by hand.
- For the owner, not urgent: say on the sheet that folders were not imported.

## Not run

No app was started by hand, no Xcode build, no Android device, emulator or release build, no Windows or Linux. Of the Apple harness only
the modes above. Credential exchange was run in the harness with made-up items, not from another app. No real export file of any
manager was used: the layouts are those in the apps' code and the older harness.

## Lines

| | `align-import` | with `align-import-delete`, from the base |
|---|---|---|
| Swift, app code | +157 −35 | +83 −244 |
| Kotlin, app code | +336 −247 | +94 −249 |
| Swift tests | +110 −10 | +25 −10 |
| Kotlin tests | +116 −3 | +27 −7 |
| Rust core | +629 −15 | the same |
| Rust exports | +523 | the same |
| Rust tests | +852 −2 | the same |

The deletion commit alone removes 290 lines of Swift and 259 of Kotlin app code (adds 7 and 15), and 188 of tests (adds 10).

## Commits

`align-import`:

- `de09b74afed9d5bbcb06ab18fab09fa4d7da3ac8` Import: the password importer in the core
- `fd9b470f0661259163bfa3312549dc4b7072c74f` Import: the core's importer in the bindings
- `dc8a8c49234fb82a37e2eda624b45ab9573c86e9` Import on Android and the desktop: the core's importer behind the names there were
- `690cd38ba1074f0df8aea454373eb8171ede5f8d` Import on Apple: the core's importer behind the names there were

`align-import-delete`, one more on top:

- `7b394ee6924d4d1b71b84e9fb71b6dee133cf750` Import: the Swift and Kotlin importers go, the core's stays

Local changes outside the branches: the worktree `worktrees/align-import-delete`; `Cargo.lock` here gained `vb-import-rust` and one
more pin of `vulti-core`; the cargo git cache was fetched from the local clone. `harness/import-rust` builds its runners into
`target/import-runners` on first use.
