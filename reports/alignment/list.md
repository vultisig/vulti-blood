# The vault list: one rule, in the Rust core

2026-12-25. Branch `align-list` from `6bf6508e0c89b8612d4f04b6509dc084c312478d` (tip of `align-sites`), not pushed. The rule is
`crates/vulti-core/src/list_model.rs`, exported by `crates/vulti-ffi/src/list_model.rs`; the comparison is `harness/list-rust/` here.

## State

- The core has the whole list: order, sections, site rows, groups, Recent's rows, search, filters and their counts, the 2FA
  choices, site pages, folders, file types and sizes. Both app families ask it through `HeldList`, behind the names they had.
- **Release builds still run the old Swift and Kotlin**, as with sites: the same switch (`VULTI_RUST`, `-Pvulti.rust=on`), on in
  Apple Debug builds, Android debug builds and the desktop's tests. Turning it on for a release is a decision still to make.
- `align-list-delete` removes the old list code.

## The rule, for a reader

1. **Name.** Rows go by title: a login's site, a file's label, an item's title (without one, what it is called: "Card"). Capitals
   do not count. Then by username, then by the entry's id, so no two rows can trade places.
2. **Characters go by their code**: digits, then a to z, then é, ł, я, 한. "zoo" is before "école". An é typed as one character and
   one typed as e and an accent are two texts, in the order, the search and the username groups.
3. **Other sorts**: Newest, Recently changed and Retired by their date, latest first; Label in the menu's order (built-in ones, your
   own, Other, No label); Username A to Z, No username last. Within one date or group, Name order.
4. **Letters** (sort Name, no search, the whole vault): A to Z by the title's first letter without its accent, "#" first for
   everything else. An invisible space before a title does not count. Two or more logins of one site are one row, under the letter
   of the first of them, by username inside.
5. **Folders and files** go by name, whatever the case (of two alike, the folder with a small letter first). Digits are
   characters: "Year 10" is before "Year 9".
6. **Search** finds text anywhere in a login's site name, username and 2FA address or number; in a file's label and name; in an
   item's title, kind, fields that are not secret, and notes. With a dot it also finds the start of a site. Four digits or more
   find a 2FA number however it is spaced. Capitals do not count, accents do. A result is in the list's own order.

Exactly: text compares by `fold` (Rust's lower case, final sigma as any sigma), then by UTF-16 unit. That is what Kotlin always
did, so a character above U+FFFF (emoji) comes before U+E000 to U+FFFF.

**Unicode.** Only Rust's own tables and constants in the file are used: Unicode 18.0.0 with rustc 1.100.0. The same build input
gives the same order on every device and system version. A compiler with a newer Unicode can move rows with characters new to it;
a test pins a hash of the tables, so that shows as a failing test and not in someone's vault.

## Compared three ways, before the apps changed

`threeway 100000 7`: the Swift and the Kotlin of the base commit, unmodified, and the core, on 100,000 random vaults of 0 to 24
entries (366,484 questions). Titles and names come from every general category, look-alikes, digraphs, invisible characters,
right-to-left text, emoji sequences and very long titles.

| | questions |
|---|---|
| all three alike | 311,497 |
| apps differ, core as Kotlin | 39,813 |
| apps differ, core as Swift | 3,728 |
| apps differ, core as neither | 517 |
| apps agree, core differs | 53 |
| 2FA by kind (Apple only) | 10,876, of which 1,260 differ |
| **differences outside the decided classes** | **0** |

Kotlin against the core: 4,298 of 355,608 differ. Swift against the core: 40,466 of 366,484 (Swift against Kotlin: 42,912). Between two
runs with one seed one or two cases move from one line to another: an app's answer for ties is not always the same (I did not
look further; probably its unordered sets).

