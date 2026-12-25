# The small rules, moved into the core (wave 2b)

Branch `align-rules`, `1cc7274fd4abbdd5c41238e6a8753982fe565cc6`, from `3f6bfc16e1a3f8523e2858d2e237a0acfd4f8ab8` (align-core). Deletion of the old
code: `align-rules-delete`, `1f36563d11bc2fc414a758aefb3d77382a2f74cf`, made on `48ca43b` and not yet on the new tip. Both are in `vultisig/vulti`. The rules are behind the switch the earlier steps made
(`VULTI_RUST`, `-Pvulti.rust=on`): on in Apple Debug, Android debug and the desktop's tests, off in releases. On the deletion branch these six rules
are the core's whatever the switch says. Linux results at both tips: `reports/handoff/cloud/rules.md`.

## Every rule of wave 2b

| Rule | Outcome | Core | Flag |
|---|---|---|---|
| Random-character passwords | **Skipped**: random generation; the owner wants a cryptographer first | none | none |
| Limits on repeated Gets | Moved. The stored forms (Swift's JSON, Kotlin's text) and the words stay in the apps | `get_limit.rs` | `limits` |
| Join progress | Moved: steps and state, `"names"` read, a sent name cleaned. Words and the value type stay | `join_steps.rs` | `joins` |
| Item titles, last four, what a form saves | Moved. Field values stay in the app: the core is sent the keys only | `item.rs` | `items` |
| "Can this item be saved" | **Skipped**: asked at every key press. 0.03 µs in Kotlin, 0.12 µs in Swift; one call into the core is about 5 µs on the JVM, and would send every field, secrets too, each time | none | none |
| Item dates | **Skipped**: the platform's locale and calendar | none | none |
| Trust changes | Moved: whether a pin may change, and the check of a device's own identity. Fingerprints (SHA-256), log lines, words, saving and the decoy's exception stay | `roster.rs` | `roster` |
| Card scan | Moved. The number is not returned: only where it is among the digits the app sent | `card_scan.rs` | `cards` |
| Placing imported codes | Moved: reading a scan, dropping a second scan, the new login's site, what is done with each code | `code_import.rs` | `codes` |

Beside them: `ssh.rs` `unbase64` no longer takes text of length 1 mod 4.

## How they were compared

`vulti-blood/harness-rules/`: one Rust crate, a generator a rule (weighted to the edges), and two runners that answer the
same cases: one Kotlin (the whole engine and `CardScan.kt`), one Swift (all of `Shared/Core`, with `addImportCode`,
`applyCodeImport`, `CodeImportState` and `CodeMatch` cut out of `AppModel.swift` and `CodeLinkViews.swift` unchanged). Each is
built from the untouched base (`3f6bfc16`) and from the new tree, the new one with the switch off and on.
200,000 cases a rule, 1,400,000 in all.

    git -C /Users/dev/Dev/Vulti/vulti archive COMMIT | tar -x -C OUT/base/src      (and OUT/new/src)
    harness-rules/build-runners.sh OUT/base OUT/base/src 0;  … OUT/new OUT/new/src 1
    harness-rules/run.sh OUT 200000          SHOW=n prints examples

| Rule | Kotlin and Swift before | Kotlin before and now | Swift before and now | Kotlin and Swift now |
|---|---|---|---|---|
| limits | 1,306 | 1,306 | 0 | 0 |
| join steps | 0 | 0 | 0 | 0 |
| names sent | 32,595 | 35,421 | 22,407 | 0 |
| roster | 11,550 | 0 | 11,550 | 0 |
| items | 20,834 | 10,456 | 23,637 | 0, but for `canSave` (1,247; not moved) |
| card scan | 11,749 | 2,226 | 9,658 | 0 |
| codes | 100,872 | 2,389 | 2,462 | 100,226: the guessed site, kept per platform |

