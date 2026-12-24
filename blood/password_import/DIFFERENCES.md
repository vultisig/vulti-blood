# Password import: the Kotlin, the Swift and the port

- **K** `android/vault/src/main/java/com/vulti/engine/PasswordImport.kt`
  (Android, Wear OS, desktop), run on Java 17
- **S** `apple/Shared/Core/PasswordImport.swift` (Apple), run on macOS 26,
  with `Sites` from `apple/Shared/Core/QuickTier.swift`

Both as they ship at the commit in `harness-password_import/APPS_COMMIT`
(Vulti's branch `harden-apps`), unmodified. That branch spelled out white
space, lower case, digits and equality in both, so that they answer the same;
the port follows it, and `harness-password_import` compares all three:
answers, login pages and `notIn`.

## Blood

| Cases | Blood against Kotlin | Kotlin against Swift |
|---|---:|---:|
| the 710 vectors | 0 differ | 0 differ |
| random exports, 5 seeds of 50,000 | 0 | 0 |
| weighted to what breaks lower-casing, 5 seeds of 50,000 | 0 | 0 |
| every character, in a site and a username (2,781 files) | 0 | 0 |

No difference is known.

## Lower case

`Sites.lower`, for sites, usernames, column names and Keeper's field names:
each Latin, Greek, Cyrillic, Armenian or full-width letter on its own; "İ"
becomes "i" and U+0307; "Σ" is always "σ", and a "ς" that was typed stays.
Nothing depends on what stands around a letter, so there is no word rule and
no Unicode version in it.

The version before followed `String.lowercase()` of Java 17 and copied its word
rule for a last sigma. An independent check found a site the copy got wrong,
`İ U+FEFF _ U+200D U+200D Σ`: Java "ς", Blood "σ". The cause is in Java, which
asks a word-break iterator (`BreakIterator`) where a word ends instead of
applying Unicode's condition. **Final_Sigma** (SpecialCasing.txt) is: a cased
letter before, none after, skipping case-ignorable characters. U+200D and
U+FEFF are case-ignorable; `_` is neither cased nor ignorable, so it ends the
search and the sigma is "σ". What each runtime does, run here:

| Text | Unicode; Rust; Python | Java 17 and 27 | Foundation, with a locale | Swift `lowercased()` |
|---|---|---|---|---|
| `A_Σ` `A-Σ` `A1Σ` | σ | **ς** | σ | σ |
| `ΑΣ-GR` `ΑΣ_G` `ΑΣ1G` | ς | **σ** | ς | **σ** |
| `AΣ` with U+FEFF, U+200D, U+00AD, `'` or `.` between | ς | ς | ς | **σ** |
| `ΑΣ.GR` | σ | σ | σ | σ |
| `ⒶΣ` | ς | **σ** | ς | **σ** |

Swift's `lowercased()` never writes a final sigma. Android's own (ICU) was
not run; Foundation's with a locale is the nearest here.

The rule itself, as Unicode has it, is in Blood where it is needed: the core
tells labels apart by Rust's `to_lowercase` (`blood/list_model/text.blood`,
`label_key`, with Unicode 18's Cased and Case_Ignorable in `tables.blood`,
which Blood's std lacks).

## What was

Before `harden-apps` the two parted on 16 points, and this port held to a
Kotlin with one line changed. The inputs that showed each are still vectors
("difference 1" to "difference 16"), and all three answer them alike now:
spaces and line ends of a password (1, 2), canonical equality (3), lower case
(4, 5, 14), white space (6, 8, 9), byte-order marks (7), marks after
punctuation (10, 12, 13), a port's digits (11), the login page, which both
keep now (15), `notIn` (16). New since: notes and custom fields keep their
spaces; an IPv6 address loses a port only after its brackets; the plan says
when no row has a password.

A file over 32 MiB is refused by both `plan`s.

At 0740d387 the two still parted on 11,475 of the 500,000 random and weighted
cases, for two reasons in Swift's `Sites`, both fixed at the commit now pinned:
`withoutWww` looked at whole visible characters, so in `www.\u0301a.b` it found
no "www."; and `RootCache` was keyed by a `String`, so a site got the root of
another that only looks the same. This port had Kotlin's answer on both.

## Not in the port

- `ImportPlan.unsupported` and rows from the credential exchange (Apple): the
  caller starts at `ask` with rows of its own.
- Ids, dates, the code's own object and the login page (`normalizeLoginUrl`)
  are the caller's, by the core.
