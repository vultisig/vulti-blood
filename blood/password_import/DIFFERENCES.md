# Password import: the Kotlin beside the Swift

Written before the Blood port, from reading the two files line by line and
then running both on an input for every row below
(`cargo run --release -p vb-password-import --bin witness`).

- **K** `android/vault/src/main/java/com/vulti/engine/PasswordImport.kt`
  (Android, Wear OS, desktop), 257 lines, run on Java 17
- **S** `apple/Shared/Core/PasswordImport.swift` (Apple), 258 lines, run on
  macOS 26.6. `Sites.clean`, which K holds itself, is in
  `apple/Shared/Core/QuickTier.swift` (**Q** below)
- **Doc** `docs/APP-UI.md`, "Importing passwords" (lines 1596-1636), and
  `docs/SPEC.md` 6.20 (line 2342) for the login page

The two have the same functions in the same order with the same branches.
What differs is almost all in the words the two languages use for "white
space", "line break", "digit", "lower case" and "equal".

## Differences in behaviour

Inputs are shown as string escapes. Unless a header is given it is
`url,username,password,notes,otpauth`.

| # | What | K line | S line | Input | Kotlin | Swift | Doc | Blood |
|--:|---|---|---|---|---|---|---|---|
| 1 | A Keeper password loses its spaces | 160, 177 | 176, 180 | `Work,Bank,alice,  spaced  ,https://bank.example,,` | password `spaced` | password `  spaced  ` | **Swift**: "the password unchanged (spaces kept)" (1616) | Swift |
| 2 | What is cut from the ends of a password: K `\r` `\n`; S also U+000B, U+000C, U+0085, U+2028, U+2029 | 137, 177 | 133, 176 | `https://a.com,me,"pw\u2028",,` | `pw\u2028` | `pw` | **Kotlin** (unchanged) | Kotlin |
| 3 | When two texts are equal: K the same characters, S canonically equivalent (a composed and a decomposed é; Å and the ångström sign). In `key`, so in duplicates, repeats and `notIn` | 197, 202, 214, 246, 247 | 199, 204, 217, 252, 253 | `https://a.com,me,caf\u00E9,,` then `https://a.com,me,cafe\u0301,,` | 2 new | 1 new, 1 repeated: the second password is not imported | **Kotlin**, for a password: two that a site takes as different are not "the same password". Not decided for a username | Kotlin |
| 4 | Lower case of a word's last Σ: K `ς`, S `σ` | 49, 197 | Q 1149, S 199 | `https://a.com,ΝΙΚΟΣ,pw,,` then `https://a.com,νικος,pw,,` | 1 new, 1 repeated | 2 new | not decided | Kotlin |
| 5 | Lower case of letters newer than the runtime's Unicode (Java 17: 13.0) | 49, 108, 197 | Q 1149, S 100, 199 | username `\uA7C0`, then `\uA7C1` | 2 new | 1 new, 1 repeated | not decided | Unicode 18, as Blood's `std` has it: here as Swift |
| 6 | White space round a column's name: K any white space, S spaces and tabs only, U+200B among them | 108 | 100 | header `url,username,"password\n",notes` | password read | **every password empty**, no error | not decided ("matched by name") | Kotlin |
| | | | | header `url,username,password\u200B,notes` | every password empty, no error | password read | | Kotlin |
| 7 | A second byte-order mark: Foundation's decoder drops one, then the parser another | 70, 126 | 57, 120 | `\uFEFF\uFEFFurl,username,password` | `url` not found: a login with no site | read | not decided | Kotlin |
| 8 | White space round a cell: K also U+001C-U+001F; S also U+0085, U+200B | 49, 135, 160, 187, 226, 227, 231 | Q 1149, S 129, 157, 188, 189, 227, 228, 235 | username `\u200Bme` | `\u200Bme` | `me` | not decided | Kotlin |
| 9 | What separates one-time-code lines: K `\n` `\r` `\r\n`; S also U+000B, U+000C, U+0085, U+2028, U+2029 | 237 | 242 | otpauth `"GEZDGNBVGY3TQOJQ\u2028not a key!"` | no code, all of it in the notes | the code, `not a key!` in the notes | not decided | Kotlin |
| 10 | Punctuation followed by a combining mark: one character in Swift, so no longer `/`, `@` or `://` | 50-55 | Q 1150-1155 | `https://\u0301a.com/x` | site `\u0301a.com` | site `https` | not decided | Kotlin |
| 11 | What a port is made of: K decimal digits of the first plane, S any numeric character | 55 | Q 1153 | `https://a.com:½` | `a.com:½` | `a.com` | not decided | Kotlin |
| 12 | A title with a space that carries a combining mark | 229 | 233 | title `my \u0301bank`, no url | goes to the notes, no site | becomes the site | **Kotlin**: "the title if it is a bare host" | Kotlin |
| 13 | Whether a file looks like Keeper's: K trims line breaks from title and password, S does not; K finds a `.` S does not when it carries a mark | 187, 188 | 188-190 | `F,"\n",,pw,,note` | refused, no columns | 1 new | not decided | Kotlin |
| 14 | Keeper's code field with a dotless `ı` or dotted `İ` | 170 | 167 | field `$oneT\u0131meCode` | is the code field | goes to the notes | not decided | Kotlin |
| 15 | The row's address becomes the login page | none (244) | 232, 250 | `https://www.bank.example/login?next=1` | none kept | `https://www.bank.example/login` | **both**: SPEC 2342 "(Apple apps)" | gives the address with each login; the app keeps or drops it |
| 16 | A file over 32 MiB | 124 | none here; its caller, `UI/AppModel.swift` 2594 | 32 MiB and 1 byte | refused, too large | `plan` itself takes it; the app refuses it before reading | not decided | Kotlin |