With the switch off, Kotlin is the base's in all 1,400,000 cases and Swift in all but 1,954 of "names": there the case sends
both "1" and "01", and which of the two Swift keeps changes from run to run (it does so in the base too).

The Android oracle is a desktop JVM. On a phone, `\d` in a `Regex` takes other scripts' digits; on the JVM it does not. So
Kotlin's old card parser may have differed on a real phone in ways this does not count. The core takes 0 to 9 only.

## Differences decided

The counts are of generated cases, which are mostly edges; they are not how often a user meets one.

| Difference | Before | Now | Cases | Who notices |
|---|---|---|---|---|
| Stored lookup limit that is no number (`NaN`) | Android, desktop: no limit, for good | Read as nothing stored: a full allowance, which then runs down | 1,306 | Nobody, unless the stored text is damaged |
| Length of a name another device sends | Swift 64 letters, each with any number of accents; Kotlin 64 UTF-16 units, which can halve an emoji | 64 code points | with trimming: Kotlin 14,687, Swift 12,764 | Someone with a very long device name |
| A device id in `"names"` | "+1", "01" and (Kotlin) other scripts' digits were taken | "1", "2", "3" only; Vulti never sends another | with "names" above | Nobody |
| A whole pin | Swift: the length. Kotlin: also a first byte of 4 | Kotlin's, the stricter | 10,211 (which refusal); 68 `changed`; 41 would have been pinned | Nobody: no Vulti device has such a key |
| Own identity shorter than 65 bytes, equal to the pin | Swift: "key changed" | Same | 1,339 | Nobody |
| Last four of a card | Swift took any number sign (², Ⅷ, 一) | Decimal digits | 7,214 | Someone whose card number has such a sign: Mac and iPhone show other digits |
| An item without a title | Mac, iPhone: its kind in English, whatever the language | In the app's language, in the row, the detail and the sorting, as on Android and the desktop | by a test, not counted | Mac and iPhone users of another language, in the vault's list and an item. "Shared with me", the locked "unsynced" note and the browser still get English |
| Spaces at a title's ends | Swift: spaces and tabs. Kotlin: not U+0085, U+200B, U+FEFF | The sites' rule | Kotlin 10,456, Swift 17,011 | Nobody in practice: a pasted line break goes |
| Letters of a cardholder's name | Swift took Ⅷ and Ⓐ; Kotlin dropped a name with an accent apart from its letter | Letters, with their accents | Swift 8,804, Kotlin 2,131 | Someone scanning a card whose reader gives the accent apart, on Android |
| Digits of a card's number or date | Swift: any script's | 0 to 9 | number 523, expiry 383 | Nobody: the readers give 0 to 9 |
| Invisible characters round a scanned code | Each app's own trim | The sites' rule: a few more codes read | Kotlin 1,093, Swift 703 | Nobody |
| Issuer or account that only looks the same (é composed or not) | Swift: one code, the second dropped | Two, as the owner decided for usernames | in "codes" | Nobody in practice |

The site of a **new login** from an imported code was guessed on Mac and iPhone only ("GitHub" gave `github.com`), and the counts
above still have that. Since `1cc7274` it is empty everywhere, as the owner decided. See "For the owner".

## Secrets

- The card's number, codes' secrets, item fields and entries come in through arguments that are wiped (`Wiped`, `Zeroizing`).
- Nothing new returns a secret, but `read_scanned_code`: the codes just read, as `parse_code_transfer` always has.
- The core keeps nothing between calls, so there is nothing to wipe at lock.
- `crates/vulti-ffi/tests/rules_wipe.rs` looks at every block given back during a call, and at every answer.

## Timings