The 53 where both apps agreed and the core differs: titles starting with U+0085 or U+FEFF (an owner's decision), 20 letters
whose lower case is newer than both systems' tables, and 2 ties between a folder "/Taxes" and "Taxes" (no app saves the first).

- Every Unicode character as a title's start (`letters`): 1,108,752 alike in all three; 2 where the apps agree and the core
  differs (U+0085, U+FEFF); 10 where Swift changes; 3,300 where Kotlin changes.
- 0, 1 and 100,000 entries (`big`, every sort, six searches): Kotlin 0 answers differ, Swift 22, all in classes 1 and 4 below.

These are nasty texts, not rates to expect. A vault with plain names sees classes 1 and 2, on iPhone and Mac only.

| # | decided difference | example | who sees a change | cases (Swift / Kotlin) |
|---|---|---|---|---|
| 1 | folders and files by code, not as the Finder sorts: accents and other scripts | "École" after "Zoo"; before, beside "Eve" | iPhone, Mac | 33,735 / 0 |
| 2 | numbers in folder and file names | "Year 10" before "Year 9" | iPhone, Mac | 2,170 / 0 |
| 3 | spaces, punctuation and case in them | "a-b" and "a b" by their codes; two files alike but for case by id | iPhone, Mac | 1,896 / 2 |
| 4 | characters above U+FFFF against U+E000 to U+FFFF | emoji before "ＡＢＣ" (full width) | iPhone, Mac | 2,193 / 0 |
| 5 | an accent typed as its own character is its own text: order, groups, search | e + U+0301 is not é | iPhone, Mac | order 1,555, groups 1,408, search 662 / 2, 9 (key, not shown), 0 |
| 6 | a title's letter: only a letter with an accent counts as that letter | "Ⓐ", "ª", "ǆ", "ℂ" under # | Android, Windows, Linux | 0 / 3,300 characters |
| 7 | an invisible space before a title does not count | U+200B + "bank" under B | all but where it already was so | 219 / 4,274 with class 6 |
| 8 | a search of nothing but invisible spaces is no search | U+200B | Android, Windows, Linux | 0 / 5 |
| 9 | the type of a file whose extension has a space or odd characters | "a.my file" is "MY FILE", was "FILE" | iPhone, Mac | 1,269 / 0 |
| 10 | 2FA by kind: digits are decimal digits; spaces trimmed as elsewhere | "²" is no digit | iPhone, Mac | 1,260 / not offered there |
| 11 | lower case by the core's Unicode | 115 characters newer than JDK 17's, 20 than the Mac's | all | 2 / 5 |

A case can be in more than one class. Three more, found while building the wrappers and not counted above:

- Android, Windows, Linux: the number beside **All** in the filter no longer counts notes while a search is on.
- The heading of a username or label group is spelled as its first login has it, on all.
- Sort Retired has no Recent rows, as docs/APP-UI.md says (Swift worked them out and did not show them).

## Design

- `reconcile` keeps, beside the contents it returns, what the list reads (`Rows`): titles, sites, usernames, labels, notes of items,
  fields that are not secret, 2FA address. **No password, code or secret field.** `VaultContents.list` is a number naming that
  state; the last two states of a vault are kept, and go when it is locked. No entry crosses the binding to make a list.
- `entry_index(number)` makes the index once for each change of the vault. An app then asks once per key press; the answer
  is row numbers (as bytes, four each), letters, site names, headings and counts. The apps look rows up as they draw them.
- Search is incremental: a longer search looks only at what the shorter one found.
- A test reads every buffer returned for the passwords, secret fields and login notes that went in, and finds none.
- Rows and index texts are wiped when dropped. In the apps the index goes when the garbage collector (Android, desktop) or the
  last screen (Apple) lets go of it, like the entries themselves. The desktop kept its passkey and sharing lists after a lock
  until the next vault; it clears them now.
- `VaultContents` compares equal when nothing the list reads changed, so an app still redraws nothing.

Native still: the Recent record (`noting`, `mergeRecent`, `byRecent`), one-line helpers on a path or an entry (`parent`, `name`,
`titleOf`), dates and all words. A site row's words and labels come from the apps' translations.

**Watch and AutoFill.** The watch apps do not compile the list code. The iPhone and Mac AutoFill extensions and the share sheet
compile `EntryList.swift`, now also `HeldList.swift` and `ListBefore.swift`, but use only its helpers for new and edited logins:
nothing changes there. Get and AutoFill results come from the quick store, which this does not touch.

## Tests

| suite | switch on (core) | switch off (old code) |
|---|---|---|
| desktop `./gradlew test` | 412 tests, 0 failed | 412 tests, 0 failed |
| Android `:vault:testDebugUnitTest` | 39 tests, 0 failed | 39 tests, 0 failed |
| engine-test `list` | all 89 checks passed | all 89 checks passed |
| engine-test `retireddecoy`, `item` | all 107, all 112 checks passed | not run |
| typecheck Mac / Phone / AutoFill / Share / MacAutoFill / Watch | 0 errors; 36 / 40 / 12 / 10 / 14 / 0 warnings | the same |
| Apple `--list` | 131 ok, all checks passed | the same |
| Apple `--sites`, `--import` | 8 ok; 111 ok, all checks passed | the same |
| Apple `--fitted`, `--auto-lock`, `--health` | 7, 4, 31 ok, all checks passed | the same |
| Apple `--auto` | 474 ok, all checks passed | the same |
| Apple `--long-list`, `--items`, `--files` | 56, 70, 83 ok, all checks passed | not run |

Warnings are the base's; the desktop has 4 tests more (`ListTest`) and `--list` 10 checks more (`ListModelTest.swift`). After the full
desktop run with the switch on, one line of the site page changed; `LongListTest`, `ListTest` and `UiFlowTest` ran again (104 passed).
Android ran without `checkNativeLibs` (`-x`): the phone libraries are not built here and the unit tests do not use them.

- `cargo test --offline --release --workspace`: 717 passed, 0 failed, 8 ignored (70 result lines). The known chance failure did not come up.
- Bindings regenerated with `scripts/build-bindings.sh`: no change to the committed files, both smoke tests pass.

`align-list-delete`: six typechecks 0 errors, same warnings; Apple `--list` 121, `--long-list` 56, `--sites` 8 ok; desktop
`LongListTest`, `SitesTest`, `UiFlowTest`, `VaultFeaturesTest` 116 passed; Android unit tests pass; engine-test `list` all 89. Not run there:
the full desktop suite, and the changed lines of `ContentTests.kt` (compiled only).

Not from this branch: a locked Mac refuses to read back files written with file protection, so the Apple harness ran from a
scratch copy with only that write option removed (7 files), as for sites. **Run it once unmodified on an unlocked Mac.**

`crates/vulti-core/tests/list_model.rs` (13 tests) holds the properties: one total order whatever order the entries come in; a
search is a part of the list in its order; every entry in exactly one section; folders there and back; no secret in an answer.
`VULTI_FUZZ=2000000` (two million seeded inputs): 13 passed, 0 failed, in 39.55 s, no panic.

## Time

Release core, medians of nine, milliseconds. The machine was shared (load about 5), so read these as sizes.
"A change" is making the index and the first list. Before each search another one is asked, so nothing is answered from the last.

| entries | what | desktop JVM: core | Kotlin | Mac (-O): core | Swift |
|---|---|---|---|---|---|
| 1,000 | a change | 0.70 | 2.13 | 0.78 | 2.08 |
| 1,000 | no search, by name | 0.18 | 0.87 | 0.28 | 2.11 |
| 1,000 | "s" by name | 0.06 | 0.60 | 0.06 | 1.45 |
| 1,000 | "si" by name | 0.05 | 0.38 | 0.04 | 1.28 |
| 1,000 | "site12" by name | 0.04 | 0.30 | 0.03 | 1.23 |
| 1,000 | "zz" by name | 0.03 | 0.30 | 0.03 | 1.23 |
| 1,000 | no search, by newest | 0.04 | 0.44 | 0.04 | 1.18 |
| 1,000 | no search, by label | 0.08 | 0.83 | 0.03 | 1.59 |
| 1,000 | no search, by username | 0.08 | 1.02 | 0.23 | 2.03 |
| 1,000 | "site12.com" typed letter by letter (ten searches) | 0.25 | 4.04 | 0.22 | 13.25 |
| 10,000 | a change | 6.81 | 6.32 | 9.20 | 20.86 |
| 10,000 | no search, by name | 0.71 | 5.96 | 2.82 | 21.31 |
| 10,000 | "s" by name | 0.44 | 4.37 | 0.45 | 14.68 |
| 10,000 | "si" by name | 0.29 | 3.68 | 0.29 | 12.89 |
| 10,000 | "site12" by name | 0.23 | 3.77 | 0.21 | 13.55 |
| 10,000 | "zz" by name | 0.19 | 4.62 | 0.19 | 12.89 |
| 10,000 | no search, by newest | 0.26 | 3.99 | 0.26 | 12.05 |
| 10,000 | no search, by label | 0.24 | 7.85 | 0.23 | 15.32 |
| 10,000 | no search, by username | 0.74 | 8.45 | 2.53 | 20.19 |
| 10,000 | "site12.com" typed letter by letter (ten searches) | 1.73 | 38.59 | 1.65 | 135.65 |

No key press is slower on either. Only a change of a vault of 10,000 on the desktop costs a little more than before: 6.8 ms against 6.3,
and the 1.4 ms below.

Keeping `Rows` adds 0.12 ms to a `reconcile` of 1,000 entries and 1.4 ms at 10,000 (measured alone, not in the table).
100,000 entries: index 121 ms, 47 questions 240 ms.

**Not timed on a phone**: there is none here. To time it:

1. iPhone: in Xcode open the `VultiPhone` scheme, Profile (Instruments, Time Profiler), configuration Release, once with
   `VULTI_RUST=YES` and once with `NO` in `Local.xcconfig`. Open a vault of 1,000 logins or more (import a CSV into a test vault).
2. Type a ten-letter site name in the search, then clear it. In Instruments filter for `HeldList.view`: its time divided by the
   calls is one key press. Do the same with **Newest** and back to **Name**.
3. Android: `./gradlew :vault:assembleProfile -Pvulti.rust=on` (then `off`), install, and record "System trace" or "Java/Kotlin
   method recording" in Android Studio's profiler over the same steps; look for `listView`.
4. Expect `on` below `off` in both. If it is not, keep the switch off and send both traces.

## Not run

No app was started by hand, no Xcode build, no Android device, emulator or release build, no Windows or Linux. Apple harness: only the
modes above. `threeway` compares the core with the old code; the new wrappers are compared with it by the apps' own tests on 3,000
(Kotlin) and 2,000 (Swift) random ordinary vaults.

## Left for others

1. Settings, Sharing: the Mac and iPhone order that pane's entries by `localizedCaseInsensitiveCompare` (`Sharing.swift`). It is not
   the vault list and was left; it is the last place that sorts titles by the system's language.
2. The owner's word on turning the switch on in release builds. iPhone and Mac users then see folders in a new order (1 and 2).

## Merging with `align-import`

`git merge-tree` of the two branches: `Controller.kt`, `DesktopModel.kt`, `AppModel.swift`, `EntryList.swift` and `UiState.kt` merge by
themselves. Conflicts, all of two neighbouring additions (keep both): `RustCore.kt` (on and off), `RustCore` in `QuickTier.swift`,
`crates/vulti-ffi/src/lib.rs`. The three generated files in `bindings/` conflict too: take either and run `scripts/build-bindings.sh`.

## Commits

`align-list`:

- `c8744a31f6592aa83725fc50276052436904c6b3` List: the vault's order, sections, search and folders in the core, one rule for every platform
- `14c0f93f63907d5e54dcc5d0d7d2b2f457c28a24` List: the core's index in the bindings, on what reconcile read
- `6a2e8c304ab2d742dfe9e0c18bd60aa2bc8cd04f` List: the ways of a second factor and their counts in one pass
- `557733ae61bec8601e563ec8a98dbe4446393312` List on Apple: the core's list behind the names there were, VULTI_RUST to choose
- `4d69970e68dcc05cb70b4d263bfe12d367151a7a` List on Android, Windows and Linux: the core's list behind the names there were, -Pvulti.rust to choose
- `637993347a7b6924e54adeeb424163e3fdcb2a6a` List: a site's page asks the list there is, not a copy without the passkeys
- `7ee8beb72c3c55c8f6fbca7b6db7f0a2603b5cda` Engine test: fileType is the app's, now that the core has one too

`align-list-delete`, one more on top:

- `2883d6922d4678589c55417b0dbf372945d50729` List: the Swift and Kotlin lists go, the core's stays

It removes 1,081 lines and adds 74: Swift −603 +29, Kotlin −453 +40, tests included; in app code alone −710 +48. From the base to
`align-list-delete` the app code is Swift +308 −361 and Kotlin +246 −292. In Rust, `align-list` adds 1,287 lines of `list_model.rs`, 588 of exports
(135 of them tests) and 740 of tests.

Outside the branches: worktrees `align-list` and `align-list-delete`; `Cargo.lock` here gained `vb-list-rust`.