Row 8 also changes row 15: an address with such a character at its end has
a login page on one side only.

Which way round matters: 1, 2, 3 and the first line of 6 store a wrong
password, drop a login or store none, and say nothing. 1 needs only a
Keeper password with a space at an end. The rest need unusual characters.

## Not a difference

- Both end a password's cell at its `\r` and `\n`, though the
  documentation says "unchanged". Both comments say so on purpose; the
  Blood does the same.
- Both turn the first readable one-time-code line into the login's code.
  The documentation (1616) says it goes to the notes: out of date on both
  sides.
- Both read UTF-8 only, strictly. UTF-16 with a byte-order mark is "not a
  text CSV" in both; UTF-16 of plain ASCII without one is valid UTF-8 full
  of NULs, and comes to "no columns" in both.
- Both run `Sites.clean` twice on a site, so `a.com:80:90` is `a.com`.
- A quote inside an unquoted cell opens a quoted part, an unclosed quote
  runs to the end of the file, and a lone `\r` ends a row, in both.
- `ImportPlan.unsupported` and `ImportRow` being visible outside the file
  exist only in Swift, for the credential exchange (CredentialExchange.swift).

## What the port follows

The documentation where it decides (1, 2, 3 for passwords, 12, 15),
otherwise the Kotlin. Only row 1 makes that something the Kotlin app does
not do today, so the harness's chosen reference is the Kotlin file with
that one line changed (`harness-password_import/build-runners.sh`), and the
unchanged Kotlin is compared as well.

Lower case follows Java 17's, which is not every Kotlin's: when Java looks
for a word's last Σ it lets one hyphen, underscore, quotation mark, dot or
soft hyphen stand between two letters (`ΑΣ-GR` is `ασ-gr`). Android's own
(ICU, the Unicode rule) by its documentation lets the dot and not the
hyphen. That was not run: there is no Android runtime in this harness.

What Blood does not follow, known and left:

- Row 5: capitals added to Unicode after 13.0 (kept as a vector and a test
  of its own).
- A last Σ after a letter of the phonetic alphabet or a mathematical letter
  (`ɐΣ`): Java takes these as letters with a case, `text.blood` does not.
- Java's word rules past Latin, Greek and Cyrillic text (its dictionaries,
  other scripts' punctuation) before a last Σ.