Median of 9, in nanoseconds; Kotlin on the JVM, Swift `-O`; the Mac was busy, so within about a fifth. The first seven are one
generated case (several calls, and the runner's own work); the rest are one call.

| | JVM before | JVM off | JVM on | Mac before | Mac off | Mac on |
|---|---|---|---|---|---|---|
| limits | 10,822 | 9,598 | 35,239 | 59,610 | 59,165 | 76,392 |
| join steps | 8,931 | 6,949 | 13,618 | 15,029 | 15,716 | 17,173 |
| names sent | 4,867 | 4,340 | 9,739 | 12,895 | 12,030 | 14,870 |
| roster | 4,097 | 4,077 | 59,485 | 19,181 | 16,606 | 41,785 |
| items | 36,187 | 37,497 | 60,515 | 62,657 | 45,804 | 55,619 |
| card scan | 6,531 | 6,181 | 9,729 | 180,413 | 159,812 | 24,394 |
| codes | 51,191 | 52,569 | 92,061 | 84,614 | 76,685 | 67,008 |
| `title` | 5,666 | 5,357 | 6,245 | 1,182 | 1,211 | 2,087 |
| `title`, own title | 6,185 | 5,735 | 6,107 | 975 | 989 | 1,783 |
| `lastFour` | 76 | 78 | 6,499 | 580 | 601 | 162 |
| `canSave` (not moved) | 4 | 5 | 32 | 119 | 145 | 126 |
| name, `clean` | 13 | 10 | 5,015 | 100 | 105 | 770 |

- The larger costs are at one-off moments: a locked lookup, an unlock, a joining screen, a scan, an import.
- **Slower where a row is drawn**: an item's name in the Mac and iPhone list, 1.2 to 2.1 µs, once for each row shown (the
  sorting is the core's). It is what the translated name costs. On the JVM it is unchanged.
- **Slower**: `lastFour` on the JVM, 0.08 to 6.5 µs, once for each card in the locked card list; on the Mac it is faster.
- Nothing asked at a key press is moved.

## ssh `unbase64`

A public key line with one letter too many was read as the key without it. Now it is no key. The test failed before
(`left: Ok([0, 0, 0, 11, …`, `right: Err(BadSshKey)`) and passes. Nothing stored by a release has that form, by reading:
the function is used only for lines Vulti wrote itself (`authorized_key`, padded: 51 bytes are 68 letters, 104 are 140). A
line a user edited by hand is refused by the SSH agent until corrected; the item itself still opens.

## For the owner

**Decided (decision 14, `reports/decisions.md`): the recommendation in each. Coded on `align-rules`, in the core and in the old
Swift and Kotlin**: 1 `066825b`, 2 `d5d25f9`, 3 `1d052a1`, 4 `85ad723`, 5 `1cc7274`. The Swift was never compiled. "Today" below is
what the released apps do (read in `v26.6`) until a release has these commits. Tests and counts: `reports/handoff/cloud/rules.md`.

### Open: the CSV export leaves out a login with only a username

Since `1d052a1` such a login can be imported, but **the CSV export leaves it out, and does not say so**. Whoever moves to another app by CSV loses it.
- **Where:** `crates/vulti-core/src/csv.rs`, `is_login`, line 128 (its last condition, line 136), used by the export at line 248, at `1cc7274`. A login needs a
  site, a password or a code; a username or notes do not count. All the apps export through it, whatever the switch.
- **Released:** yes. The same condition is in `v26.6`, `v26.7` and `v26.8` (`csv.rs` line 17 in each).
- **It already matters there:** the released importers take a row with a username and notes but no site, password or code, and the export leaves that out too. With only a
  username the row was not imported at all, so `1d052a1` adds a case; it did not make the fault.
- **Run at `1cc7274`:** a row with only `jo`, and one with `jo` and a note, are each imported as one login and exported as the header line alone. The released versions were read, not run.

Not changed. **To decide:** should the export take a login that has only a username or notes? **Recommendation: yes**, so that a file Vulti exports holds every login it imported.

### 1. A second imported code silently replaces the first: do this one first

**Today.** When the user places codes by hand, two codes can go to one login. Both are saved onto it, the second over the
first, and the sheet says both were imported. It also happens with one hand-placed code, if another code goes to the same login
by itself. Whoever then deletes their old authenticator app can be locked out of that account.
**Run** (two GitHub logins, `jo` and `al`): both codes by hand onto `jo` gives `[Attach("jo"), Attach("jo")]`; one by hand onto
`jo`, and `jo`'s own code after it, gives the same.
**Choices.** (a) One code a login: any further code goes onto a new login. (b) Refuse Import until the user has moved one.
**Recommendation: (a).** Nothing is lost and nothing is asked. A login that a code goes to by itself is set aside first, so the
code that surely belongs there gets it, whatever the order; hand-placed codes then take what is free. A few lines in
`code_import::actions`, the same in `CodeImport.kt` and `PasswordImport.swift`.

### 2. The sheet shows a login that will not be used

**Today.** For a code to be placed by hand, the picker shows the first login that fits as if it were chosen. If the user does not
touch it, the code goes onto a **new** login: the screen says one thing, Import does another.
**Choices.** (a) Show "New login" until the user picks. (b) Keep what is shown, and use it.
**Recommendation: (a).** The app could not tell which login is right; that is why it asks. (b) would put codes on a guess, and
with 1 unfixed would lose some. A line in `ImportViews.swift` and in `CodeImportScreen.kt`. The picker also offers logins that have
a code already; picking one gives a new login too. Leave those out of the list at the same time.

### 3. A row with only a username is dropped as "empty"

**Today.** The importer counts a row with no site, password, notes or code under "Empty rows skipped", even if it has a username.
**Choices.** (a) Import it as a login with that username only. (b) Leave it, and call the line something other than "empty".
**Recommendation: (a).** An import should not lose what the user had, and an extra login is easy to delete. Importing the file again
finds it under "Already in Vulti", as the username is part of what is compared. Side effect: a file with nothing but usernames no
longer says there is nothing in it.

### 4. A repeated login's other notes and code are dropped

**Today.** Two rows with the same site, username and password become one login. The later row's notes and 2FA code are not looked
at; the sheet says only "Repeated in the file", or "Already in Vulti".
**Choices.** (a) Within the file, merge: add the later notes unless they are there already; take its code if the first has none, else
keep its setup text in the notes, as a second code in one row is kept today. (b) Only say how many had something different.
**Recommendation: (a) within the file, (b) for a login already in the vault.** An import only adds logins today, and should not
start changing stored ones. Two new lines on the sheet, to translate: "Notes or codes added from repeated rows: 2" and "Already in
Vulti, with other notes or codes: 1".

### 5. Guessing a new login's site from a code's issuer

**Today.** For a code issued by "GitHub", Mac and iPhone make a login for `github.com`; Android and the desktop leave the site
empty. An issuer that is itself an address is used everywhere.
**Choices.** (a) Empty everywhere. (b) Guess everywhere. (c) Leave them different.
**Recommendation: (a).** The guess is the name with ".com" after it, so it can name somebody else's site ("Acme Bank" gives
`acmebank.com`), and the login would then be offered there. The cost: on Mac and iPhone such a login is not offered on its site
until the user fills the site in. It is one argument (`guess`) in the core, and the old Swift needs the same.

**Not a decision, a finding by reading:** a name in a joining message is cleaned on Mac and iPhone; in Kotlin's `Engine.kt` (about
lines 1497 to 1529, 2759, 2791 and 2887) a few places only check that it is not blank, so a peer's name of any length is kept.
Not changed.

## Suites

Cargo is the whole workspace (`--offline --release`); clippy as CI runs it gave no warnings and fmt was clean each time.

| Commit | cargo passed, failed, ignored | Six typechecks, on and off |
|---|---|---|
| limits `b7c95cc` | 762, 0, 8 | clean |
| joins `7607c88` | 766, 0, 8 | clean |
| items `1dfbda6` | 770, 0, 8 | clean |
| card scan `20e0f6b` | 774, 0, 8 | clean |

The full suites, at `1dfbda6` (rules 1 to 3):

| Suite | On | Off |
|---|---|---|
| Desktop Gradle | 429, 0 failed | 429, 0 failed |
| Android unit tests (`-x :vault:checkNativeLibs`) | 39, 0 failed | 39, 0 failed |
| engine-test all, retireddecoy, item | 1494, 107, 112 passed | 1494, 107, 112 passed |
| Apple harness | Scratch copy: every section passed but `--cosigner`, below | Unmodified: every section passed; whole run 1,888 |

- **On, Apple harness.** The unmodified run was stopped: the screen was locked, so protected files could not be read (five
  sections failed on that, and one `--key-change` check failed that passed in the rerun). It was run again from a scratch copy
  without the file-protection write option. The whole run (`--helper`) was **not** done with the switch on.
- `--cosigner` failed one check there, "a session that ends while both are in front opens again", then passed 3 of 3 reruns
  (90 checks). Logs of the step before show the same check failing on the base: a test that depends on timing.

## State (2026-12-25, after the Linux run)

`align-rules`, on `20e0f6b`:

- `9bfbc8c` pins and `1481ce7` codes: what were `7ee144e` and `016e49d` on `align-rules-wip`, same content, messages without "WIP"
- `48ca43b` clippy: one line of the pins' test
- `066825b` to `1cc7274`: the owner's five decisions, a commit each

`align-rules-delete`, still on `48ca43b`, a commit a rule: `1f36563` is the last. 26 files, 70 lines added, 805 removed.

Every Linux suite was run on both, on and off (counts, and the tests that ran out of time on a small machine: `reports/handoff/cloud/rules.md`).
**Not run**: anything Apple on `9bfbc8c` or later. The Swift of the deletion branch was never compiled.

### Rebuild and rerun

    # after a checkout, in the worktree
    . scripts/env.sh && cargo build --offline -p vulti-ffi -p vulti-host -p vulti-relay
    cargo test --offline --release --workspace
    cargo clippy --offline --workspace --all-targets -- -D warnings
    sh scripts/build-bindings.sh       (fetches jna-5.17.0.jar unless bindings/kotlin-smoke/lib has it)
    (cd android && ./gradlew --offline :vault:testDebugUnitTest --rerun -Pvulti.rust=on -x :vault:checkNativeLibs)
    (cd desktop && ./gradlew --offline test --rerun -Pvulti.rust=on)
    VULTI_RUST=on sh android/engine-test/run.sh          (then: retireddecoy, item)

The comparison is above, under "How they were compared"; `VB_JNA` and `VB_IOS` name the jar and the iOS frameworks.
`harness-rules/tools/` has the scripts used here (`suites.sh`, `types.sh`, `real.sh`, `apple.sh`, `del-go.sh`, commit messages in
`dmsg/`). They are a record: they hold this Mac's paths, some to scratch folders that are gone, so edit those first. Swift
typechecks and the Apple harness need a Mac.

### Traps

- Generating the bindings by hand skips `scripts/guard-kotlin-handles.sh`, without which an object closed on another thread
  can end the process. Use `build-bindings.sh`.
- Android's unit tests now load the core on the JVM: build `vulti-ffi` (debug) first. CI does not run them.
- Gradle reuses test results: `--rerun`.
- `Wiped<String>` as an argument leaves a copy; use a plain `String` in `Zeroizing`, as the exports do.
- The Mac's screen must be unlocked for the unmodified Apple harness, all the way through.
- `Identity.swift` uses `#if VULTI_RUST`, not `RustCore`: the watch app has the core, but not `QuickTier.swift`.

### Next

1. On a Mac: `reports/handoff/cloud/rules.md`, "Needs a Mac", for `align-rules`.
2. After that, `align-rules-delete-2` on the new tip: `reports/handoff/cloud/rules.md`, section 5.
3. The owner: the open question on the CSV export.
